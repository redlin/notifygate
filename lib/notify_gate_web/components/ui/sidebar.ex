defmodule NotifyGateWeb.Components.UI.Sidebar do
  use NotifyGateWeb, :live_component

  @impl true
  def mount(socket) do
    {:ok, assign(socket, :collapsed, false)}
  end

  @impl true
  def handle_event("toggle_collapse", _params, socket) do
    {:noreply, assign(socket, :collapsed, !socket.assigns.collapsed)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="drawer-side z-40">
      <label for="sidebar-drawer" class="drawer-overlay"></label>
      <aside
        class={[
          "h-screen flex flex-col transition-all duration-300",
          @collapsed && "w-16",
          !@collapsed && "w-64"
        ]}
        style="background-color: var(--secondary); border-right: 1px solid var(--border-color)"
      >
        <%!-- Logo/Brand (Fixed Header) --%>
        <div
          class="flex-shrink-0 px-4 py-4 flex items-center justify-between"
          style="border-bottom: 1px solid var(--border-color)"
        >
          <.link
            navigate={~p"/dashboard"}
            class={["flex items-center gap-3 group", @collapsed && "justify-center w-full"]}
          >
            <Layouts.logo_icon size="sm" class="flex-shrink-0" />
            <span
              :if={!@collapsed}
              class="font-bold text-lg tracking-tight"
              style="color: var(--text-primary)"
            >
              NotifyGate
            </span>
          </.link>
          <button
            :if={!@collapsed}
            phx-click="toggle_collapse"
            phx-target={@myself}
            class="p-1.5 rounded-lg hover:bg-opacity-50 transition-colors"
            style="background-color: var(--card-overlay); color: var(--text-secondary)"
            title="Collapse sidebar"
          >
            <svg
              xmlns="http://www.w3.org/2000/svg"
              fill="none"
              viewBox="0 0 24 24"
              stroke-width="2"
              stroke="currentColor"
              class="w-4 h-4"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                d="M18.75 19.5l-7.5-7.5 7.5-7.5m-6 15L5.25 12l7.5-7.5"
              />
            </svg>
          </button>
        </div>

        <%!-- Expand button (when collapsed) --%>
        <div
          :if={@collapsed}
          class="flex-shrink-0 px-3 py-3"
          style="border-bottom: 1px solid var(--border-color)"
        >
          <button
            phx-click="toggle_collapse"
            phx-target={@myself}
            class="w-full p-2 rounded-lg hover:bg-opacity-50 transition-colors flex items-center justify-center"
            style="background-color: var(--card-overlay); color: var(--text-secondary)"
            title="Expand sidebar"
          >
            <svg
              xmlns="http://www.w3.org/2000/svg"
              fill="none"
              viewBox="0 0 24 24"
              stroke-width="2"
              stroke="currentColor"
              class="w-4 h-4"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                d="M3.75 6.75h16.5M3.75 12h16.5m-16.5 5.25h16.5"
              />
            </svg>
          </button>
        </div>

        <%!-- Workspace Switcher (Fixed Header) --%>
        <div
          :if={!@collapsed}
          class="flex-shrink-0 px-3 py-3"
          style="border-bottom: 1px solid var(--border-color)"
        >
          <div class="dropdown dropdown-bottom w-full">
            <div
              tabindex="0"
              role="button"
              class="flex items-center justify-between w-full px-3 py-2 rounded-lg text-sm transition-colors hover:bg-opacity-50"
              style="background-color: var(--card-overlay); color: var(--text-primary)"
            >
              <div class="flex items-center gap-2 min-w-0">
                <svg
                  xmlns="http://www.w3.org/2000/svg"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke-width="1.6"
                  stroke="currentColor"
                  class="w-4 h-4 flex-shrink-0"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    d="M3.75 21h16.5M4.5 3h15M5.25 3v18m13.5-18v18M9 6.75h1.5m-1.5 3h1.5m-1.5 3h1.5m3-6H15m-1.5 3H15m-1.5 3H15M9 21v-3.375c0-.621.504-1.125 1.125-1.125h3.75c.621 0 1.125.504 1.125 1.125V21"
                  />
                </svg>
                <span class="font-medium truncate">{@workspace_name}</span>
              </div>
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="2"
                stroke="currentColor"
                class="w-4 h-4 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M8.25 15L12 18.75 15.75 15m-7.5-6L12 5.25 15.75 9"
                />
              </svg>
            </div>
            <ul
              tabindex="0"
              class="dropdown-content z-[1] menu p-2 shadow-lg rounded-lg w-full mt-1"
              style="background-color: var(--secondary); border: 1px solid var(--border-color)"
            >
              <li class="menu-title px-3 py-2">
                <span class="text-xs font-semibold" style="color: var(--text-secondary)">
                  WORKSPACES
                </span>
              </li>
              <li :for={workspace <- @workspaces}>
                <.link
                  phx-click="switch_workspace"
                  phx-value-workspace-id={workspace.id}
                  class={[
                    "flex items-center justify-between px-3 py-2 rounded text-sm",
                    workspace.id == @current_workspace_id && "font-semibold"
                  ]}
                  style={
                    if workspace.id == @current_workspace_id,
                      do: "color: var(--accent)",
                      else: ""
                  }
                >
                  <span class="truncate">{workspace.name}</span>
                  <%= if workspace.id == @current_workspace_id do %>
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      viewBox="0 0 20 20"
                      fill="currentColor"
                      class="w-4 h-4"
                    >
                      <path
                        fill-rule="evenodd"
                        d="M16.704 4.153a.75.75 0 01.143 1.052l-8 10.5a.75.75 0 01-1.127.075l-4.5-4.5a.75.75 0 011.06-1.06l3.894 3.893 7.48-9.817a.75.75 0 011.05-.143z"
                        clip-rule="evenodd"
                      />
                    </svg>
                  <% end %>
                </.link>
              </li>
              <div class="my-1" style="border-top: 1px solid var(--border-color)"></div>
              <%!--
              <li>
                <.link
                  navigate={~p"/dashboard/workspaces/new"}
                  class="px-3 py-2 text-sm flex items-center gap-2"
                >
                  <svg
                    xmlns="http://www.w3.org/2000/svg"
                    fill="none"
                    viewBox="0 0 24 24"
                    stroke-width="1.6"
                    stroke="currentColor"
                    class="w-4 h-4"
                  >
                    <path stroke-linecap="round" stroke-linejoin="round" d="M12 4.5v15m7.5-7.5h-15" />
                  </svg>
                  Create Workspace
                </.link>
              </li>
              --%>
            </ul>
          </div>
        </div>

        <%!-- Navigation (Scrollable) --%>
        <nav class="flex-1 overflow-y-auto min-h-0 px-3 py-4">
          <div class="space-y-1">
            <%!-- Overview Section --%>
            <div :if={!@collapsed} class="px-3 py-2">
              <div
                class="text-xs font-semibold uppercase tracking-wider"
                style="color: var(--text-secondary)"
              >
                Overview
              </div>
            </div>
            <.link
              navigate={~p"/dashboard"}
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                @active_path == "/dashboard" && "sidebar-link-active",
                @active_path != "/dashboard" && "sidebar-link-inactive"
              ]}
              title={@collapsed && "Dashboard"}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M3.75 3v11.25A2.25 2.25 0 006 16.5h2.25M3.75 3h-1.5m1.5 0h16.5m0 0h1.5m-1.5 0v11.25A2.25 2.25 0 0118 16.5h-2.25m-7.5 0h7.5m-7.5 0l-1 3m8.5-3l1 3m0 0l.5 1.5m-.5-1.5h-9.5m0 0l-.5 1.5M9 11.25v1.5M12 9v3.75m3-6v6"
                />
              </svg>
              <span :if={!@collapsed}>Dashboard</span>
            </.link>

            <.link
              navigate={~p"/dashboard/setup?force=true"}
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                @active_path == "/dashboard/setup" && "sidebar-link-active",
                @active_path != "/dashboard/setup" && "sidebar-link-inactive"
              ]}
              title={@collapsed && "Quick Start"}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M15.59 14.37a6 6 0 01-5.84 7.38v-4.8m5.84-2.58a14.98 14.98 0 006.16-12.12A14.98 14.98 0 009.631 8.41m5.96 5.96a14.926 14.926 0 01-5.841 2.58m-.119-8.54a6 6 0 00-7.381 5.84h4.8m2.581-5.84a14.927 14.927 0 00-2.58 5.84m2.699 2.7c-.103.021-.207.041-.311.06a15.09 15.09 0 01-2.448-2.448 14.9 14.9 0 01.06-.312m-2.24 2.39a4.493 4.493 0 00-1.757 4.306 4.493 4.493 0 004.306-1.758M16.5 9a1.5 1.5 0 11-3 0 1.5 1.5 0 013 0z"
                />
              </svg>
              <span :if={!@collapsed}>Quick Start</span>
            </.link>

            <%!-- Events Section --%>
            <div :if={!@collapsed} class="px-3 py-2 mt-6">
              <div
                class="text-xs font-semibold uppercase tracking-wider"
                style="color: var(--text-secondary)"
              >
                Events
              </div>
            </div>
            <div :if={@collapsed} class="my-6 border-t" style="border-color: var(--border-color)">
            </div>
            <.link
              navigate={~p"/dashboard/events"}
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                String.starts_with?(@active_path, "/dashboard/events") &&
                  !String.starts_with?(@active_path, "/dashboard/event-logs") &&
                  "sidebar-link-active",
                (!String.starts_with?(@active_path, "/dashboard/events") ||
                   String.starts_with?(@active_path, "/dashboard/event-logs")) &&
                  "sidebar-link-inactive"
              ]}
              title={@collapsed && "All Events"}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M9 12h3.75M9 15h3.75M9 18h3.75m3 .75H18a2.25 2.25 0 002.25-2.25V6.108c0-1.135-.845-2.098-1.976-2.192a48.424 48.424 0 00-1.123-.08m-5.801 0c-.065.21-.1.433-.1.664 0 .414.336.75.75.75h4.5a.75.75 0 00.75-.75 2.25 2.25 0 00-.1-.664m-5.8 0A2.251 2.251 0 0113.5 2.25H15c1.012 0 1.867.668 2.15 1.586m-5.8 0c-.376.023-.75.05-1.124.08C9.095 4.01 8.25 4.973 8.25 6.108V8.25m0 0H4.875c-.621 0-1.125.504-1.125 1.125v11.25c0 .621.504 1.125 1.125 1.125h9.75c.621 0 1.125-.504 1.125-1.125V9.375c0-.621-.504-1.125-1.125-1.125H8.25zM6.75 12h.008v.008H6.75V12zm0 3h.008v.008H6.75V15zm0 3h.008v.008H6.75V18z"
                />
              </svg>
              <span :if={!@collapsed}>All Events</span>
            </.link>

            <.link
              navigate={~p"/dashboard/event-logs"}
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                String.starts_with?(@active_path, "/dashboard/event-logs") &&
                  !String.starts_with?(@active_path, "/dashboard/activity-logs") &&
                  "sidebar-link-active",
                (!String.starts_with?(@active_path, "/dashboard/event-logs") ||
                   String.starts_with?(@active_path, "/dashboard/activity-logs")) &&
                  "sidebar-link-inactive"
              ]}
              title={@collapsed && "Event Logs"}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M12 9v3.75m-9.303 3.376c-.866 1.5.217 3.374 1.948 3.374h14.71c1.73 0 2.813-1.874 1.948-3.374L13.949 3.378c-.866-1.5-3.032-1.5-3.898 0L2.697 16.126zM12 15.75h.007v.008H12v-.008z"
                />
              </svg>
              <span :if={!@collapsed}>Event Logs</span>
            </.link>

            <.link
              navigate={~p"/dashboard/activity-logs"}
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                String.starts_with?(@active_path, "/dashboard/activity-logs") &&
                  "sidebar-link-active",
                !String.starts_with?(@active_path, "/dashboard/activity-logs") &&
                  "sidebar-link-inactive"
              ]}
              title={@collapsed && "Activity Logs"}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M3.75 12h16.5m-16.5 3.75h16.5M3.75 19.5h16.5M5.625 4.5h12.75a1.875 1.875 0 010 3.75H5.625a1.875 1.875 0 010-3.75z"
                />
              </svg>
              <span :if={!@collapsed}>Activity Logs</span>
            </.link>

            <%!-- Configuration Section --%>
            <div :if={!@collapsed} class="px-3 py-2 mt-6">
              <div
                class="text-xs font-semibold uppercase tracking-wider"
                style="color: var(--text-secondary)"
              >
                Configuration
              </div>
            </div>
            <div
              :if={@collapsed}
              class="px-3 py-2 mt-6"
              style="border-top: 1px solid var(--border-color)"
            >
            </div>
            <.link
              navigate={~p"/dashboard/rules"}
              title="Rules"
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                String.starts_with?(@active_path, "/dashboard/rules") && "sidebar-link-active",
                !String.starts_with?(@active_path, "/dashboard/rules") && "sidebar-link-inactive"
              ]}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M9.594 3.94c.09-.542.56-.94 1.11-.94h2.593c.55 0 1.02.398 1.11.94l.213 1.281c.063.374.313.686.645.87.074.04.147.083.22.127.324.196.72.257 1.075.124l1.217-.456a1.125 1.125 0 011.37.49l1.296 2.247a1.125 1.125 0 01-.26 1.431l-1.003.827c-.293.24-.438.613-.431.992a6.759 6.759 0 010 .255c-.007.378.138.75.43.99l1.005.828c.424.35.534.954.26 1.43l-1.298 2.247a1.125 1.125 0 01-1.369.491l-1.217-.456c-.355-.133-.75-.072-1.076.124a6.57 6.57 0 01-.22.128c-.331.183-.581.495-.644.869l-.213 1.28c-.09.543-.56.941-1.11.941h-2.594c-.55 0-1.02-.398-1.11-.94l-.213-1.281c-.062-.374-.312-.686-.644-.87a6.52 6.52 0 01-.22-.127c-.325-.196-.72-.257-1.076-.124l-1.217.456a1.125 1.125 0 01-1.369-.49l-1.297-2.247a1.125 1.125 0 01.26-1.431l1.004-.827c.292-.24.437-.613.43-.992a6.932 6.932 0 010-.255c.007-.378-.138-.75-.43-.99l-1.004-.828a1.125 1.125 0 01-.26-1.43l1.297-2.247a1.125 1.125 0 011.37-.491l1.216.456c.356.133.751.072 1.076-.124.072-.044.146-.087.22-.128.332-.183.582-.495.644-.869l.214-1.281z"
                />
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
                />
              </svg>
              <span :if={!@collapsed}>Rules</span>
            </.link>
            <.link
              navigate={~p"/dashboard/connectors"}
              title="Connectors"
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                String.starts_with?(@active_path, "/dashboard/connectors") && "sidebar-link-active",
                !String.starts_with?(@active_path, "/dashboard/connectors") && "sidebar-link-inactive"
              ]}
            >
              <svg
                viewBox="0 0 1024 1024"
                fill="currentColor"
                class="w-5 h-5 flex-shrink-0"
                xmlns="http://www.w3.org/2000/svg"
              >
                <path d="M598.624 553.376a32 32 0 0 0-45.28 0L480 626.72 397.248 544l73.376-73.376a32 32 0 1 0-45.28-45.28L352 498.784l-73.376-73.376a32 32 0 0 0-45.28 45.28l25.408 25.344-93.28 93.248a128 128 0 0 0 0 181.024l21.536 21.472-113.664 113.6a32 32 0 1 0 45.28 45.28l113.6-113.6 21.504 21.504a128 128 0 0 0 181.024 0l93.248-93.28 25.344 25.376a32.096 32.096 0 0 0 45.28 0 31.936 31.936 0 0 0 0-45.28L525.248 672l73.376-73.376a32 32 0 0 0 0-45.28z m-209.152 260a64 64 0 0 1-90.464 0l-88.256-88.384a64 64 0 0 1 0-90.464L304 541.248l178.752 178.752-93.28 93.376zM950.624 73.376a31.968 31.968 0 0 0-45.28 0l-113.6 113.6-21.44-21.504a128.192 128.192 0 0 0-181.056 0L496 258.752l-25.376-25.376a32 32 0 1 0-45.28 45.248l320 320a32.064 32.064 0 0 0 52.224-10.368 32 32 0 0 0-6.944-34.88l-25.376-25.376 93.28-93.248a128.032 128.032 0 0 0 0-181.024l-21.536-21.472 113.632-113.6a32 32 0 0 0 0-45.312z m-137.376 316L720 482.72 541.248 304l93.28-93.248a64 64 0 0 1 90.464 0l88.256 88a63.968 63.968 0 0 1 0 90.72v-0.096z" />
              </svg>
              <span :if={!@collapsed}>Connectors</span>
            </.link>
            <.link
              navigate={~p"/dashboard/templates"}
              title="Templates"
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                String.starts_with?(@active_path, "/dashboard/templates") && "sidebar-link-active",
                !String.starts_with?(@active_path, "/dashboard/templates") && "sidebar-link-inactive"
              ]}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M19.5 14.25v-2.625a3.375 3.375 0 00-3.375-3.375h-1.5A1.125 1.125 0 0113.5 7.125v-1.5a3.375 3.375 0 00-3.375-3.375H8.25m0 12.75h7.5m-7.5 3H12M10.5 2.25H5.625c-.621 0-1.125.504-1.125 1.125v17.25c0 .621.504 1.125 1.125 1.125h12.75c.621 0 1.125-.504 1.125-1.125V11.25a9 9 0 00-9-9z"
                />
              </svg>
              <span :if={!@collapsed}>Templates</span>
            </.link>

            <%!-- Access Section --%>
            <div :if={!@collapsed} class="px-3 py-2 mt-6">
              <div
                class="text-xs font-semibold uppercase tracking-wider"
                style="color: var(--text-secondary)"
              >
                Access
              </div>
            </div>
            <div
              :if={@collapsed}
              class="px-3 py-2 mt-6"
              style="border-top: 1px solid var(--border-color)"
            >
            </div>
            <.link
              navigate={~p"/dashboard/api-keys"}
              title="API Keys"
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                String.starts_with?(@active_path, "/dashboard/api-keys") && "sidebar-link-active",
                !String.starts_with?(@active_path, "/dashboard/api-keys") && "sidebar-link-inactive"
              ]}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M15.75 5.25a3 3 0 013 3m3 0a6 6 0 01-7.029 5.912c-.563-.097-1.159.026-1.563.43L10.5 17.25H8.25v2.25H6v2.25H2.25v-2.818c0-.597.237-1.17.659-1.591l6.499-6.499c.404-.404.527-1 .43-1.563A6 6 0 1121.75 8.25z"
                />
              </svg>
              <span :if={!@collapsed}>API Keys</span>
            </.link>
            <.link
              navigate={~p"/dashboard/webhooks"}
              title="Webhooks"
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                String.starts_with?(@active_path, "/dashboard/webhooks") && "sidebar-link-active",
                !String.starts_with?(@active_path, "/dashboard/webhooks") && "sidebar-link-inactive"
              ]}
            >
              <svg
                viewBox="0 0 1024 1024"
                fill="currentColor"
                class="w-5 h-5 flex-shrink-0"
                xmlns="http://www.w3.org/2000/svg"
              >
                <path d="M446.293333 810.666667C384 898.986667 262.4 921.173333 174.506667 859.733333c-87.466667-61.44-107.946667-183.893333-46.506667-273.066666a195.626667 195.626667 0 0 1 152.746667-84.48l2.133333 61.013333c-38.826667 2.986667-76.373333 23.04-100.693333 58.026667-42.666667 61.44-29.44 144.213333 29.013333 185.6 58.88 40.96 141.226667 25.173333 183.893333-35.84 13.226667-19.2 20.906667-40.106667 23.893334-61.44v-43.093334l238.08-1.706666 2.986666-4.693334c22.613333-39.253333 71.68-52.906667 110.08-30.72a81.066667 81.066667 0 0 1 29.013334 110.933334c-22.613333 38.826667-72.106667 52.48-110.506667 30.293333-17.493333-9.813333-29.866667-25.6-35.413333-43.52l-173.653334 0.853333a211.626667 211.626667 0 0 1-33.28 82.773334m310.613334-304.64c107.946667 13.226667 184.746667 110.08 171.52 216.32-13.226667 106.666667-111.36 182.186667-219.306667 168.96a197.504 197.504 0 0 1-146.346667-94.293334l52.906667-30.72a137.386667 137.386667 0 0 0 98.986667 61.866667c74.666667 8.96 140.8-41.813333 149.76-113.066667 8.96-71.253333-43.946667-136.533333-117.76-145.493333-23.04-2.56-45.226667 0.426667-65.28 7.68l-36.266667 18.773333-110.08-203.52h-9.386667a81.322667 81.322667 0 0 1-78.933333-83.2c1.28-44.373333 39.68-78.933333 84.48-77.226666 44.8 2.56 80.213333 38.826667 78.933333 83.2-0.853333 18.773333-8.106667 35.84-19.626666 49.066666l81.066666 149.76c26.453333-8.533333 55.466667-11.52 85.333334-8.106666M352 389.973333c-42.666667-100.266667 2.56-215.04 101.12-256.853333 98.986667-41.813333 213.333333 5.546667 256 105.813333 25.173333 58.453333 20.053333 122.453333-8.533333 173.653334l-52.906667-30.72c17.92-34.56 20.906667-76.8 3.84-116.48-29.013333-68.266667-106.24-101.12-172.373333-73.386667-66.56 28.16-96.426667 106.666667-67.413334 174.933333 11.946667 28.16 32 49.92 56.32 64.426667l16.64 8.96-130.986666 212.906667c1.28 2.133333 2.986667 4.693333 4.266666 8.106666 20.906667 38.826667 6.4 87.893333-32.853333 108.8-38.826667 20.906667-87.893333 5.546667-109.226667-34.56-20.906667-39.68-6.4-88.746667 32.853334-109.653333 16.64-8.96 34.986667-11.093333 52.48-7.253333l98.56-160.853334c-20.053333-18.346667-37.12-41.386667-47.786667-67.84z" />
              </svg>
              <span :if={!@collapsed}>Webhooks</span>
            </.link>
            <.link
              navigate={~p"/dashboard/api-console"}
              title="API Console"
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                String.starts_with?(@active_path, "/dashboard/api-console") && "sidebar-link-active",
                !String.starts_with?(@active_path, "/dashboard/api-console") &&
                  "sidebar-link-inactive"
              ]}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M6.75 7.5l3 2.25-3 2.25m4.5 0h3m-9 8.25h13.5A2.25 2.25 0 0021 18V6a2.25 2.25 0 00-2.25-2.25H5.25A2.25 2.25 0 003 6v12a2.25 2.25 0 002.25 2.25z"
                />
              </svg>
              <span :if={!@collapsed}>API Console</span>
            </.link>

            <%!-- Settings Section --%>
            <div :if={!@collapsed} class="px-3 py-2 mt-6">
              <div
                class="text-xs font-semibold uppercase tracking-wider"
                style="color: var(--text-secondary)"
              >
                Settings
              </div>
            </div>
            <div
              :if={@collapsed}
              class="px-3 py-2 mt-6"
              style="border-top: 1px solid var(--border-color)"
            >
            </div>
            <%!-- Workspace Settings --%>
            <.link
              navigate={~p"/dashboard/settings/workspace"}
              title="Workspace Settings"
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                @active_path == "/dashboard/settings/workspace" && "sidebar-link-active",
                @active_path != "/dashboard/settings/workspace" && "sidebar-link-inactive"
              ]}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M3.75 21h16.5M4.5 3h15M5.25 3v18m13.5-18v18M9 6.75h1.5m-1.5 3h1.5m-1.5 3h1.5m3-6H15m-1.5 3H15m-1.5 3H15M9 21v-3.375c0-.621.504-1.125 1.125-1.125h3.75c.621 0 1.125.504 1.125 1.125V21"
                />
              </svg>
              <span :if={!@collapsed}>Workspace</span>
            </.link>

            <%!-- Documentation (opens in new tab) --%>
            <a
              href={~p"/integration"}
              target="_blank"
              rel="noopener noreferrer"
              title="Documentation"
              class={[
                "flex items-center gap-3 rounded-lg text-sm font-medium transition-all",
                @collapsed && "px-3 py-2.5 justify-center",
                !@collapsed && "px-3 py-2.5",
                "sidebar-link-inactive"
              ]}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-5 h-5 flex-shrink-0"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M12 6.042A8.967 8.967 0 006 3.75c-1.052 0-2.062.18-3 .512v14.25A8.987 8.987 0 016 18c2.305 0 4.408.867 6 2.292m0-14.25a8.966 8.966 0 016-2.292c1.052 0 2.062.18 3 .512v14.25A8.987 8.987 0 0018 18a8.967 8.967 0 00-6 2.292m0-14.25v14.25"
                />
              </svg>
              <span :if={!@collapsed}>Documentation</span>
              <svg
                :if={!@collapsed}
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.6"
                stroke="currentColor"
                class="w-3 h-3 ml-auto opacity-50"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M13.5 6H5.25A2.25 2.25 0 003 8.25v10.5A2.25 2.25 0 005.25 21h10.5A2.25 2.25 0 0018 18.75V10.5m-10.5 6L21 3m0 0h-5.25M21 3v5.25"
                />
              </svg>
            </a>
          </div>
        </nav>

        <%!-- User Menu Footer (Fixed Footer) --%>
        <div class="flex-shrink-0 px-3 py-3" style="border-top: 1px solid var(--border-color)">
          <div class="dropdown dropdown-top w-full">
            <div
              tabindex="0"
              role="button"
              class={[
                "flex items-center rounded-lg text-sm transition-colors hover:bg-opacity-50",
                @collapsed && "justify-center px-2 py-2",
                !@collapsed && "gap-3 w-full px-3 py-2"
              ]}
              style="background-color: var(--card-overlay)"
            >
              <div
                class="w-8 h-8 rounded-lg flex items-center justify-center flex-shrink-0"
                style="background: linear-gradient(90deg, var(--accent), var(--accent-2))"
                title={@current_user_email}
              >
                <span class="text-sm font-semibold" style="color: #0d1220">
                  {@current_user_initials}
                </span>
              </div>
              <div :if={!@collapsed} class="flex-1 min-w-0">
                <div class="text-sm font-medium truncate" style="color: var(--text-primary)">
                  {@current_user_email}
                </div>
                <div class="text-xs truncate" style="color: var(--text-secondary)">v1.0.0</div>
              </div>
              <svg
                :if={!@collapsed}
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="2"
                stroke="currentColor"
                class="w-4 h-4 flex-shrink-0"
                style="color: var(--text-secondary)"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M12 6.75a.75.75 0 110-1.5.75.75 0 010 1.5zM12 12.75a.75.75 0 110-1.5.75.75 0 010 1.5zM12 18.75a.75.75 0 110-1.5.75.75 0 010 1.5z"
                />
              </svg>
            </div>
            <ul
              tabindex="0"
              class="dropdown-content z-[1] menu p-2 shadow-lg rounded-lg w-full mb-1"
              style="background-color: var(--secondary); border: 1px solid var(--border-color)"
            >
              <li>
                <.link
                  navigate={~p"/dashboard/profile"}
                  class="px-3 py-2 text-sm flex items-center gap-2"
                >
                  <svg
                    xmlns="http://www.w3.org/2000/svg"
                    fill="none"
                    viewBox="0 0 24 24"
                    stroke-width="1.6"
                    stroke="currentColor"
                    class="w-4 h-4"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      d="M15.75 6a3.75 3.75 0 11-7.5 0 3.75 3.75 0 017.5 0zM4.501 20.118a7.5 7.5 0 0114.998 0A17.933 17.933 0 0112 21.75c-2.676 0-5.216-.584-7.499-1.632z"
                    />
                  </svg>
                  Profile
                </.link>
              </li>
              <li>
                <.link
                  navigate={~p"/dashboard/settings/workspace"}
                  class="px-3 py-2 text-sm flex items-center gap-2"
                >
                  <svg
                    xmlns="http://www.w3.org/2000/svg"
                    fill="none"
                    viewBox="0 0 24 24"
                    stroke-width="1.6"
                    stroke="currentColor"
                    class="w-4 h-4"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      d="M3.75 21h16.5M4.5 3h15M5.25 3v18m13.5-18v18M9 6.75h1.5m-1.5 3h1.5m-1.5 3h1.5m3-6H15m-1.5 3H15m-1.5 3H15M9 21v-3.375c0-.621.504-1.125 1.125-1.125h3.75c.621 0 1.125.504 1.125 1.125V21"
                    />
                  </svg>
                  Workspace Settings
                </.link>
              </li>
              <div class="my-1" style="border-top: 1px solid var(--border-color)"></div>
              <li>
                <.link
                  href={~p"/sign-out"}
                  method="delete"
                  class="px-3 py-2 text-sm flex items-center gap-2"
                >
                  <svg
                    xmlns="http://www.w3.org/2000/svg"
                    fill="none"
                    viewBox="0 0 24 24"
                    stroke-width="1.6"
                    stroke="currentColor"
                    class="w-4 h-4"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      d="M15.75 9V5.25A2.25 2.25 0 0013.5 3h-6a2.25 2.25 0 00-2.25 2.25v13.5A2.25 2.25 0 007.5 21h6a2.25 2.25 0 002.25-2.25V15M12 9l-3 3m0 0l3 3m-3-3h12.75"
                    />
                  </svg>
                  Sign out
                </.link>
              </li>
            </ul>
          </div>
        </div>
      </aside>
    </div>
    """
  end
end
