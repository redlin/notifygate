defmodule NotifyGateWeb.EventsLive.Index do
  use NotifyGateWeb, :live_view

  alias NotifyGate.Events
  require Ash.Query

  @impl true
  def mount(_params, _session, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    current_user = socket.assigns.current_user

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
     |> assign(:page_title, "All Events")
     |> assign(:active_path, "/dashboard/events")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:filter_level, "all")
     |> assign(:filter_status, "all")
     |> assign(:filter_source, "all")
     |> assign(:filter_search, "")
     |> assign(:page, 1)
     |> assign(:per_page, 20)
     |> assign(:total_count, 0)
     |> assign(:events, [])
     |> assign(:selected_event, nil)
     |> load_events()}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("filter", params, socket) do
    socket =
      socket
      |> assign(:page, 1)

    socket =
      if Map.has_key?(params, "level") do
        assign(socket, :filter_level, params["level"])
      else
        socket
      end

    socket =
      if Map.has_key?(params, "status") do
        assign(socket, :filter_status, params["status"])
      else
        socket
      end

    socket =
      if Map.has_key?(params, "source") do
        assign(socket, :filter_source, params["source"])
      else
        socket
      end

    socket =
      if Map.has_key?(params, "search") do
        assign(socket, :filter_search, params["search"])
      else
        socket
      end

    {:noreply, load_events(socket)}
  end

  def handle_event("goto_page", %{"page" => page}, socket) do
    page_num = String.to_integer(page)

    {:noreply,
     socket
     |> assign(:page, page_num)
     |> load_events()}
  end

  def handle_event("update_status", %{"id" => event_id, "status" => status}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    Events.Event
    |> Ash.Query.filter(id == ^event_id)
    |> Ash.read_one!(tenant: workspace_id, authorize?: false)
    |> Ash.Changeset.for_update(:update_status, %{status: String.to_existing_atom(status)})
    |> Ash.update!(tenant: workspace_id, authorize?: false)

    {:noreply,
     socket
     |> assign(:selected_event, nil)
     |> load_events()}
  end

  def handle_event("show_event_details", %{"id" => event_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    event =
      Events.Event
      |> Ash.Query.filter(id == ^event_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    {:noreply, assign(socket, :selected_event, event)}
  end

  def handle_event("close_event_details", _params, socket) do
    {:noreply, assign(socket, :selected_event, nil)}
  end

  def handle_event("send_to_console", %{"id" => event_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/api-console?event_id=#{event_id}")}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/events?ws=#{workspace_id}")}
  end

  defp load_events(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    if workspace_id do
      query = Events.Event

      query =
        if socket.assigns.filter_level != "all" do
          level = String.to_existing_atom(socket.assigns.filter_level)
          Ash.Query.filter(query, level == ^level)
        else
          query
        end

      query =
        if socket.assigns.filter_status != "all" do
          status = String.to_existing_atom(socket.assigns.filter_status)
          Ash.Query.filter(query, status == ^status)
        else
          query
        end

      query =
        cond do
          socket.assigns.filter_source == "api-console" ->
            Ash.Query.filter(query, source == "api-console")

          socket.assigns.filter_source == "production" ->
            Ash.Query.filter(query, is_nil(source) or source != "api-console")

          true ->
            query
        end

      query =
        if socket.assigns.filter_search != "" do
          search_term = "%#{socket.assigns.filter_search}%"

          Ash.Query.filter(
            query,
            ilike(project, ^search_term) or
              ilike(module, ^search_term) or
              ilike(title, ^search_term) or
              ilike(content, ^search_term) or
              ^socket.assigns.filter_search in tags
          )
        else
          query
        end

      # Get total count
      total_count =
        query
        |> Ash.Query.select([])
        |> Ash.read!(tenant: workspace_id, authorize?: false)
        |> length()

      # Calculate offset
      page = socket.assigns.page
      per_page = socket.assigns.per_page
      offset = (page - 1) * per_page

      # Get paginated events
      events =
        query
        |> Ash.Query.sort(occurred_at: :desc)
        |> Ash.Query.offset(offset)
        |> Ash.Query.limit(per_page)
        |> Ash.read!(tenant: workspace_id, authorize?: false)

      socket
      |> assign(:events, events)
      |> assign(:total_count, total_count)
    else
      socket
      |> assign(:events, [])
      |> assign(:total_count, 0)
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

  defp level_badge_color(:debug), do: "bg-gray-500"
  defp level_badge_color(:info), do: "bg-blue-500"
  defp level_badge_color(:notice), do: "bg-cyan-500"
  defp level_badge_color(:warn), do: "bg-yellow-500"
  defp level_badge_color(:error), do: "bg-orange-500"
  defp level_badge_color(:critical), do: "bg-red-600"
  defp level_badge_color(:alert), do: "bg-red-700"
  defp level_badge_color(:emergency), do: "bg-red-900"
  defp level_badge_color(_), do: "bg-gray-500"

  defp status_badge_color(:open), do: "bg-blue-500"
  defp status_badge_color(:acknowledged), do: "bg-yellow-500"
  defp status_badge_color(:silenced), do: "bg-gray-500"
  defp status_badge_color(:resolved), do: "bg-green-500"
  defp status_badge_color(_), do: "bg-gray-500"

  defp truncate(text, max_length) when is_binary(text) do
    if String.length(text) > max_length do
      String.slice(text, 0, max_length) <> "..."
    else
      text
    end
  end

  defp truncate(nil, _), do: ""

  defp page_range(current_page, total_pages) do
    max_visible = 5
    half = div(max_visible, 2)

    cond do
      total_pages <= max_visible ->
        1..total_pages

      current_page <= half + 1 ->
        1..max_visible

      current_page >= total_pages - half ->
        (total_pages - max_visible + 1)..total_pages

      true ->
        (current_page - half)..(current_page + half)
    end
  end

  defp connector_icon_path(nil), do: "/images/webhook.svg"
  defp connector_icon_path("slack"), do: "/images/slack.svg"
  defp connector_icon_path("feishu"), do: "/images/feishu.svg"
  defp connector_icon_path("discord"), do: "/images/discord.svg"
  defp connector_icon_path("email"), do: "/images/email.svg"
  defp connector_icon_path("push"), do: "/images/push.svg"
  defp connector_icon_path("webhook"), do: "/images/webhook.svg"
  defp connector_icon_path("teams"), do: "/images/teams.svg"
  defp connector_icon_path("telegram"), do: "/images/telegram.svg"
  defp connector_icon_path(_), do: "/images/webhook.svg"

  # Extract and normalize actions from routing decision for display
  defp extract_actions(event) do
    with %{"matched_rules" => rules} when is_list(rules) <- event.routing_decision || %{} do
      rules
      |> Enum.flat_map(fn rule ->
        case rule do
          %{"actions" => actions} when is_list(actions) ->
            Enum.filter(actions, &is_map/1)

          _ ->
            []
        end
      end)
      |> Enum.map(&normalize_action/1)
      |> Enum.reject(&is_nil/1)
    else
      _ -> []
    end
  end

  defp normalize_action(%{"type" => "route", "connectors" => connectors})
       when is_list(connectors) do
    normalized_connectors =
      connectors
      |> Enum.filter(&is_map/1)
      |> Enum.map(fn connector ->
        # Support both new format (connector_kind) and legacy format (kind)
        kind = connector["connector_kind"] || connector["kind"]

        %{
          kind: kind,
          name: connector["connector_name"] || "Unknown",
          icon_path: connector_icon_path(kind)
        }
      end)

    %{type: :route, connectors: normalized_connectors}
  end

  defp normalize_action(%{"type" => "escalate", "after_seconds" => seconds}) do
    %{type: :escalate, after_seconds: seconds}
  end

  defp normalize_action(%{"type" => "transform"}) do
    %{type: :transform}
  end

  defp normalize_action(%{"type" => "throttle", "burst" => burst, "window_seconds" => window}) do
    %{type: :throttle, burst: burst, window_seconds: window}
  end

  defp normalize_action(%{"type" => "mute", "reason" => reason}) do
    %{type: :mute, reason: reason || ""}
  end

  defp normalize_action(%{"type" => "mute"}) do
    %{type: :mute, reason: ""}
  end

  defp normalize_action(_), do: nil
end
