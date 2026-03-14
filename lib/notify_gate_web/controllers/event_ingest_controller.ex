defmodule NotifyGateWeb.EventIngestController do
  @moduledoc """
  Handles event ingestion via JSON API.
  Simplified schema: only title and content are required.
  """
  use NotifyGateWeb, :controller

  require Ash.Query
  require Logger

  alias NotifyGate.Events.EventLog
  alias NotifyGate.Events.Rule
  alias NotifyGate.Events.Connector

  def create(conn, params) do
    workspace_id = conn.private[:ash_tenant]
    actor = conn.private[:ash_actor]

    Logger.debug("Event ingest: workspace_id=#{inspect(workspace_id)}, actor=#{inspect(actor)}")

    if is_nil(workspace_id) do
      conn
      |> put_status(:unauthorized)
      |> json(%{error: "Authentication required - workspace not found"})
    else
      # Check if workspace has rules and connectors configured
      case check_workspace_configuration(workspace_id, actor) do
        {:error, :no_rules} ->
          conn
          |> put_status(:precondition_failed)
          |> json(%{
            error: "Workspace not configured",
            message: "Please configure at least one enabled rule before ingesting events"
          })

        {:error, :no_connectors} ->
          conn
          |> put_status(:precondition_failed)
          |> json(%{
            error: "Workspace not configured",
            message: "Please configure at least one enabled connector before ingesting events"
          })

        :ok ->
          # Extract event parameters with new simplified schema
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
            source: params["source"],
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
            metadata: params["metadata"] || %{}
          }

          # Validate required fields
          if is_nil(event_params.title) || is_nil(event_params.content) do
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{error: "title and content are required"})
          else
            # Create event
            # For API key authentication, we skip authorization since we've already validated
            # the API key has the correct workspace_id and scopes
            authorize? = if actor && actor[:type] == :api_key, do: false, else: true

            case NotifyGate.Events.Event
                 |> Ash.Changeset.for_create(:ingest, event_params, actor: actor)
                 |> Ash.create(tenant: workspace_id, authorize?: authorize?) do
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
                Logger.error("Event creation error: #{inspect(changeset)}")

                log_error(
                  workspace_id,
                  actor,
                  "event_creation_failed",
                  "Failed to create event via API",
                  %{
                    params: sanitize_params(params),
                    errors: format_errors(changeset.errors)
                  }
                )

                conn
                |> put_status(:unprocessable_entity)
                |> json(%{
                  error: "Failed to create event",
                  details: format_errors(changeset.errors)
                })
            end
          end
      end
    end
  end

  defp check_workspace_configuration(workspace_id, actor) do
    # Check for enabled connectors first
    connectors_count =
      Connector
      |> Ash.Query.filter(is_enabled == true)
      |> Ash.Query.limit(1)
      |> Ash.read!(tenant: workspace_id, actor: actor, authorize?: false)
      |> length()

    if connectors_count == 0 do
      {:error, :no_connectors}
    else
      # Check for enabled rules
      rules_count =
        Rule
        |> Ash.Query.filter(is_enabled == true)
        |> Ash.Query.limit(1)
        |> Ash.read!(tenant: workspace_id, actor: actor, authorize?: false)
        |> length()

      if rules_count == 0 do
        {:error, :no_rules}
      else
        :ok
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

  defp format_errors(errors) do
    Enum.map(errors, fn error ->
      %{
        field: error.field,
        message: error.message
      }
    end)
  end

  defp sanitize_params(params) do
    params
    |> Map.drop(["api_key", "password", "secret", "token"])
    |> Map.take(["title", "content", "level", "project", "module", "tags", "environment", "type"])
  end

  defp log_error(workspace_id, actor, error_code, title, payload) do
    try do
      EventLog
      |> Ash.Changeset.for_create(
        :create,
        %{
          workspace_id: workspace_id,
          level: "error",
          title: title,
          alert_content: Jason.encode!(payload),
          error_code: error_code,
          payload: payload,
          status: "failed",
          occurred_at: DateTime.utc_now()
        },
        actor: actor
      )
      |> Ash.create!(tenant: workspace_id, authorize?: false)
    rescue
      e ->
        Logger.error("Failed to log error to event_logs: #{inspect(e)}")
    end
  end
end
