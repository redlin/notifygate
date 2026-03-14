defmodule NotifyGate.Rules.EventLogger do
  @moduledoc """
  Handles creation of EventLog entries for rule engine events.
  """

  alias NotifyGate.Events.{Rule, EventLog}
  require Ash.Query
  require Logger

  @doc """
  Log when an event is throttled (with sampling to reduce log volume).

  Only logs the first throttle occurrence per throttle key within a 60s window
  to prevent log spam while maintaining visibility that throttling is active.
  """
  def log_throttled(workspace_id, event, action, count, full_throttle_key, throttle_by_value) do
    alias NotifyGate.Runtime.Limiters

    try do
      throttle_key = action["key"]
      window_seconds = action["window_seconds"] || 300
      burst = action["burst"] || 3

      # Build human-readable throttle description
      throttle_by_description = build_throttle_description(throttle_key, throttle_by_value)

      # Only log first throttle occurrence per key within logging window
      # The log window matches the throttle window. This means we get one log per
      # throttle cycle. When the throttle window expires, the burst counter resets
      # and events are allowed again. When burst is exceeded in the NEW cycle,
      # the log flag from the previous cycle will have also expired, allowing a new log.
      log_window_ms = window_seconds * 1000
      should_log = Limiters.should_log_throttle?(full_throttle_key, log_window_ms)

      Logger.debug(
        "Throttle log decision for #{full_throttle_key}: should_log=#{should_log}, window=#{window_seconds}s"
      )

      if should_log do
        EventLog
        |> Ash.Changeset.for_create(
          :create,
          %{
            workspace_id: workspace_id,
            level: "info",
            title: "Event Throttled",
            alert_content:
              "Event '#{event.title}' was throttled by #{throttle_by_description} (#{count}/#{burst} in #{window_seconds}s window). Additional throttles for this key will not be logged for #{window_seconds}s.",
            error_code: "event_throttled",
            event_id: event.id,
            tags: ["throttle", "rate_limit", to_string(event.level), "sampled"],
            payload: %{
              event_id: event.id,
              event_title: event.title,
              event_level: to_string(event.level),
              event_type: event.type,
              throttle_key: throttle_key,
              throttle_by_value: throttle_by_value,
              throttle_count: count,
              throttle_burst: burst,
              throttle_window_seconds: window_seconds,
              full_throttle_key: full_throttle_key,
              sampled_logging: true
            },
            occurred_at: DateTime.utc_now()
          },
          authorize?: false
        )
        |> Ash.create!(tenant: workspace_id, authorize?: false)

        Logger.debug(
          "Logged 'event throttled' to event_logs for event #{event.id} (first occurrence for #{full_throttle_key})"
        )
      else
        Logger.debug(
          "Skipped throttle log for event #{event.id} (already logged for #{full_throttle_key} in this window)"
        )
      end
    rescue
      e ->
        Logger.error("Failed to log 'event throttled' to event_logs: #{inspect(e)}")
    end
  end

  defp build_throttle_description(throttle_key, throttle_by_value) do
    case throttle_key do
      "event_type" -> "event type '#{throttle_by_value}'"
      "project" -> "project '#{throttle_by_value}'"
      "module" -> "module '#{throttle_by_value}'"
      "environment" -> "environment '#{throttle_by_value}'"
      "level" -> "level '#{throttle_by_value}'"
      "dedup_key" -> "dedup key '#{throttle_by_value}'"
      "fingerprint" -> "fingerprint '#{String.slice(throttle_by_value || "", 0..15)}...'"
      "event_key" -> "event type '#{throttle_by_value}'"
      _ -> "key '#{throttle_by_value}'"
    end
  end

  @doc """
  Log when a channel send fails.
  """
  def log_channel_error(workspace_id, event, connector, error) do
    try do
      error_details =
        case error do
          {:api_error, code, msg} ->
            %{
              error_code: "channel_api_error",
              title: "Channel API Error: #{connector.name} (#{connector.kind})",
              message: "API returned error code #{code}: #{msg}",
              details: %{code: code, msg: msg}
            }

          {:http_error, status, body} ->
            %{
              error_code: "channel_http_error",
              title: "Channel HTTP Error: #{connector.name} (#{connector.kind})",
              message: "HTTP #{status} response",
              details: %{status: status, body: body}
            }

          other ->
            %{
              error_code: "channel_send_error",
              title: "Channel Send Error: #{connector.name} (#{connector.kind})",
              message: format_error(other),
              details: %{error: inspect(other)}
            }
        end

      EventLog
      |> Ash.Changeset.for_create(
        :create,
        %{
          workspace_id: workspace_id,
          level: "error",
          title: error_details.title,
          alert_content: error_details.message,
          error_code: error_details.error_code,
          event_id: event.id,
          tags: ["channel_error", to_string(connector.kind), connector.name],
          payload:
            Map.merge(error_details.details, %{
              connector_id: connector.id,
              connector_name: connector.name,
              connector_kind: to_string(connector.kind),
              event_id: event.id,
              event_title: event.title
            }),
          occurred_at: DateTime.utc_now()
        },
        authorize?: false
      )
      |> Ash.create!(tenant: workspace_id, authorize?: false)

      Logger.info("Logged channel error to event_logs: #{error_details.title}")
    rescue
      e ->
        Logger.error("Failed to log channel error to event_logs: #{inspect(e)}")
    end
  end

  @doc """
  Log when no rules match an event.
  """
  def log_no_match(workspace_id, event) do
    try do
      EventLog
      |> Ash.Changeset.for_create(
        :create,
        %{
          workspace_id: workspace_id,
          level: "warn",
          title: "No Rules Matched Event",
          alert_content: "Event '#{event.title}' (level: #{event.level}) did not match any rules",
          error_code: "no_rules_matched",
          event_id: event.id,
          tags: ["routing", "no_match", to_string(event.level)],
          payload: %{
            event_id: event.id,
            event_title: event.title,
            event_level: to_string(event.level),
            event_project: event.project,
            event_module: event.module,
            event_tags: event.tags,
            total_enabled_rules: count_enabled_rules(workspace_id)
          },
          occurred_at: DateTime.utc_now()
        },
        authorize?: false
      )
      |> Ash.create!(tenant: workspace_id, authorize?: false)

      Logger.debug("Logged 'no rules matched' to event_logs for event #{event.id}")
    rescue
      e ->
        Logger.error("Failed to log 'no rules matched' to event_logs: #{inspect(e)}")
    end
  end

  @doc """
  Log when rules match but are silenced by schedule.
  """
  def log_silenced_by_schedule(workspace_id, event, silenced_rules) do
    try do
      rules_list = Enum.join(silenced_rules, ", ")

      EventLog
      |> Ash.Changeset.for_create(
        :create,
        %{
          workspace_id: workspace_id,
          level: "info",
          title: "Rules Silenced by Schedule",
          alert_content:
            "Event '#{event.title}' matched rules but they are outside active hours: #{rules_list}",
          error_code: "rules_silenced_schedule",
          event_id: event.id,
          tags: ["routing", "schedule", "silenced", to_string(event.level)],
          payload: %{
            event_id: event.id,
            event_title: event.title,
            event_level: to_string(event.level),
            event_project: event.project,
            event_module: event.module,
            event_tags: event.tags,
            silenced_rules: silenced_rules,
            total_enabled_rules: count_enabled_rules(workspace_id)
          },
          occurred_at: DateTime.utc_now()
        },
        authorize?: false
      )
      |> Ash.create!(tenant: workspace_id, authorize?: false)

      Logger.debug("Logged 'rules silenced by schedule' to event_logs for event #{event.id}")
    rescue
      e ->
        Logger.error("Failed to log 'rules silenced' to event_logs: #{inspect(e)}")
    end
  end

  @doc """
  Log when escalation is scheduled for an event.
  """
  def log_escalation_scheduled(workspace_id, event, after_seconds, to_channels) do
    try do
      channel_count = length(to_channels)
      minutes = div(after_seconds, 60)

      EventLog
      |> Ash.Changeset.for_create(
        :create,
        %{
          workspace_id: workspace_id,
          level: "info",
          title: "Escalation Scheduled",
          alert_content:
            "Event '#{event.title}' will be escalated to #{channel_count} channel(s) in #{minutes} minutes if still open",
          error_code: "escalation_scheduled",
          event_id: event.id,
          tags: ["escalation", "scheduled", to_string(event.level)],
          payload: %{
            event_id: event.id,
            event_title: event.title,
            event_level: to_string(event.level),
            after_seconds: after_seconds,
            after_minutes: minutes,
            channel_count: channel_count,
            to_channels: to_channels
          },
          occurred_at: DateTime.utc_now()
        },
        authorize?: false
      )
      |> Ash.create!(tenant: workspace_id, authorize?: false)

      Logger.debug("Logged 'escalation scheduled' to event_logs for event #{event.id}")
    rescue
      e ->
        Logger.error("Failed to log 'escalation scheduled' to event_logs: #{inspect(e)}")
    end
  end

  @doc """
  Log when escalation is triggered for an event.
  """
  def log_escalation_triggered(workspace_id, event, results) do
    try do
      success_count = Enum.count(results, fn r -> r[:result][:status] == "success" end)
      error_count = Enum.count(results, fn r -> r[:result][:status] == "error" end)
      total_count = length(results)

      EventLog
      |> Ash.Changeset.for_create(
        :create,
        %{
          workspace_id: workspace_id,
          level: "info",
          title: "Event Escalated",
          alert_content:
            "Event '#{event.title}' escalated to #{total_count} channel(s) - #{success_count} succeeded, #{error_count} failed",
          error_code: "escalation_triggered",
          event_id: event.id,
          tags: ["escalation", "triggered", to_string(event.level)],
          payload: %{
            event_id: event.id,
            event_title: event.title,
            event_level: to_string(event.level),
            event_age_minutes: event_age_minutes(event),
            total_channels: total_count,
            success_count: success_count,
            error_count: error_count,
            results: results
          },
          occurred_at: DateTime.utc_now()
        },
        authorize?: false
      )
      |> Ash.create!(tenant: workspace_id, authorize?: false)

      Logger.debug("Logged 'escalation triggered' to event_logs for event #{event.id}")
    rescue
      e ->
        Logger.error("Failed to log 'escalation triggered' to event_logs: #{inspect(e)}")
    end
  end

  @doc """
  Log when escalation is skipped because event is no longer open.
  """
  def log_escalation_skipped(workspace_id, event) do
    try do
      EventLog
      |> Ash.Changeset.for_create(
        :create,
        %{
          workspace_id: workspace_id,
          level: "info",
          title: "Escalation Skipped",
          alert_content:
            "Event '#{event.title}' escalation skipped - event status is #{event.status} (not open)",
          error_code: "escalation_skipped",
          event_id: event.id,
          tags: ["escalation", "skipped", to_string(event.level)],
          payload: %{
            event_id: event.id,
            event_title: event.title,
            event_level: to_string(event.level),
            event_status: to_string(event.status),
            event_age_minutes: event_age_minutes(event)
          },
          occurred_at: DateTime.utc_now()
        },
        authorize?: false
      )
      |> Ash.create!(tenant: workspace_id, authorize?: false)

      Logger.debug("Logged 'escalation skipped' to event_logs for event #{event.id}")
    rescue
      e ->
        Logger.error("Failed to log 'escalation skipped' to event_logs: #{inspect(e)}")
    end
  end

  @doc """
  Log when an event is transformed by a rule action.
  """
  def log_event_transformed(workspace_id, event, action, changes) do
    try do
      changes_description = build_transform_description(changes)
      changes_for_json = serialize_changes(changes)

      EventLog
      |> Ash.Changeset.for_create(
        :create,
        %{
          workspace_id: workspace_id,
          level: "info",
          title: "Event Transformed",
          alert_content: "Event '#{event.title}' was transformed: #{changes_description}",
          error_code: "event_transformed",
          event_id: event.id,
          tags: ["transform", "rule_action", to_string(event.level)],
          payload: %{
            event_id: event.id,
            event_title: event.title,
            event_level: to_string(event.level),
            transformations: changes_for_json,
            action: action
          },
          occurred_at: DateTime.utc_now()
        },
        authorize?: false
      )
      |> Ash.create!(tenant: workspace_id, authorize?: false)

      Logger.debug("Logged 'event transformed' to event_logs for event #{event.id}")
    rescue
      e ->
        Logger.error("Failed to log 'event transformed' to event_logs: #{inspect(e)}")
    end
  end

  defp build_transform_description(changes) do
    changes
    |> Enum.map(fn
      {:level_changed, old_val, new_val} -> "level #{old_val} → #{new_val}"
      {:priority_changed, old_val, new_val} -> "priority #{old_val} → #{new_val}"
      {:tags_added, tags} -> "added tags: #{Enum.join(tags, ", ")}"
      {:tags_removed, tags} -> "removed tags: #{Enum.join(tags, ", ")}"
      {:metadata_merged, keys} -> "merged metadata keys: #{Enum.join(keys, ", ")}"
      {:metadata_keys_removed, keys} -> "removed metadata keys: #{Enum.join(keys, ", ")}"
    end)
    |> Enum.join("; ")
  end

  defp serialize_changes(changes) do
    Enum.map(changes, fn
      {:level_changed, old_val, new_val} ->
        %{type: "level_changed", old_value: to_string(old_val), new_value: to_string(new_val)}

      {:priority_changed, old_val, new_val} ->
        %{
          type: "priority_changed",
          old_value: to_string(old_val),
          new_value: to_string(new_val)
        }

      {:tags_added, tags} ->
        %{type: "tags_added", tags: tags}

      {:tags_removed, tags} ->
        %{type: "tags_removed", tags: tags}

      {:metadata_merged, keys} ->
        %{type: "metadata_merged", keys: keys}

      {:metadata_keys_removed, keys} ->
        %{type: "metadata_keys_removed", keys: keys}
    end)
  end

  defp event_age_minutes(event) do
    seconds = DateTime.diff(DateTime.utc_now(), event.occurred_at)
    div(seconds, 60)
  end

  defp count_enabled_rules(workspace_id) do
    try do
      Rule
      |> Ash.Query.filter(is_enabled == true)
      |> Ash.read!(tenant: workspace_id, authorize?: false)
      |> length()
    rescue
      _ -> 0
    end
  end

  defp format_error(error) when is_binary(error), do: error
  defp format_error(error) when is_atom(error), do: to_string(error)
  defp format_error(%{__struct__: _} = error), do: Exception.message(error)
  defp format_error({:api_error, code, msg}), do: "API error #{code}: #{msg}"
  defp format_error({:http_error, status, body}), do: "HTTP #{status}: #{inspect(body)}"
  defp format_error(error), do: inspect(error)
end
