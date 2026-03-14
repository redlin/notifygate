defmodule NotifyGate.Rules.Actions do
  @moduledoc """
  Handles execution of rule actions: throttle, mute, route, escalate, transform.
  """

  alias NotifyGate.Events.{Connector, Template}
  alias NotifyGate.Runtime.Limiters
  alias NotifyGate.Rules.{EventLogger, Renderer}
  require Ash.Query
  require Logger

  @doc """
  Apply all actions in order for a matched rule.
  Returns %{event: updated_event, muted: boolean, routed: list}
  """
  def apply_all(actions, event, workspace_id) do
    Enum.reduce_while(actions, %{event: event, muted: false, routed: []}, fn action, acc ->
      case action["type"] do
        "throttle" ->
          handle_throttle(action, acc, workspace_id)

        "mute" ->
          handle_mute(action, acc)

        "route" ->
          handle_route(action, acc, workspace_id)

        "escalate" ->
          handle_escalate(action, acc, workspace_id)

        "transform" ->
          handle_transform(action, acc, workspace_id)

        _ ->
          Logger.warning("Unknown action type: #{action["type"]}")
          {:cont, acc}
      end
    end)
  end

  # Throttle Action
  defp handle_throttle(action, acc, workspace_id) do
    key_type = action["key"]
    {key, throttle_by_value} = build_throttle_key(key_type, acc.event, workspace_id)
    window_seconds = action["window_seconds"] || 300
    burst = action["burst"] || 3

    case Limiters.throttle(key, window_seconds * 1000, burst) do
      {:allow, count} ->
        Logger.debug("Event allowed by throttle: #{key} (count: #{count}/#{burst})")
        {:cont, acc}

      {:deny, count} ->
        Logger.warning(
          "⏱️  Event throttled: #{key} (count: #{count}, limit: #{burst}, window: #{window_seconds}s)"
        )

        # Pass full throttle key and throttle-by info for sampled logging
        EventLogger.log_throttled(workspace_id, acc.event, action, count, key, throttle_by_value)
        {:halt, %{acc | muted: true}}
    end
  end

  defp build_throttle_key(key_type, event, workspace_id) do
    case key_type do
      # New naming (preferred)
      "event_type" ->
        {"throttle:#{workspace_id}:event_type:#{event.type}", event.type}

      "project" ->
        {"throttle:#{workspace_id}:project:#{event.project}", event.project}

      "module" ->
        {"throttle:#{workspace_id}:module:#{event.module}", event.module}

      "environment" ->
        {"throttle:#{workspace_id}:environment:#{event.environment}", event.environment}

      "level" ->
        {"throttle:#{workspace_id}:level:#{event.level}", to_string(event.level)}

      "dedup_key" ->
        {"throttle:#{workspace_id}:dedup_key:#{event.dedup_key}", event.dedup_key}

      "fingerprint" ->
        {"throttle:#{workspace_id}:fingerprint:#{event.fingerprint}", event.fingerprint}

      # Legacy naming (deprecated, for backward compatibility)
      "event_key" ->
        {"throttle:#{workspace_id}:event_type:#{event.type}", event.type}

      # Fallback
      _ ->
        {"throttle:#{workspace_id}:event:#{event.id}", event.id}
    end
  end

  # Mute Action
  defp handle_mute(action, acc) do
    reason = action["reason"] || "rule action"
    Logger.info("Event muted: #{reason}")

    updated_event = %{
      acc.event
      | status: :silenced,
        routing_decision: Map.put(acc.event.routing_decision || %{}, :mute_reason, reason)
    }

    {:halt, %{acc | event: updated_event, muted: true}}
  end

  # Route Action
  defp handle_route(action, acc, workspace_id) do
    if acc.muted do
      {:cont, acc}
    else
      # Support both "connectors" (new) and "channels" (backward compatibility)
      connectors = action["connectors"] || action["channels"] || []

      results =
        Enum.map(connectors, fn connector_ref ->
          send_to_connector(connector_ref, acc.event, workspace_id)
        end)

      {:cont, %{acc | routed: acc.routed ++ results}}
    end
  end

  # Escalate Action
  defp handle_escalate(action, acc, workspace_id) do
    after_seconds = action["after_seconds"] || 900
    to_channels = action["to"] || []

    Logger.info(
      "📅 Scheduling escalation for event #{acc.event.id} in #{after_seconds} seconds (#{div(after_seconds, 60)} minutes)"
    )

    # Schedule an Oban job to check event status after delay
    %{
      "event_id" => acc.event.id,
      "workspace_id" => workspace_id,
      "to_channels" => to_channels
    }
    |> NotifyGate.Workers.EscalateWorker.new(schedule_in: after_seconds)
    |> Oban.insert()
    |> case do
      {:ok, job} ->
        Logger.info("✅ Escalation job scheduled: #{job.id}")
        EventLogger.log_escalation_scheduled(workspace_id, acc.event, after_seconds, to_channels)
        {:cont, acc}

      {:error, changeset} ->
        Logger.error("Failed to schedule escalation: #{inspect(changeset)}")
        {:cont, acc}
    end
  end

  # Transform Action
  defp handle_transform(action, acc, workspace_id) do
    event = acc.event
    changes = []

    # Apply transformations and track changes
    {event, changes} =
      case action["set_level"] do
        nil ->
          {event, changes}

        "" ->
          {event, changes}

        level ->
          try do
            old_level = event.level
            new_level = String.to_existing_atom(level)

            if old_level != new_level do
              {%{event | level: new_level}, [{:level_changed, old_level, new_level} | changes]}
            else
              {event, changes}
            end
          rescue
            error ->
              Logger.warning("Failed to set level: #{inspect(error)}")
              {event, changes}
          end
      end

    {event, changes} =
      case action["add_tags"] do
        nil ->
          {event, changes}

        "" ->
          {event, changes}

        tags ->
          tags_list = List.wrap(tags)
          event_tags = List.wrap(event.tags)
          new_tags = tags_list -- event_tags

          if new_tags != [] do
            {%{event | tags: Enum.uniq(event_tags ++ tags_list)},
             [{:tags_added, new_tags} | changes]}
          else
            {event, changes}
          end
      end

    {event, changes} =
      case action["remove_tags"] do
        nil ->
          {event, changes}

        "" ->
          {event, changes}

        tags ->
          tags_list = List.wrap(tags)
          event_tags = List.wrap(event.tags)
          removed_tags = tags_list -- (tags_list -- event_tags)

          if removed_tags != [] do
            {%{event | tags: event_tags -- tags_list}, [{:tags_removed, removed_tags} | changes]}
          else
            {event, changes}
          end
      end

    {event, changes} =
      case action["set_priority"] do
        nil ->
          {event, changes}

        "" ->
          {event, changes}

        priority ->
          try do
            old_priority = event.priority
            new_priority = String.to_existing_atom(priority)

            if old_priority != new_priority do
              {%{event | priority: new_priority},
               [{:priority_changed, old_priority, new_priority} | changes]}
            else
              {event, changes}
            end
          rescue
            error ->
              Logger.warning("Failed to set priority: #{inspect(error)}")
              {event, changes}
          end
      end

    # Transform metadata - merge new metadata
    {event, changes} =
      case action["set_metadata"] do
        nil ->
          {event, changes}

        "" ->
          {event, changes}

        metadata_str when is_binary(metadata_str) ->
          try do
            case Jason.decode(metadata_str) do
              {:ok, new_metadata} when is_map(new_metadata) ->
                old_metadata = event.metadata || %{}
                merged_metadata = Map.merge(old_metadata, new_metadata)

                if merged_metadata != old_metadata do
                  {%{event | metadata: merged_metadata},
                   [{:metadata_merged, Map.keys(new_metadata)} | changes]}
                else
                  {event, changes}
                end

              {:ok, _non_map} ->
                Logger.warning("set_metadata must be a JSON object, got: #{metadata_str}")
                {event, changes}

              {:error, error} ->
                Logger.warning("Invalid JSON in set_metadata: #{inspect(error)}")
                {event, changes}
            end
          rescue
            error ->
              Logger.warning("Failed to parse metadata JSON: #{inspect(error)}")
              {event, changes}
          end

        metadata when is_map(metadata) ->
          old_metadata = event.metadata || %{}
          merged_metadata = Map.merge(old_metadata, metadata)

          if merged_metadata != old_metadata do
            {%{event | metadata: merged_metadata},
             [{:metadata_merged, Map.keys(metadata)} | changes]}
          else
            {event, changes}
          end
      end

    # Remove metadata keys
    {event, changes} =
      case action["remove_metadata_keys"] do
        nil ->
          {event, changes}

        "" ->
          {event, changes}

        keys ->
          keys_list = List.wrap(keys)
          old_metadata = event.metadata || %{}
          new_metadata = Map.drop(old_metadata, keys_list)
          removed_keys = Map.keys(old_metadata) -- Map.keys(new_metadata)

          if removed_keys != [] do
            {%{event | metadata: new_metadata},
             [{:metadata_keys_removed, removed_keys} | changes]}
          else
            {event, changes}
          end
      end

    # Log if any changes were made
    if changes != [] do
      EventLogger.log_event_transformed(workspace_id, event, action, changes)
    end

    {:cont, %{acc | event: event}}
  end

  # Connector Sending Logic
  defp send_to_connector(channel_config, event, workspace_id) do
    connector_id = channel_config["connector_id"] || channel_config["channel_id"]
    template_id = channel_config["template_id"]

    Logger.debug(
      "Sending to channel: connector_id=#{inspect(connector_id)}, template_id=#{inspect(template_id)}"
    )

    # Handle email channels without connector_id (direct email config)
    if (is_nil(connector_id) or connector_id == "") and channel_config["kind"] == "email" do
      send_direct_email(channel_config, event, workspace_id)
    else
      send_via_connector(connector_id, template_id, channel_config, event, workspace_id)
    end
  end

  defp send_via_connector(connector_id, template_id, _channel_config, event, workspace_id) do
    if is_nil(connector_id) or connector_id == "" do
      Logger.warning("No connector_id specified in channel config")

      %{
        error: "No connector_id specified",
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      }
    else
      try do
        # Load connector - check if it exists first to provide better error messages
        connector =
          Connector
          |> Ash.Query.filter(id == ^connector_id and is_enabled == true)
          |> Ash.read_one(tenant: workspace_id, authorize?: false)
          |> case do
            {:ok, conn} when not is_nil(conn) ->
              conn

            _ ->
              # Check if connector exists but is disabled
              Connector
              |> Ash.Query.filter(id == ^connector_id)
              |> Ash.read_one(tenant: workspace_id, authorize?: false)
              |> case do
                {:ok, disabled_conn} when not is_nil(disabled_conn) ->
                  Logger.error(
                    "❌ Connector '#{disabled_conn.name}' (#{connector_id}) is disabled - notification failed for event #{event.id}"
                  )

                  EventLogger.log_channel_error(
                    workspace_id,
                    event,
                    disabled_conn,
                    "Connector is disabled"
                  )

                  raise "Connector '#{disabled_conn.name}' is disabled"

                _ ->
                  Logger.error("❌ Connector #{connector_id} not found - notification failed")
                  raise "Connector not found: #{connector_id}"
              end
          end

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

        Logger.debug(
          "Rendered message for #{connector.kind}: #{String.slice(message, 0..100)}..."
        )

        # Send via connector
        result = dispatch_to_connector(connector, message, event)

        # Convert result tuple to JSON-encodable format
        result_data =
          case result do
            {:ok, data} ->
              %{status: "success", data: data}

            {:error, error} ->
              EventLogger.log_channel_error(workspace_id, event, connector, error)
              %{status: "error", error: format_error(error)}

            other ->
              %{status: "unknown", result: inspect(other)}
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
          error_msg = Exception.message(error)
          Logger.error("Failed to send to channel: #{error_msg}")

          %{
            connector_id: connector_id,
            error: error_msg,
            reason:
              if(String.contains?(error_msg, "disabled"),
                do: "connector_disabled",
                else: "unknown"
              ),
            timestamp: DateTime.to_iso8601(DateTime.utc_now())
          }
      end
    end
  end

  defp send_direct_email(channel_config, event, workspace_id) do
    template_id = channel_config["template_id"]

    Logger.info("📧 Direct email route - to: #{channel_config["to"]}")

    try do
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

      # Extract email config
      email_config = %{
        "to" => channel_config["to"],
        "from" => channel_config["from"] || "notifications@notifygate.io",
        "subject" => channel_config["subject"] || "Event Notification"
      }

      # Send via email channel
      result = NotifyGate.Channels.Email.send(email_config, message, event)

      # Convert result
      result_data =
        case result do
          {:ok, data} -> %{status: "success", data: data}
          {:error, error} -> %{status: "error", error: format_error(error)}
          other -> %{status: "unknown", result: inspect(other)}
        end

      %{
        channel: "email",
        to: email_config["to"],
        template_id: template_id,
        result: result_data,
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      }
    rescue
      error ->
        Logger.error("Failed to send direct email: #{inspect(error)}")

        %{
          channel: "email",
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
