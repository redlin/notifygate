defmodule NotifyGate.Workers.EscalateWorker do
  @moduledoc """
  Background worker that handles delayed escalation of events.

  Checks if an event is still open after a specified delay and sends
  notifications to configured channels if so.
  """
  use Oban.Worker, queue: :default, max_attempts: 3

  require Logger
  require Ash.Query

  alias NotifyGate.Events.{Event, Connector, Template}
  alias NotifyGate.Rules.{Renderer, EventLogger}

  @impl Oban.Worker
  def perform(%Oban.Job{
        args: %{
          "event_id" => event_id,
          "workspace_id" => workspace_id,
          "to_channels" => to_channels
        }
      }) do
    Logger.info("⏰ EscalateWorker started - event_id: #{event_id}, workspace_id: #{workspace_id}")

    # Set up actor
    actor = %{
      id: :system,
      current_workspace_id: workspace_id,
      current_workspace_role: :admin
    }

    # Load event
    event =
      Event
      |> Ash.Query.filter(id == ^event_id)
      |> Ash.Query.set_tenant(workspace_id)
      |> Ash.read_one!(actor: actor)

    if is_nil(event) do
      Logger.warning("⚠️ Event not found for escalation: #{event_id}")
      {:error, :event_not_found}
    else
      # Check if event is still open
      if event.status == :open do
        Logger.info(
          "🚨 Escalating event: #{event.title} (status: #{event.status}, age: #{event_age(event)})"
        )

        # Send to all configured channels
        results =
          Enum.map(to_channels, fn channel_config ->
            send_to_connector(channel_config, event, workspace_id, actor)
          end)

        Logger.info("✅ Escalation complete - sent to #{length(results)} channels")

        # Log escalation to event_logs
        EventLogger.log_escalation_triggered(workspace_id, event, results)

        {:ok, results}
      else
        Logger.info(
          "ℹ️ Event no longer open, skipping escalation: #{event.title} (status: #{event.status})"
        )

        # Log that escalation was skipped
        EventLogger.log_escalation_skipped(workspace_id, event)

        {:ok, :not_open}
      end
    end
  rescue
    e ->
      Logger.error(
        "EscalateWorker error: #{Exception.message(e)}\n#{Exception.format_stacktrace()}"
      )

      {:error, e}
  end

  defp event_age(event) do
    seconds = DateTime.diff(DateTime.utc_now(), event.occurred_at)
    "#{div(seconds, 60)} minutes"
  end

  defp send_to_connector(channel_config, event, workspace_id, _actor) do
    connector_id = channel_config["connector_id"] || channel_config["channel_id"]
    template_id = channel_config["template_id"]

    Logger.debug(
      "Sending escalation: connector_id=#{inspect(connector_id)}, template_id=#{inspect(template_id)}"
    )

    try do
      # Load connector
      connector =
        Connector
        |> Ash.Query.filter(id == ^connector_id and is_enabled == true)
        |> Ash.read_one!(tenant: workspace_id, authorize?: false)

      # Load template if specified
      template =
        if template_id && template_id != "" do
          Template
          |> Ash.Query.filter(template_id == ^template_id)
          |> Ash.read_one!(tenant: workspace_id, authorize?: false)
        else
          nil
        end

      # Render message
      message = Renderer.render(template, event)

      # Send via connector
      result = dispatch_to_connector(connector, message, event)

      result_data =
        case result do
          {:ok, data} -> %{status: "success", data: data}
          {:error, error} -> %{status: "error", error: format_error(error)}
          other -> %{status: "unknown", result: inspect(other)}
        end

      %{
        connector_id: connector_id,
        connector_name: connector.name,
        template_id: template_id,
        result: result_data,
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      }
    rescue
      error ->
        Logger.error("Failed to send escalation: #{inspect(error)}")

        %{
          connector_id: connector_id,
          error: Exception.message(error),
          timestamp: DateTime.to_iso8601(DateTime.utc_now())
        }
    end
  end

  defp dispatch_to_connector(connector, message, event) do
    case connector.kind do
      :slack -> NotifyGate.Channels.Slack.send(connector.config, message, event)
      :feishu -> NotifyGate.Channels.Feishu.send(connector.config, message, event)
      :discord -> NotifyGate.Channels.Discord.send(connector.config, message, event)
      :email -> NotifyGate.Channels.Email.send(connector.config, message, event)
      :push -> NotifyGate.Channels.Push.send(connector.config, message, event)
      :webhook -> NotifyGate.Channels.Webhook.send(connector.config, message, event)
      :teams -> NotifyGate.Channels.Teams.send(connector.config, message, event)
      :telegram -> NotifyGate.Channels.Telegram.send(connector.config, message, event)
      _ -> {:error, "Unknown connector kind: #{connector.kind}"}
    end
  end

  defp format_error(error) when is_binary(error), do: error
  defp format_error(error) when is_atom(error), do: to_string(error)
  defp format_error(%{__struct__: _} = error), do: Exception.message(error)
  defp format_error({:api_error, code, msg}), do: "API error #{code}: #{msg}"
  defp format_error({:http_error, status, body}), do: "HTTP #{status}: #{inspect(body)}"
  defp format_error(error), do: inspect(error)
end
