defmodule NotifyGateWeb.Components.UI.Topbar do
  use NotifyGateWeb, :live_component

  @impl true
  def render(assigns) do
    ~H"""
    <div
      class="fixed top-0 right-0 z-50 px-4 py-4 flex items-center justify-between w-full lg:w-[calc(100%-16rem)]"
      style="background-color: var(--secondary); border-bottom: 1px solid var(--border-color)"
    >
      <%!-- Mobile menu toggle --%>
      <div class="flex-none lg:hidden">
        <label
          for="sidebar-drawer"
          class="p-2 rounded-lg hover:bg-opacity-50 transition-colors cursor-pointer"
          style="background-color: var(--card-overlay)"
        >
          <svg
            xmlns="http://www.w3.org/2000/svg"
            fill="none"
            viewBox="0 0 24 24"
            stroke-width="1.5"
            stroke="currentColor"
            class="w-5 h-5"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              d="M3.75 6.75h16.5M3.75 12h16.5m-16.5 5.25h16.5"
            />
          </svg>
        </label>
      </div>

      <%!-- Page title / Breadcrumb --%>
      <div class="flex-1 ml-4 lg:ml-0">
        <h1 class="text-xl font-semibold lg:hidden" style="color: var(--text-primary)">
          {@page_title}
        </h1>
        <div class="hidden lg:flex items-center gap-2 text-sm" style="color: var(--text-secondary)">
          <span class="font-medium" style="color: var(--text-primary)">{@workspace_name}</span>
          <span>/</span>
          <span>{@page_title}</span>
        </div>
      </div>

      <%!-- Theme toggle --%>
      <div class="flex-none ml-3">
        <Layouts.theme_toggle />
      </div>
    </div>
    """
  end
end
