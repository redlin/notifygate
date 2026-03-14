defmodule NotifyGate.Rules.Engine do
  @moduledoc """
  Rule matching and execution engine implementing Condition → Action pattern.

  ## Execution Flow
  1. Load enabled rules ordered by priority (lower number = higher priority)
  2. For each rule:
     - Check if scope matches (hierarchy: tenant → project → module)
     - Check if match conditions satisfy
     - Check if schedule allows (silence windows, active hours)
     - Apply actions in order (throttle, mute, route, escalate, transform)
     - If stop_on_match, halt execution

  ## Architecture

  The engine delegates to specialized modules:
  - `Rules.Matchers` - Scope and match condition logic
  - `Rules.Scheduler` - Schedule and silence window logic
  - `Rules.Actions` - Action execution (throttle, mute, route, escalate, transform)
  - `Rules.Renderer` - Message template rendering
  - `Rules.EventLogger` - EventLog creation for tracking
  """

  alias NotifyGate.Events.Rule
  alias NotifyGate.Rules.{Actions, Matchers, Scheduler, EventLogger}
  require Ash.Query
  require Logger

  @doc """
  Main entry point for event processing.
  Returns updated event with routing_decision and destination_results populated.
  """
  def handle_event(event) do
    workspace_id = event.workspace_id

    Logger.info("🎯 Rules Engine - Processing event: #{event.title} (id: #{event.id})")

    # Load enabled rules ordered by priority (lower = higher)
    rules =
      Rule
      |> Ash.Query.filter(workspace_id == ^workspace_id and is_enabled == true)
      |> Ash.Query.sort(priority: :asc)
      |> Ash.read!(tenant: workspace_id, authorize?: false)

    Logger.info("📋 Found #{length(rules)} enabled rules to evaluate")

    Enum.each(rules, fn rule ->
      Logger.debug("  - Rule: #{rule.name} (priority: #{rule.priority})")
    end)

    # Execute rule matching and actions
    result = process_rules(rules, event, workspace_id)

    # Log outcomes
    log_processing_result(result, event, workspace_id)

    # Update event with routing decision
    updated_event = build_updated_event(result)

    {:ok, updated_event}
  end

  # Process all rules against the event
  defp process_rules(rules, event, workspace_id) do
    Enum.reduce_while(
      rules,
      %{event: event, matched: [], muted: false, silenced: [], applied_actions: []},
      fn rule, acc ->
        rule_matches = Matchers.rule_applies?(rule, acc.event)
        in_silence = Scheduler.in_silence_window?(rule)

        cond do
          # Rule matches and is not silenced - execute actions
          rule_matches and not in_silence ->
            Logger.info("✅ Rule '#{rule.name}' matches event #{acc.event.id}")

            # Apply actions
            action_result = Actions.apply_all(rule.actions, acc.event, workspace_id)

            # Build rule info with actions summary
            rule_info = %{
              id: rule.id,
              name: rule.name,
              priority: rule.priority,
              actions: summarize_actions(rule.actions, workspace_id),
              muted: action_result.muted,
              stop_on_match: rule.stop_on_match
            }

            new_acc = %{
              event: %{action_result.event | destination_results: action_result.routed},
              matched: [rule_info | acc.matched],
              muted: acc.muted or action_result.muted,
              silenced: acc.silenced,
              applied_actions: acc.applied_actions ++ rule.actions
            }

            # Stop if rule configured to stop on match
            if rule.stop_on_match do
              {:halt, new_acc}
            else
              {:cont, new_acc}
            end

          # Rule matches but is silenced due to schedule
          rule_matches and in_silence ->
            Logger.info("🔕 Rule '#{rule.name}' matches but silenced (outside active hours)")
            {:cont, %{acc | silenced: [rule.name | acc.silenced]}}

          # Rule doesn't match
          true ->
            {:cont, acc}
        end
      end
    )
  end

  # Summarize actions for the routing decision
  defp summarize_actions(actions, workspace_id) do
    Enum.map(actions, fn action ->
      case action["type"] do
        "throttle" ->
          %{
            type: "throttle",
            key: action["key"],
            window_seconds: action["window_seconds"],
            burst: action["burst"]
          }

        "mute" ->
          %{type: "mute", reason: action["reason"]}

        "route" ->
          # Support both "connectors" and "channels" (backward compatibility)
          connectors = action["connectors"] || action["channels"] || []

          # Enrich connector info with names
          enriched_connectors = enrich_connectors(connectors, workspace_id)

          %{
            type: "route",
            connector_count: length(connectors),
            connectors: enriched_connectors,
            configured: connectors != []
          }

        "escalate" ->
          to_channels = action["to"] || []

          # Enrich channel info with names
          enriched_channels = enrich_connectors(to_channels, workspace_id)

          %{
            type: "escalate",
            after_seconds: action["after_seconds"],
            to_channel_count: length(to_channels),
            to_channels: enriched_channels
          }

        "transform" ->
          %{
            type: "transform",
            set_level: action["set_level"],
            add_tags: action["add_tags"],
            remove_tags: action["remove_tags"],
            set_priority: action["set_priority"]
          }

        _ ->
          %{type: action["type"]}
      end
    end)
  end

  # Enrich connector references with names
  defp enrich_connectors(connectors, workspace_id) do
    if Enum.empty?(connectors) do
      []
    else
      # Extract all connector IDs (support both new and legacy formats)
      connector_ids =
        Enum.map(connectors, fn connector_ref ->
          case connector_ref do
            # New format: connector_id
            %{"connector_id" => connector_id} -> connector_id
            # Legacy format: channel_id
            %{"channel_id" => channel_id} -> channel_id
            # Plain string ID
            connector_id when is_binary(connector_id) -> connector_id
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      # Fetch all connectors in a single query
      connector_map = fetch_connectors_map(connector_ids, workspace_id)

      # Enrich each connector reference
      Enum.map(connectors, fn connector_ref ->
        case connector_ref do
          # New format: map with connector_id
          %{"connector_id" => connector_id} = ref ->
            connector = Map.get(connector_map, connector_id)

            Map.merge(ref, %{
              "connector_name" => connector && connector.name,
              "connector_kind" => connector && connector.kind
            })

          # Legacy format: map with channel_id (used by older rules)
          %{"channel_id" => channel_id} = ref ->
            connector = Map.get(connector_map, channel_id)

            # Normalize to new format while preserving original fields
            Map.merge(ref, %{
              "connector_id" => channel_id,
              "connector_name" => connector && connector.name,
              "connector_kind" => connector && connector.kind
            })

          # Legacy format: plain string connector ID
          connector_id when is_binary(connector_id) ->
            connector = Map.get(connector_map, connector_id)

            %{
              "connector_id" => connector_id,
              "connector_name" => connector && connector.name,
              "connector_kind" => connector && connector.kind
            }

          # Unknown format
          other ->
            other
        end
      end)
    end
  end

  # Fetch all connectors by IDs in a single query and return as a map
  defp fetch_connectors_map(connector_ids, workspace_id) do
    alias NotifyGate.Events.Connector

    if Enum.empty?(connector_ids) do
      %{}
    else
      try do
        Connector
        |> Ash.Query.filter(id in ^connector_ids)
        |> Ash.read!(tenant: workspace_id, authorize?: false)
        |> Map.new(fn connector -> {connector.id, connector} end)
      rescue
        _ -> %{}
      end
    end
  end

  # Log the processing result
  defp log_processing_result(result, event, workspace_id) do
    cond do
      Enum.empty?(result.matched) and Enum.empty?(result.silenced) ->
        Logger.warning(
          "⚠️ No rules matched event #{event.id} (title: #{event.title}, level: #{event.level})"
        )

        EventLogger.log_no_match(workspace_id, event)

      Enum.empty?(result.matched) and not Enum.empty?(result.silenced) ->
        Logger.info(
          "🔕 Rules matched but all silenced: #{Enum.join(result.silenced, ", ")} (event: #{event.title})"
        )

        EventLogger.log_silenced_by_schedule(workspace_id, event, result.silenced)

      true ->
        :ok
    end
  end

  # Build the updated event with routing decision
  defp build_updated_event(result) do
    %{
      result.event
      | routing_decision: %{
          matched_rules: Enum.reverse(result.matched),
          total_matched: length(result.matched),
          muted: result.muted,
          mute_reason: get_mute_reason(result.matched),
          silenced_rules: result.silenced,
          timestamp: DateTime.to_iso8601(DateTime.utc_now())
        }
    }
  end

  # Extract mute reason from matched rules
  defp get_mute_reason(matched_rules) do
    matched_rules
    |> Enum.find_value(fn rule ->
      if rule.muted do
        Enum.find_value(rule.actions, fn action ->
          if action.type == "mute", do: action.reason
        end)
      end
    end)
  end
end
