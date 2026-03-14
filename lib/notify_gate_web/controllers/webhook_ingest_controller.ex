defmodule NotifyGateWeb.WebhookIngestController do
  @moduledoc """
  Handles event ingestion via inbound webhooks.
  Supports the same JSON schema as EventIngestController.
  """
  use NotifyGateWeb, :controller

  require Ash.Query
  require Logger

  def create(conn, params) do
    workspace_id = conn.private[:ash_tenant]
    actor = conn.private[:ash_actor]
    webhook_id = actor[:webhook_id]
    _webhook = conn.assigns[:inbound_webhook]

    Logger.debug("Webhook ingest: workspace_id=#{workspace_id}, webhook_id=#{webhook_id}")

    # Build event parameters - same schema as EventIngestController
    event_params = %{
      workspace_id: workspace_id,
      # Required fields
      title: params["title"],
      content: params["content"],
      # Optional categorization
      level: parse_level(params["level"]),
      project: params["project"],
      module: params["module"],
      tags: params["tags"] || [],
      environment: params["environment"],
      type: params["type"],
      source: params["source"] || "webhook:#{webhook_id}",
      # Timing
      occurred_at: parse_datetime(params["occurred_at"]),
      # Deduplication and tracing
      dedup_key: params["dedup_key"],
      correlation_id: params["correlation_id"],
      trace_id: params["trace_id"],
      span_id: params["span_id"],
      # Priority
      priority: parse_priority(params["priority"]),
      # Structured data
      links: params["links"] || [],
      metadata:
        Map.merge(
          params["metadata"] || %{},
          %{"webhook_id" => webhook_id}
        )
    }

    # Validate required fields
    if is_nil(event_params.title) || is_nil(event_params.content) do
      conn
      |> put_status(:unprocessable_entity)
      |> json(%{error: "title and content are required"})
    else
      # Create event - skip authorization since webhook is already validated
      case NotifyGate.Events.Event
           |> Ash.Changeset.for_create(:ingest, event_params, actor: actor)
           |> Ash.create(tenant: workspace_id, authorize?: false) do
        {:ok, event} ->
          conn
          |> put_status(:created)
          |> json(%{
            id: event.id,
            status: event.status,
            received_at: event.received_at,
            dedup_applied: event.count > 1
          })

        {:error, changeset} ->
          Logger.error("Webhook event creation error: #{inspect(changeset)}")

          conn
          |> put_status(:unprocessable_entity)
          |> json(%{error: "Failed to create event", details: format_errors(changeset.errors)})
      end
    end
  end

  defp parse_level(nil), do: :info
  defp parse_level(level) when is_atom(level), do: level

  defp parse_level(level) when is_binary(level) do
    case String.downcase(level) do
      "debug" -> :debug
      "info" -> :info
      "notice" -> :notice
      "warn" -> :warn
      "error" -> :error
      "critical" -> :critical
      "alert" -> :alert
      "emergency" -> :emergency
      _ -> :info
    end
  end

  defp parse_level(_), do: :info

  defp parse_priority(nil), do: :normal
  defp parse_priority(priority) when is_atom(priority), do: priority

  defp parse_priority(priority) when is_binary(priority) do
    case String.downcase(priority) do
      "low" -> :low
      "normal" -> :normal
      "high" -> :high
      _ -> :normal
    end
  end

  defp parse_priority(_), do: :normal

  defp parse_datetime(nil), do: nil
  defp parse_datetime(%DateTime{} = dt), do: dt

  defp parse_datetime(dt_string) when is_binary(dt_string) do
    case DateTime.from_iso8601(dt_string) do
      {:ok, dt, _offset} -> dt
      _ -> nil
    end
  end

  defp parse_datetime(_), do: nil

  defp format_errors(errors) when is_list(errors) do
    Enum.map(errors, fn error ->
      %{
        field: Map.get(error, :field),
        message: Map.get(error, :message) || Map.get(error, :error) || inspect(error)
      }
    end)
  end

  defp format_errors(_errors), do: []
end
