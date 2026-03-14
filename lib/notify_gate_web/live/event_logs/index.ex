defmodule NotifyGateWeb.EventLogsLive.Index do
  use NotifyGateWeb, :live_view

  alias NotifyGate.Events.EventLog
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
     |> assign(:page_title, "Logs")
     |> assign(:active_path, "/dashboard/event-logs")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:filter_level, "all")
     |> assign(:filter_status, "all")
     |> assign(:filter_search, "")
     |> assign(:page, 1)
     |> assign(:per_page, 20)
     |> assign(:total_count, 0)
     |> assign(:event_logs, [])
     |> assign(:selected_log, nil)
     |> load_event_logs()}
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
      if Map.has_key?(params, "search") do
        assign(socket, :filter_search, params["search"])
      else
        socket
      end

    {:noreply, load_event_logs(socket)}
  end

  def handle_event("goto_page", %{"page" => page}, socket) do
    page_num = String.to_integer(page)

    {:noreply,
     socket
     |> assign(:page, page_num)
     |> load_event_logs()}
  end

  def handle_event("show_log_details", %{"id" => log_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    log =
      EventLog
      |> Ash.Query.filter(id == ^log_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    {:noreply, assign(socket, :selected_log, log)}
  end

  def handle_event("close_log_details", _params, socket) do
    {:noreply, assign(socket, :selected_log, nil)}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/event-logs?ws=#{workspace_id}")}
  end

  defp load_event_logs(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    if workspace_id do
      query = EventLog

      query =
        if socket.assigns.filter_level != "all" do
          level = socket.assigns.filter_level
          Ash.Query.filter(query, level == ^level)
        else
          query
        end

      query =
        if socket.assigns.filter_status != "all" do
          status = socket.assigns.filter_status
          Ash.Query.filter(query, status == ^status)
        else
          query
        end

      query =
        if socket.assigns.filter_search != "" do
          search_term = "%#{socket.assigns.filter_search}%"

          Ash.Query.filter(
            query,
            ilike(title, ^search_term) or
              ilike(alert_content, ^search_term) or
              ilike(error_code, ^search_term) or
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

      # Get paginated event logs
      event_logs =
        query
        |> Ash.Query.sort(occurred_at: :desc)
        |> Ash.Query.offset(offset)
        |> Ash.Query.limit(per_page)
        |> Ash.read!(tenant: workspace_id, authorize?: false)

      socket
      |> assign(:event_logs, event_logs)
      |> assign(:total_count, total_count)
    else
      socket
      |> assign(:event_logs, [])
      |> assign(:total_count, 0)
    end
  end

  defp list_user_workspaces(user) do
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

  defp level_badge_color("error"), do: "bg-red-600"
  defp level_badge_color("warn"), do: "bg-yellow-500"
  defp level_badge_color("info"), do: "bg-blue-500"
  defp level_badge_color(_), do: "bg-gray-500"

  defp status_badge_color("failed"), do: "bg-red-600"
  defp status_badge_color("enqueued"), do: "bg-blue-500"
  defp status_badge_color("processing"), do: "bg-yellow-500"
  defp status_badge_color("completed"), do: "bg-green-500"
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
end
