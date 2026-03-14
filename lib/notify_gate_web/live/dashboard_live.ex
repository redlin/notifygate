defmodule NotifyGateWeb.DashboardLive do
  use NotifyGateWeb, :live_view

  alias NotifyGate.Events
  require Ash.Query

  @impl true
  def mount(_params, _session, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    current_user = socket.assigns.current_user

    # Load user's workspaces
    workspaces = list_user_workspaces(current_user)

    # Get workspace name
    workspace_name =
      Enum.find(workspaces, fn w -> w.id == workspace_id end)
      |> case do
        nil -> "Unknown"
        ws -> ws.name
      end

    # Get user initials
    initials = get_user_initials(current_user.email)

    {:ok,
     socket
     |> assign(:page_title, "Dashboard")
     |> assign(:active_path, "/dashboard")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:user_timezone, "UTC")
     |> assign(:filters, %{
       time_range: "24h",
       level: nil,
       tags: [],
       project: nil,
       module: nil
     })
     |> assign(:selected_event, nil)
     |> load_events()}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("filter_time_range", %{"range" => range}, socket) do
    filters = Map.put(socket.assigns.filters, :time_range, range)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> load_events()}
  end

  def handle_event("filter_level", %{"level" => level}, socket) do
    level_atom = if level == "", do: nil, else: String.to_existing_atom(level)
    filters = Map.put(socket.assigns.filters, :level, level_atom)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> load_events()}
  end

  def handle_event("select_event", %{"id" => event_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    event =
      Events.Event
      |> Ash.Query.filter(id == ^event_id)
      |> Ash.read_one!(tenant: workspace_id)

    {:noreply, assign(socket, :selected_event, event)}
  end

  def handle_event("close_event_detail", _params, socket) do
    {:noreply, assign(socket, :selected_event, nil)}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard?ws=#{workspace_id}")}
  end

  def handle_event("set_timezone", %{"timezone" => timezone}, socket) do
    {:noreply,
     socket
     |> assign(:user_timezone, timezone)
     |> load_events()}
  end

  defp load_events(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    if workspace_id do
      filters = socket.assigns.filters

      query =
        Events.Event
        |> Ash.Query.sort(received_at: :desc)

      # Apply time range filter
      query =
        case filters.time_range do
          "1h" ->
            time = DateTime.add(DateTime.utc_now(), -1, :hour)
            Ash.Query.filter(query, received_at >= ^time)

          "24h" ->
            time = DateTime.add(DateTime.utc_now(), -24, :hour)
            Ash.Query.filter(query, received_at >= ^time)

          "7d" ->
            time = DateTime.add(DateTime.utc_now(), -7, :day)
            Ash.Query.filter(query, received_at >= ^time)

          "30d" ->
            time = DateTime.add(DateTime.utc_now(), -30, :day)
            Ash.Query.filter(query, received_at >= ^time)

          "all" ->
            query

          _ ->
            query
        end

      # Apply level filter
      query =
        if filters.level do
          Ash.Query.filter(query, level == ^filters.level)
        else
          query
        end

      events = Ash.read!(query, tenant: workspace_id, authorize?: false)

      # Aggregate chart data with user timezone
      user_timezone = socket.assigns[:user_timezone] || "UTC"
      chart_data = aggregate_chart_data(events, user_timezone)

      socket
      |> assign(:events, events)
      |> assign(:chart_data, chart_data)
    else
      socket
      |> assign(:events, [])
      |> assign(:chart_data, %{
        level_counts: %{},
        status_counts: %{},
        timeline: %{}
      })
    end
  end

  defp aggregate_chart_data(events, timezone) do
    # Count by level
    level_counts =
      events
      |> Enum.group_by(& &1.level)
      |> Enum.map(fn {level, events} -> {level, length(events)} end)
      |> Enum.into(%{})

    # Count by status
    status_counts =
      events
      |> Enum.group_by(& &1.status)
      |> Enum.map(fn {status, events} -> {status, length(events)} end)
      |> Enum.into(%{})

    # Timeline data (events per hour/day depending on range)
    timeline_data = aggregate_timeline(events, timezone)

    %{
      level_counts: level_counts,
      status_counts: status_counts,
      timeline: timeline_data
    }
  end

  defp aggregate_timeline(events, timezone) do
    if Enum.empty?(events) do
      %{}
    else
      # Determine if we should group by hour or day
      time_span_hours = calculate_time_span_hours(events)

      # Use hourly grouping if events span less than 48 hours
      use_hourly = time_span_hours < 48

      events
      |> Enum.group_by(fn event ->
        # Convert UTC timestamp to user's timezone
        shifted_dt =
          case DateTime.shift_zone(event.received_at, timezone) do
            {:ok, dt} -> dt
            {:error, _} -> event.received_at
          end

        if use_hourly do
          # Group by hour
          "#{Date.to_string(DateTime.to_date(shifted_dt))} #{String.pad_leading(to_string(shifted_dt.hour), 2, "0")}:00"
        else
          # Group by day
          Date.to_string(DateTime.to_date(shifted_dt))
        end
      end)
      |> Enum.map(fn {time_str, events} -> {time_str, length(events)} end)
      |> Enum.sort_by(fn {time_str, _count} -> time_str end)
      |> Enum.into(%{})
    end
  end

  defp calculate_time_span_hours(events) do
    timestamps = Enum.map(events, & &1.received_at)
    earliest = Enum.min(timestamps, DateTime)
    latest = Enum.max(timestamps, DateTime)

    DateTime.diff(latest, earliest, :hour)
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
end
