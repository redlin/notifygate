defmodule NotifyGateWeb.ActivityLogsLive.Index do
  use NotifyGateWeb, :live_view

  alias NotifyGate.Activity.ActivityLog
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
     |> assign(:page_title, "Activity Logs")
     |> assign(:active_path, "/dashboard/activity-logs")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:filter_actor_type, "all")
     |> assign(:filter_status, "all")
     |> assign(:filter_action, "")
     |> assign(:page, 1)
     |> assign(:per_page, 20)
     |> assign(:total_count, 0)
     |> assign(:activity_logs, [])
     |> assign(:selected_log, nil)
     |> load_activity_logs()}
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
      if Map.has_key?(params, "actor_type") do
        assign(socket, :filter_actor_type, params["actor_type"])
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
      if Map.has_key?(params, "action") do
        assign(socket, :filter_action, params["action"])
      else
        socket
      end

    {:noreply, load_activity_logs(socket)}
  end

  def handle_event("goto_page", %{"page" => page}, socket) do
    page_num = String.to_integer(page)

    {:noreply,
     socket
     |> assign(:page, page_num)
     |> load_activity_logs()}
  end

  def handle_event("show_log_details", %{"id" => log_id}, socket) do
    log =
      ActivityLog
      |> Ash.Query.filter(id == ^log_id)
      |> Ash.read_one!(authorize?: false)

    {:noreply, assign(socket, :selected_log, log)}
  end

  def handle_event("close_log_details", _params, socket) do
    {:noreply, assign(socket, :selected_log, nil)}
  end

  def handle_event("stop_propagation", _params, socket) do
    {:noreply, socket}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/activity-logs?ws=#{workspace_id}")}
  end

  defp load_activity_logs(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    if workspace_id do
      query = ActivityLog

      # Filter by workspace_id only (system-level logs with nil workspace_id are admin-only)
      query = Ash.Query.filter(query, workspace_id == ^workspace_id)

      query =
        if socket.assigns.filter_actor_type != "all" do
          actor_type = String.to_atom(socket.assigns.filter_actor_type)
          Ash.Query.filter(query, actor_type == ^actor_type)
        else
          query
        end

      query =
        if socket.assigns.filter_status != "all" do
          status = String.to_atom(socket.assigns.filter_status)
          Ash.Query.filter(query, status == ^status)
        else
          query
        end

      query =
        if socket.assigns.filter_action != "" do
          search_term = "%#{socket.assigns.filter_action}%"
          Ash.Query.filter(query, ilike(action, ^search_term))
        else
          query
        end

      # Get total count
      total_count =
        query
        |> Ash.Query.select([])
        |> Ash.read!(authorize?: false)
        |> length()

      # Calculate offset
      page = socket.assigns.page
      per_page = socket.assigns.per_page
      offset = (page - 1) * per_page

      # Get paginated activity logs
      activity_logs =
        query
        |> Ash.Query.sort(occurred_at: :desc)
        |> Ash.Query.offset(offset)
        |> Ash.Query.limit(per_page)
        |> Ash.read!(authorize?: false)

      socket
      |> assign(:activity_logs, activity_logs)
      |> assign(:total_count, total_count)
    else
      socket
      |> assign(:activity_logs, [])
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

  defp actor_type_badge_style(:system),
    do: "background-color: rgba(147, 51, 234, 0.2); color: #a855f7"

  defp actor_type_badge_style(:worker),
    do: "background-color: rgba(59, 130, 246, 0.2); color: #3b82f6"

  defp actor_type_badge_style(:user),
    do: "background-color: rgba(34, 197, 94, 0.2); color: #22c55e"

  defp actor_type_badge_style(:api),
    do: "background-color: rgba(249, 115, 22, 0.2); color: #f97316"

  defp actor_type_badge_style(:webhook),
    do: "background-color: rgba(236, 72, 153, 0.2); color: #ec4899"

  defp actor_type_badge_style(_),
    do: "background-color: rgba(107, 114, 128, 0.2); color: #6b7280"

  defp actor_type_icon(:system), do: "hero-cog-6-tooth"
  defp actor_type_icon(:worker), do: "hero-arrow-path"
  defp actor_type_icon(:user), do: "hero-user"
  defp actor_type_icon(:api), do: "hero-plug"
  defp actor_type_icon(:webhook), do: "hero-bolt"
  defp actor_type_icon(_), do: "hero-document-text"

  defp status_badge_style(:success),
    do: "background-color: rgba(34, 197, 94, 0.2); color: #22c55e"

  defp status_badge_style(:failed),
    do: "background-color: rgba(239, 68, 68, 0.2); color: #ef4444"

  defp status_badge_style(:partial),
    do: "background-color: rgba(234, 179, 8, 0.2); color: #eab308"

  defp status_badge_style(_),
    do: "background-color: rgba(107, 114, 128, 0.2); color: #6b7280"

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
