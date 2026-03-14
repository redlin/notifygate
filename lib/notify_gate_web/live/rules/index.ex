defmodule NotifyGateWeb.RulesLive.Index do
  use NotifyGateWeb, :live_view

  alias NotifyGate.Events
  require Ash.Query

  @impl true
  def mount(_params, _session, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    current_user = socket.assigns[:current_user]

    # Debug logging
    require Logger

    Logger.debug(
      "RulesLive.Index mount - workspace_id: #{inspect(workspace_id)}, current_user: #{inspect(current_user)}"
    )

    workspaces = list_user_workspaces(current_user)

    workspace_name =
      Enum.find(workspaces, fn w -> w.id == workspace_id end)
      |> case do
        nil -> "Unknown"
        ws -> ws.name
      end

    initials = get_user_initials(current_user.email)

    {:ok,
     socket
     |> assign(:page_title, "Rules")
     |> assign(:active_path, "/dashboard/rules")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:show_form, false)
     |> assign(:selected_rule, nil)
     |> assign(:form, to_form(%{}))
     |> assign(:rules, [])
     |> assign(:current_step, 1)
     |> assign(:actions, [])
     |> assign(:validation_errors, %{})
     |> assign(:connectors, [])
     |> assign(:templates, [])
     |> load_rules()
     |> load_connectors()
     |> load_templates()}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("new_rule", _params, socket) do
    form_data = %{
      "name" => "",
      "priority" => "10",
      "is_enabled" => true,
      "stop_on_match" => false,
      # Scope
      "scope_project" => "",
      "scope_module" => "",
      # Match conditions
      "match_levels" => "",
      "match_environment" => "",
      "match_tags_any" => "",
      "match_tags_all" => "",
      "match_event_type" => "",
      "match_dedup_prefix" => "",
      "match_title_regex" => "",
      "match_metadata" => "",
      # Schedule
      "schedule_timezone" => "UTC",
      "schedule_time_range" => ""
    }

    {:noreply,
     socket
     |> assign(:show_form, true)
     |> assign(:selected_rule, nil)
     |> assign(:form, to_form(form_data))
     |> assign(:current_step, 1)
     |> assign(:actions, [])
     |> assign(:validation_errors, %{})}
  end

  def handle_event("edit_rule", %{"id" => rule_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    require Logger

    rule =
      Events.Rule
      |> Ash.Query.filter(id == ^rule_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    Logger.debug("edit_rule - rule.actions: #{inspect(rule.actions)}")
    Logger.debug("edit_rule - rule.actions type: #{inspect(rule.actions |> Enum.map(&is_map/1))}")

    # Prepare form data from existing rule
    form_data = %{
      "name" => rule.name,
      "priority" => to_string(rule.priority),
      "is_enabled" => rule.is_enabled,
      "stop_on_match" => rule.stop_on_match,
      # Scope
      "scope_project" => get_in(rule.scope, ["project"]) || "",
      "scope_module" => get_in(rule.scope, ["module"]) || "",
      # Match conditions
      "match_levels" => format_array(get_in(rule.match, ["level"])),
      "match_environment" => format_array(get_in(rule.match, ["environment"])),
      "match_tags_any" => format_array(get_in(rule.match, ["tags_any"])),
      "match_tags_all" => format_array(get_in(rule.match, ["tags_all"])),
      # Support both old event_key and new event_type for backward compatibility
      "match_event_type" =>
        format_array(get_in(rule.match, ["event_type"]) || get_in(rule.match, ["event_key"])),
      "match_dedup_prefix" => format_array(get_in(rule.match, ["dedup_key_prefix"])),
      "match_title_regex" => get_in(rule.match, ["title_regex"]) || "",
      "match_metadata" => format_kv_map(get_in(rule.match, ["metadata_match"])),
      # Schedule
      "schedule_timezone" => get_in(rule.schedule, ["timezone"]) || "UTC",
      "schedule_time_range" =>
        format_time_ranges(get_in(rule.schedule, ["only_when", "time_ranges"]))
    }

    {:noreply,
     socket
     |> assign(:show_form, true)
     |> assign(:selected_rule, rule)
     |> assign(:form, to_form(form_data))
     |> assign(:current_step, 1)
     |> assign(:actions, rule.actions || [])
     |> assign(:validation_errors, %{})}
  end

  def handle_event("update_form", params, socket) do
    # Normalize checkbox values (unchecked checkboxes don't send any value)
    normalized_params =
      params
      |> Map.put_new("is_enabled", "false")
      |> Map.put_new("stop_on_match", "false")

    # Update form data as user types
    {:noreply, assign(socket, :form, to_form(normalized_params))}
  end

  def handle_event("goto_step", %{"step" => step_str}, socket) do
    step = String.to_integer(step_str)
    {:noreply, assign(socket, :current_step, step)}
  end

  def handle_event("next_step", _params, socket) do
    current_step = socket.assigns[:current_step]
    form_data = socket.assigns[:form].params

    case validate_step(current_step, form_data, socket.assigns[:actions]) do
      {:ok, error_map} ->
        next_step = min(current_step + 1, 4)

        {:noreply,
         socket
         |> assign(:current_step, next_step)
         |> assign(:validation_errors, error_map)}

      {:error, error_map} ->
        {:noreply,
         socket
         |> assign(:validation_errors, error_map)
         |> put_flash(:error, format_validation_errors(error_map))}
    end
  end

  def handle_event("prev_step", _params, socket) do
    current_step = socket.assigns[:current_step]
    prev_step = max(current_step - 1, 1)
    {:noreply, assign(socket, :current_step, prev_step)}
  end

  # Action management events
  def handle_event("add_action", %{"type" => type}, socket) do
    actions = socket.assigns[:actions] || []

    new_action =
      case type do
        "throttle" ->
          %{"type" => "throttle", "key" => "event_type", "window_seconds" => 300, "burst" => 3}

        "mute" ->
          %{"type" => "mute", "reason" => ""}

        "route" ->
          %{"type" => "route", "connectors" => []}

        "escalate" ->
          %{"type" => "escalate", "after_seconds" => 900, "to" => []}

        "transform" ->
          %{"type" => "transform", "set_level" => "", "add_tags" => []}

        _ ->
          %{"type" => type}
      end

    {:noreply, assign(socket, :actions, actions ++ [new_action])}
  end

  def handle_event("remove_action", %{"index" => index_str}, socket) do
    index = String.to_integer(index_str)
    actions = socket.assigns[:actions] || []
    {:noreply, assign(socket, :actions, List.delete_at(actions, index))}
  end

  def handle_event("update_action_field", params, socket) do
    require Logger
    Logger.debug("update_action_field params: #{inspect(params)}")

    # Extract index and field from phx-value-* attributes
    index_str = params["index"]
    field = params["field"]

    # For phx-change on select, value comes from the select element's ID
    # For phx-blur on input, value comes from "value" key
    value =
      case params do
        %{"value" => val} -> val
        %{"_target" => [target_id]} -> params[target_id]
        _ -> params[field]
      end

    if is_nil(index_str) or is_nil(field) or is_nil(value) do
      Logger.warning("update_action_field missing required params: #{inspect(params)}")
      {:noreply, socket}
    else
      index = String.to_integer(index_str)
      actions = socket.assigns[:actions] || []
      action = Enum.at(actions, index)

      # Special handling for JSON metadata field with validation
      case field do
        "set_metadata" ->
          case validate_json_metadata(value) do
            {:ok, _parsed_value} ->
              updated_action =
                action
                |> Map.put(field, value)
                |> Map.delete("_metadata_error")

              updated_actions = List.replace_at(actions, index, updated_action)
              {:noreply, assign(socket, :actions, updated_actions)}

            {:error, error_msg} ->
              updated_action =
                action
                |> Map.put(field, value)
                |> Map.put("_metadata_error", error_msg)

              updated_actions = List.replace_at(actions, index, updated_action)
              {:noreply, assign(socket, :actions, updated_actions)}
          end

        _ ->
          updated_action =
            action
            |> Map.put(field, parse_action_value(value))
            |> Map.delete("_metadata_error")

          updated_actions = List.replace_at(actions, index, updated_action)
          {:noreply, assign(socket, :actions, updated_actions)}
      end
    end
  end

  def handle_event(
        "add_connector",
        %{"action_index" => index_str, "connector_id" => connector_id},
        socket
      ) do
    # Validate connector_id is not empty
    if is_nil(connector_id) or String.trim(connector_id) == "" do
      {:noreply, put_flash(socket, :error, "Please select a connector first")}
    else
      index = String.to_integer(index_str)
      actions = socket.assigns[:actions] || []
      action = Enum.at(actions, index)

      new_connector_ref = %{"connector_id" => connector_id, "template_id" => ""}

      updated_action =
        Map.update(action, "connectors", [new_connector_ref], fn connectors ->
          connectors ++ [new_connector_ref]
        end)

      {:noreply, assign(socket, :actions, List.replace_at(actions, index, updated_action))}
    end
  end

  def handle_event("update_connector_template", params, socket) do
    # Extract from the _target to get the select name
    target = params["_target"] |> List.first()
    # Extract action_idx and connector_idx from the name like "template_0_1"
    [_, action_idx_str, connector_idx_str] = String.split(target, "_")

    action_idx = String.to_integer(action_idx_str)
    connector_idx = String.to_integer(connector_idx_str)
    template_id = params[target] || ""

    actions = socket.assigns[:actions] || []
    action = Enum.at(actions, action_idx)

    connectors = action["connectors"] || []

    updated_connector =
      Enum.at(connectors, connector_idx)
      |> Map.put("template_id", template_id)

    updated_connectors = List.replace_at(connectors, connector_idx, updated_connector)
    updated_action = Map.put(action, "connectors", updated_connectors)
    updated_actions = List.replace_at(actions, action_idx, updated_action)

    {:noreply, assign(socket, :actions, updated_actions)}
  end

  def handle_event(
        "remove_connector",
        %{"action_index" => action_idx_str, "connector_index" => connector_idx_str},
        socket
      ) do
    action_idx = String.to_integer(action_idx_str)
    connector_idx = String.to_integer(connector_idx_str)
    actions = socket.assigns[:actions] || []
    action = Enum.at(actions, action_idx)

    updated_connectors = List.delete_at(action["connectors"] || [], connector_idx)
    updated_action = Map.put(action, "connectors", updated_connectors)

    {:noreply, assign(socket, :actions, List.replace_at(actions, action_idx, updated_action))}
  end

  def handle_event(
        "add_escalate_connector",
        %{"action_index" => index_str, "connector_id" => connector_id},
        socket
      ) do
    # Validate connector_id is not empty
    if is_nil(connector_id) or String.trim(connector_id) == "" do
      {:noreply, put_flash(socket, :error, "Please select a connector first")}
    else
      index = String.to_integer(index_str)
      actions = socket.assigns[:actions] || []
      action = Enum.at(actions, index)

      new_connector_ref = %{"connector_id" => connector_id, "template_id" => ""}

      updated_action =
        Map.update(action, "to", [new_connector_ref], fn connectors ->
          connectors ++ [new_connector_ref]
        end)

      {:noreply, assign(socket, :actions, List.replace_at(actions, index, updated_action))}
    end
  end

  def handle_event("update_escalate_connector_template", params, socket) do
    # Extract from the _target to get the select name
    target = params["_target"] |> List.first()
    # Extract action_idx and connector_idx from the name like "escalate_template_0_1"
    [_, _, action_idx_str, connector_idx_str] = String.split(target, "_")

    action_idx = String.to_integer(action_idx_str)
    connector_idx = String.to_integer(connector_idx_str)
    template_id = params[target] || ""

    actions = socket.assigns[:actions] || []
    action = Enum.at(actions, action_idx)

    connectors = action["to"] || []

    updated_connector =
      Enum.at(connectors, connector_idx)
      |> Map.put("template_id", template_id)

    updated_connectors = List.replace_at(connectors, connector_idx, updated_connector)
    updated_action = Map.put(action, "to", updated_connectors)
    updated_actions = List.replace_at(actions, action_idx, updated_action)

    {:noreply, assign(socket, :actions, updated_actions)}
  end

  def handle_event(
        "remove_escalate_connector",
        %{"action_index" => action_idx_str, "connector_index" => connector_idx_str},
        socket
      ) do
    action_idx = String.to_integer(action_idx_str)
    connector_idx = String.to_integer(connector_idx_str)
    actions = socket.assigns[:actions] || []
    action = Enum.at(actions, action_idx)

    updated_connectors = List.delete_at(action["to"] || [], connector_idx)
    updated_action = Map.put(action, "to", updated_connectors)

    {:noreply, assign(socket, :actions, List.replace_at(actions, action_idx, updated_action))}
  end

  def handle_event("toggle_rule", %{"id" => rule_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    rule =
      Events.Rule
      |> Ash.Query.filter(id == ^rule_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    rule
    |> Ash.Changeset.for_update(:update, %{is_enabled: !rule.is_enabled})
    |> Ash.update!(tenant: workspace_id, authorize?: false)

    {:noreply, load_rules(socket)}
  end

  def handle_event("delete_rule", %{"id" => rule_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    Events.Rule
    |> Ash.Query.filter(id == ^rule_id)
    |> Ash.read_one!(tenant: workspace_id, authorize?: false)
    |> Ash.destroy!(tenant: workspace_id, authorize?: false)

    {:noreply, load_rules(socket)}
  end

  def handle_event("close_form", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_form, false)
     |> assign(:selected_rule, nil)
     |> assign(:form, to_form(%{}))
     |> assign(:actions, [])}
  end

  def handle_event("save_rule", params, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    selected_rule = socket.assigns[:selected_rule]
    actions = socket.assigns[:actions] || []

    require Logger

    # Normalize checkbox values (unchecked checkboxes don't send any value)
    normalized_params =
      params
      |> Map.put_new("is_enabled", "false")
      |> Map.put_new("stop_on_match", "false")

    # Validate all steps before saving
    all_error_maps =
      [1, 2, 3, 4]
      |> Enum.reduce(%{}, fn step, acc ->
        case validate_step(step, normalized_params, actions) do
          {:ok, _} -> acc
          {:error, errors} -> Map.merge(acc, errors)
        end
      end)

    if all_error_maps != %{} do
      {:noreply,
       socket
       |> assign(:validation_errors, all_error_maps)
       |> put_flash(:error, "Validation failed: " <> format_validation_errors(all_error_maps))}
    else
      save_rule_impl(workspace_id, selected_rule, normalized_params, actions, socket)
    end
  end

  def handle_event("reorder", %{"ids" => ids}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    require Logger
    Logger.debug("reorder - received ids: #{inspect(ids)}")

    # Update priorities based on new order
    ids
    |> Enum.with_index(1)
    |> Enum.each(fn {rule_id, new_priority} ->
      rule =
        Events.Rule
        |> Ash.Query.filter(id == ^rule_id)
        |> Ash.read_one!(tenant: workspace_id, authorize?: false)

      rule
      |> Ash.Changeset.for_update(:update, %{priority: new_priority * 10})
      |> Ash.update!(tenant: workspace_id, authorize?: false)
    end)

    {:noreply, load_rules(socket)}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/rules?ws=#{workspace_id}")}
  end

  defp save_rule_impl(workspace_id, selected_rule, params, actions, socket) do
    require Logger

    # Build scope map
    scope =
      %{}
      |> maybe_put("project", params["scope_project"])
      |> maybe_put("module", params["scope_module"])

    # Build match map with all conditions
    match =
      %{}
      |> maybe_put("level", parse_comma_array(params["match_levels"]))
      |> maybe_put("environment", parse_comma_array(params["match_environment"]))
      |> maybe_put("tags_any", parse_comma_array(params["match_tags_any"]))
      |> maybe_put("tags_all", parse_comma_array(params["match_tags_all"]))
      # Use event_type (new preferred field name that matches events.type column)
      |> maybe_put("event_type", parse_comma_array(params["match_event_type"]))
      |> maybe_put("dedup_key_prefix", parse_comma_array(params["match_dedup_prefix"]))
      |> maybe_put("title_regex", params["match_title_regex"])
      |> maybe_put("metadata_match", parse_kv_string(params["match_metadata"]))

    # Actions already passed from save_rule handler
    Logger.debug("save_rule_impl - actions from socket: #{inspect(actions)}")

    # Build schedule map
    schedule_base = %{
      "active" => true,
      "timezone" => params["schedule_timezone"] || "UTC"
    }

    schedule =
      schedule_base
      |> maybe_put("only_when", build_only_when(params["schedule_time_range"]))

    # Build attributes (workspace_id only needed for create)
    base_attrs = %{
      name: params["name"],
      priority: String.to_integer(params["priority"] || "10"),
      is_enabled: params["is_enabled"] == "true",
      stop_on_match: params["stop_on_match"] == "true",
      scope: scope,
      match: match,
      schedule: schedule,
      actions: actions
    }

    result =
      if selected_rule do
        # Update existing rule (no workspace_id needed)
        Logger.debug("save_rule - update attrs: #{inspect(base_attrs)}")
        changeset = Ash.Changeset.for_update(selected_rule, :update, base_attrs)
        Logger.debug("save_rule - changeset: #{inspect(changeset)}")
        Ash.update(changeset, tenant: workspace_id, authorize?: false)
      else
        # Create new rule (workspace_id required)
        create_attrs = Map.put(base_attrs, :workspace_id, workspace_id)
        Logger.debug("save_rule - create attrs: #{inspect(create_attrs)}")
        changeset = Ash.Changeset.for_create(Events.Rule, :create, create_attrs)
        Logger.debug("save_rule - changeset: #{inspect(changeset)}")
        Ash.create(changeset, tenant: workspace_id, authorize?: false)
      end

    case result do
      {:ok, _rule} ->
        {:noreply,
         socket
         |> assign(:show_form, false)
         |> assign(:selected_rule, nil)
         |> assign(:form, to_form(%{}))
         |> load_rules()
         |> put_flash(:info, "Rule saved successfully")}

      {:error, message} when is_binary(message) ->
        {:noreply,
         socket
         |> put_flash(:warning, message)}

      {:error, changeset} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to save rule: #{inspect(changeset.errors)}")}
    end
  end

  defp load_rules(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    require Logger
    Logger.debug("load_rules - workspace_id: #{inspect(workspace_id)}")

    if workspace_id do
      rules =
        Events.Rule
        |> Ash.Query.sort(priority: :asc)
        |> Ash.read!(tenant: workspace_id, authorize?: false)

      Logger.debug("load_rules - Found #{length(rules)} rules")
      Logger.debug("load_rules - Rules: #{inspect(rules)}")

      # Check each rule for disabled connectors
      rules_with_warnings =
        Enum.map(rules, fn rule ->
          disabled_connectors = get_disabled_connectors_for_rule(rule, workspace_id)
          Map.put(rule, :disabled_connectors, disabled_connectors)
        end)

      assign(socket, :rules, rules_with_warnings)
    else
      Logger.error("load_rules - No workspace_id found in socket assigns!")
      assign(socket, :rules, [])
    end
  end

  defp get_disabled_connectors_for_rule(rule, workspace_id) do
    actions = rule.actions || []

    # Collect all connector IDs from route and escalate actions
    connector_ids =
      Enum.flat_map(actions, fn action ->
        case action["type"] do
          "route" ->
            connectors = action["connectors"] || action["channels"] || []

            Enum.map(connectors, fn connector_ref ->
              connector_ref["connector_id"] || connector_ref["channel_id"]
            end)

          "escalate" ->
            to = action["to"] || []

            Enum.map(to, fn connector_ref ->
              connector_ref["connector_id"] || connector_ref["channel_id"]
            end)

          _ ->
            []
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    # Check each connector to see if it's disabled
    Enum.reduce(connector_ids, [], fn connector_id, acc ->
      case Events.Connector
           |> Ash.Query.filter(id == ^connector_id)
           |> Ash.read_one(tenant: workspace_id, authorize?: false) do
        {:ok, connector} ->
          if connector.is_enabled do
            acc
          else
            [connector.name | acc]
          end

        {:error, _} ->
          ["Unknown Connector" | acc]
      end
    end)
  end

  defp load_connectors(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    if workspace_id do
      connectors =
        Events.Connector
        # Load ALL connectors (enabled and disabled) so users can see disabled ones in rules
        |> Ash.Query.sort(name: :asc)
        |> Ash.read!(tenant: workspace_id, authorize?: false)

      assign(socket, :connectors, connectors)
    else
      assign(socket, :connectors, [])
    end
  end

  defp load_templates(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    if workspace_id do
      templates =
        Events.Template
        |> Ash.Query.sort(template_id: :asc)
        |> Ash.read!(tenant: workspace_id, authorize?: false)

      assign(socket, :templates, templates)
    else
      assign(socket, :templates, [])
    end
  end

  defp list_user_workspaces(user) do
    # Ash policies will automatically filter to only workspaces the user is a member of
    NotifyGate.Workspaces.Workspace
    |> Ash.read!(actor: user, authorize?: true)
  end

  defp get_user_initials(email) do
    email
    |> to_string()
    |> String.split("@")
    |> List.first()
    |> String.slice(0, 2)
    |> String.upcase()
  end

  # Validation functions
  defp validate_step(step, form_data, actions) do
    error_map =
      case step do
        1 -> validate_basic_step(form_data)
        2 -> validate_match_step(form_data)
        3 -> validate_actions_step(actions)
        4 -> validate_schedule_step(form_data)
        _ -> %{}
      end

    if error_map == %{}, do: {:ok, %{}}, else: {:error, error_map}
  end

  defp validate_basic_step(form_data) do
    error_map = %{}

    error_map =
      if is_nil(form_data["name"]) or String.trim(form_data["name"] || "") == "" do
        Map.put(error_map, :name, "Rule name is required")
      else
        error_map
      end

    error_map =
      case Integer.parse(form_data["priority"] || "10") do
        {priority, _} when priority < 1 ->
          Map.put(error_map, :priority, "Priority must be at least 1")

        {_priority, _} ->
          error_map

        :error ->
          Map.put(error_map, :priority, "Priority must be a valid number")
      end

    error_map
  end

  defp validate_match_step(_form_data) do
    # Match conditions are all optional
    %{}
  end

  defp validate_actions_step(actions) do
    error_map = %{}

    # Check action count constraints
    error_map =
      cond do
        length(actions) == 0 ->
          Map.put(error_map, :actions_count, "At least one action is required")

        length(actions) > 10 ->
          Map.put(error_map, :actions_count, "Maximum 10 actions allowed")

        true ->
          error_map
      end

    # Validate each action's parameters
    error_map =
      Enum.reduce(Enum.with_index(actions), error_map, fn {action, idx}, acc ->
        case action["type"] do
          "throttle" ->
            validate_throttle_action(action, idx, acc)

          _ ->
            acc
        end
      end)

    # Validate individual actions
    action_errors =
      actions
      |> Enum.with_index()
      |> Enum.reduce(%{}, fn {action, index}, acc ->
        action_errors = validate_action(action, index)

        if action_errors == %{} do
          acc
        else
          Map.put(acc, :"action_#{index}", action_errors)
        end
      end)

    Map.merge(error_map, action_errors)
  end

  defp validate_action(action, index) do
    case action["type"] do
      "route" ->
        connectors = action["connectors"] || []

        if connectors == [] do
          %{connectors: "At least one connector is required"}
        else
          connector_errors =
            connectors
            |> Enum.with_index()
            |> Enum.reduce(%{}, fn {connector_ref, conn_idx}, acc ->
              conn_errors = validate_connector_ref(connector_ref, index, conn_idx)

              if conn_errors == %{} do
                acc
              else
                Map.put(acc, :"connector_#{conn_idx}", conn_errors)
              end
            end)

          if connector_errors == %{}, do: %{}, else: %{connectors: connector_errors}
        end

      "escalate" ->
        to = action["to"] || []

        if to == [] do
          %{to: "At least one escalation target is required"}
        else
          # Validate each connector reference
          errors =
            to
            |> Enum.with_index()
            |> Enum.reduce(%{}, fn {connector_ref, idx}, acc ->
              if is_nil(connector_ref["connector_id"]) or
                   String.trim(connector_ref["connector_id"] || "") == "" do
                Map.put(acc, :"connector_#{idx}", "Connector is required")
              else
                acc
              end
            end)

          if map_size(errors) > 0 do
            errors
          else
            %{}
          end
        end

      "throttle" ->
        error_map = %{}

        error_map =
          if is_nil(action["window_seconds"]) or action["window_seconds"] <= 0 do
            Map.put(error_map, :window_seconds, "Window seconds must be greater than 0")
          else
            error_map
          end

        error_map =
          if is_nil(action["burst"]) or action["burst"] <= 0 do
            Map.put(error_map, :burst, "Burst must be greater than 0")
          else
            error_map
          end

        error_map

      "transform" ->
        error_map = %{}

        # Check if there's a metadata error stored in the action
        error_map =
          if action["_metadata_error"] do
            Map.put(
              error_map,
              :set_metadata,
              "Invalid JSON metadata: #{action["_metadata_error"]}"
            )
          else
            error_map
          end

        error_map

      _ ->
        %{}
    end
  end

  defp validate_connector_ref(connector_ref, _action_idx, _conn_idx) do
    if is_nil(connector_ref["connector_id"]) or
         String.trim(connector_ref["connector_id"] || "") == "" do
      %{connector_id: "Connector is required"}
    else
      %{}
    end
  end

  defp validate_schedule_step(form_data) do
    error_map = %{}

    # Validate time range format if present
    error_map =
      case form_data["schedule_time_range"] do
        nil ->
          error_map

        "" ->
          error_map

        time_range ->
          if valid_time_range_format?(time_range) do
            error_map
          else
            Map.put(
              error_map,
              :schedule_time_range,
              "Invalid format. Use HH:MM-HH:MM (e.g., 09:00-17:00)"
            )
          end
      end

    error_map
  end

  defp validate_throttle_action(action, idx, error_map) do
    window_seconds = action["window_seconds"]
    burst = action["burst"]

    error_map =
      case window_seconds do
        nil ->
          error_map

        val when is_integer(val) and val < 1 ->
          Map.put(error_map, :"throttle_#{idx}_window", "Window must be at least 1 second")

        val when is_binary(val) ->
          case Integer.parse(val) do
            {n, _} when n < 1 ->
              Map.put(error_map, :"throttle_#{idx}_window", "Window must be at least 1 second")

            {_, _} ->
              error_map

            :error ->
              Map.put(error_map, :"throttle_#{idx}_window", "Window must be a valid number")
          end

        _ ->
          error_map
      end

    error_map =
      case burst do
        nil ->
          error_map

        val when is_integer(val) and val < 1 ->
          Map.put(error_map, :"throttle_#{idx}_burst", "Burst must be at least 1")

        val when is_binary(val) ->
          case Integer.parse(val) do
            {n, _} when n < 1 ->
              Map.put(error_map, :"throttle_#{idx}_burst", "Burst must be at least 1")

            {_, _} ->
              error_map

            :error ->
              Map.put(error_map, :"throttle_#{idx}_burst", "Burst must be a valid number")
          end

        _ ->
          error_map
      end

    error_map
  end

  defp valid_time_range_format?(time_range) do
    case String.split(time_range, "-") do
      [start_str, end_str] ->
        valid_time_format?(String.trim(start_str)) and valid_time_format?(String.trim(end_str))

      _ ->
        false
    end
  end

  defp valid_time_format?(time_str) do
    case String.split(time_str, ":") do
      [hour_str, minute_str] ->
        with {hour, ""} <- Integer.parse(hour_str),
             {minute, ""} <- Integer.parse(minute_str),
             true <- hour >= 0 and hour <= 23,
             true <- minute >= 0 and minute <= 59 do
          true
        else
          _ -> false
        end

      _ ->
        false
    end
  end

  defp format_validation_errors(error_map) do
    error_map
    |> flatten_errors()
    |> Enum.join(", ")
  end

  defp flatten_errors(error_map) when is_map(error_map) do
    Enum.flat_map(error_map, fn
      {key, value} when is_map(value) ->
        flatten_errors(value)
        |> Enum.map(fn msg -> "#{humanize_key(key)}: #{msg}" end)

      {_key, value} when is_binary(value) ->
        [value]

      {_key, value} ->
        flatten_errors(value)
    end)
  end

  defp flatten_errors(value) when is_binary(value), do: [value]
  defp flatten_errors(_), do: []

  defp humanize_key(key) do
    key
    |> to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  # Helper functions for form processing
  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, _key, ""), do: map
  defp maybe_put(map, _key, []), do: map
  defp maybe_put(map, _key, %{} = empty_map) when map_size(empty_map) == 0, do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp parse_comma_array(nil), do: nil
  defp parse_comma_array(""), do: nil

  defp parse_comma_array(str) when is_binary(str) do
    str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> case do
      [] -> nil
      list -> list
    end
  end

  defp parse_kv_string(nil), do: nil
  defp parse_kv_string(""), do: nil

  defp parse_kv_string(str) when is_binary(str) do
    str
    |> String.split(";")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.reduce(%{}, fn pair, acc ->
      case String.split(pair, "=", parts: 2) do
        [key, value] -> Map.put(acc, String.trim(key), String.trim(value))
        _ -> acc
      end
    end)
    |> case do
      empty when empty == %{} -> nil
      map -> map
    end
  end

  defp parse_action_value(value) when is_binary(value) do
    # Auto parse number & comma list
    cond do
      Regex.match?(~r/^\d+$/, value) ->
        String.to_integer(value)

      String.contains?(value, ",") ->
        value
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))

      true ->
        value
    end
  end

  defp parse_action_value(value), do: value

  # Validates JSON metadata string without crashing the system
  defp validate_json_metadata(value) when is_binary(value) do
    trimmed = String.trim(value)

    cond do
      trimmed == "" ->
        {:ok, nil}

      true ->
        try do
          case Jason.decode(trimmed) do
            {:ok, parsed} when is_map(parsed) ->
              {:ok, parsed}

            {:ok, _non_map} ->
              {:error, "Metadata must be a JSON object (e.g., {\"key\": \"value\"})"}

            {:error, %Jason.DecodeError{} = error} ->
              {:error, "Invalid JSON: #{Exception.message(error)}"}
          end
        rescue
          error ->
            {:error, "JSON parsing failed: #{Exception.message(error)}"}
        end
    end
  end

  defp validate_json_metadata(_value), do: {:ok, nil}

  defp build_only_when(nil), do: nil
  defp build_only_when(""), do: nil

  defp build_only_when(time_range_str) when is_binary(time_range_str) do
    # New format: single time range like "09:00-17:00"
    # Returns: %{"time_ranges" => ["09:00-17:00"]}
    trimmed = String.trim(time_range_str)

    if trimmed == "" do
      nil
    else
      %{"time_ranges" => [trimmed]}
    end
  end

  defp format_array(nil), do: ""
  defp format_array([]), do: ""

  defp format_array(list) when is_list(list) do
    list
    |> Enum.map(&to_string/1)
    |> Enum.join(", ")
  end

  defp format_kv_map(nil), do: ""
  defp format_kv_map(map) when is_map(map) and map_size(map) == 0, do: ""

  defp format_kv_map(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} -> "#{k}=#{v}" end)
    |> Enum.join("; ")
  end

  defp format_time_ranges(nil), do: ""
  defp format_time_ranges([]), do: ""

  defp format_time_ranges([first | _rest]) when is_binary(first) do
    # For single time range display, just show the first one
    first
  end

  defp format_time_ranges(_), do: ""
end
