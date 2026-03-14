defmodule NotifyGateWeb.RulesLive.Components.RuleCard do
  @moduledoc """
  Component for displaying a single rule card
  """
  use NotifyGateWeb, :live_component

  def render(assigns) do
    ~H"""
    <div class="card rounded-2xl p-5 transition-all">
      <div class="flex items-center gap-4">
        <%!-- Drag Handle --%>
        <div class="flex-shrink-0 drag-handle cursor-move">
          <div
            class="h-10 w-10 rounded-lg flex items-center justify-center hover:bg-opacity-80 transition-all"
            style="background-color: var(--secondary)"
            title="Drag to reorder"
          >
            <svg
              xmlns="http://www.w3.org/2000/svg"
              fill="none"
              viewBox="0 0 24 24"
              stroke-width="1.5"
              stroke="currentColor"
              class="w-5 h-5"
              style="color: var(--text-secondary)"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                d="M3.75 9h16.5m-16.5 6.75h16.5"
              />
            </svg>
          </div>
        </div>

        <%!-- Priority Badge --%>
        <div class="flex-shrink-0">
          <div
            class="h-10 w-10 rounded-lg flex items-center justify-center"
            style="background-color: var(--secondary)"
          >
            <div class="text-lg font-bold" style="color: var(--text-primary)" title="Priority">
              {@rule.priority}
            </div>
          </div>
        </div>

        <%!-- Rule Details --%>
        <div class="flex-1 min-w-0">
          <%!-- Title & Badges --%>
          <div class="flex items-center gap-2 mb-2">
            <h3 class="text-base font-bold truncate" style="color: var(--text-primary)">
              {@rule.name}
            </h3>
            <%= if @rule.is_enabled do %>
              <span
                class="px-2 py-0.5 text-xs font-semibold rounded whitespace-nowrap"
                style="background-color: rgba(34, 197, 94, 0.1); color: #22c55e; border: 1px solid #22c55e"
              >
                Enabled
              </span>
            <% else %>
              <span
                class="px-2 py-0.5 text-xs font-semibold rounded whitespace-nowrap"
                style="background-color: rgba(239, 68, 68, 0.1); color: #ef4444; border: 1px solid #ef4444"
              >
                Disabled
              </span>
            <% end %>
            <%= if @rule.stop_on_match do %>
              <span
                class="px-2 py-0.5 text-xs font-semibold rounded whitespace-nowrap"
                style="background-color: var(--secondary); color: var(--text-secondary); border: 1px solid var(--border-color)"
              >
                Stop on Match
              </span>
            <% end %>
            <%= if Map.get(@rule, :disabled_connectors, []) != [] do %>
              <span
                class="px-2 py-0.5 text-xs font-semibold rounded whitespace-nowrap flex items-center gap-1"
                style="background-color: rgba(245, 158, 11, 0.1); color: #f59e0b; border: 1px solid #f59e0b"
                title={"Disabled connectors: #{Enum.join(Map.get(@rule, :disabled_connectors, []), ", ")}"}
              >
                <svg
                  xmlns="http://www.w3.org/2000/svg"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke-width="2"
                  stroke="currentColor"
                  class="w-3 h-3"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    d="M12 9v3.75m-9.303 3.376c-.866 1.5.217 3.374 1.948 3.374h14.71c1.73 0 2.813-1.874 1.948-3.374L13.949 3.378c-.866-1.5-3.032-1.5-3.898 0L2.697 16.126zM12 15.75h.007v.008H12v-.008z"
                  />
                </svg>
                Connector Disabled
              </span>
            <% end %>
          </div>

          <%!-- Details in single line --%>
          <div class="flex items-center gap-4 text-xs">
            <%!-- Scope --%>
            <div class="flex items-center gap-1.5">
              <span class="font-semibold" style="color: var(--text-secondary)">SCOPE:</span>
              <span style="color: var(--text-primary)">
                <%= if @rule.scope do %>
                  <%= cond do %>
                    <% @rule.scope["project"] && @rule.scope["module"] -> %>
                      {@rule.scope["project"]}/{@rule.scope["module"]}
                    <% @rule.scope["project"] -> %>
                      {@rule.scope["project"]}
                    <% @rule.scope["module"] -> %>
                      {@rule.scope["module"]}
                    <% true -> %>
                      All
                  <% end %>
                <% else %>
                  All
                <% end %>
              </span>
            </div>

            <%!-- Match Conditions --%>
            <div class="flex items-center gap-1.5">
              <span class="font-semibold" style="color: var(--text-secondary)">MATCH:</span>
              <div class="flex flex-wrap gap-1">
                <%= if @rule.match do %>
                  <%= if @rule.match["level"] do %>
                    <span
                      class="px-1.5 py-0.5 text-xs rounded"
                      style="background-color: var(--secondary)"
                    >
                      {Enum.join(@rule.match["level"], ", ")}
                    </span>
                  <% end %>
                  <%= if @rule.match["environment"] do %>
                    <span
                      class="px-1.5 py-0.5 text-xs rounded"
                      style="background-color: var(--secondary)"
                    >
                      {Enum.join(@rule.match["environment"], ", ")}
                    </span>
                  <% end %>
                  <%= if @rule.match["tags_any"] do %>
                    <span
                      class="px-1.5 py-0.5 text-xs rounded"
                      style="background-color: var(--secondary)"
                    >
                      {Enum.join(@rule.match["tags_any"], ", ")}
                    </span>
                  <% end %>
                  <%= if !@rule.match["level"] && !@rule.match["environment"] && !@rule.match["tags_any"] do %>
                    <span style="color: var(--text-primary)">Any</span>
                  <% end %>
                <% else %>
                  <span style="color: var(--text-primary)">Any</span>
                <% end %>
              </div>
            </div>

            <%!-- Actions --%>
            <div class="flex items-center gap-1.5">
              <span class="font-semibold" style="color: var(--text-secondary)">ACTIONS:</span>
              <span style="color: var(--text-primary)">{length(@rule.actions || [])}</span>
            </div>
          </div>
        </div>

        <%!-- Action Buttons --%>
        <div class="flex gap-2 flex-shrink-0">
          <label class="relative inline-flex items-center cursor-pointer">
            <input
              type="checkbox"
              class="sr-only peer"
              phx-click="toggle_rule"
              phx-value-id={@rule.id}
              checked={@rule.is_enabled}
            />
            <div
              class="relative w-11 h-6 rounded-full transition-all"
              style={"background-color: #{if @rule.is_enabled, do: "#22c55e", else: "#d1d5db"}"}
            >
              <div
                class="absolute top-0.5 left-0.5 bg-white rounded-full h-5 w-5 transition-transform"
                style={"transform: #{if @rule.is_enabled, do: "translateX(20px)", else: "translateX(0)"}"}
              >
              </div>
            </div>
          </label>
          <button
            class="px-3 py-2 rounded-lg transition-colors"
            style="color: #3b82f6; background-color: rgba(59, 130, 246, 0.1)"
            phx-click="edit_rule"
            phx-value-id={@rule.id}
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
                d="M16.862 4.487l1.687-1.688a1.875 1.875 0 112.652 2.652L10.582 16.07a4.5 4.5 0 01-1.897 1.13L6 18l.8-2.685a4.5 4.5 0 011.13-1.897l8.932-8.931zm0 0L19.5 7.125M18 14v4.75A2.25 2.25 0 0115.75 21H5.25A2.25 2.25 0 03 18.75V8.25A2.25 2.25 0 015.25 6H10"
              />
            </svg>
          </button>
          <button
            class="px-3 py-2 rounded-lg transition-colors"
            style="color: #ef4444; background-color: rgba(239, 68, 68, 0.1)"
            phx-click="delete_rule"
            phx-value-id={@rule.id}
            data-confirm="Are you sure you want to delete this rule?"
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
                d="M14.74 9l-.346 9m-4.788 0L9.26 9m9.968-3.21c.342.052.682.107 1.022.166m-1.022-.165L18.16 19.673a2.25 2.25 0 01-2.244 2.077H8.084a2.25 2.25 0 01-2.244-2.077L4.772 5.79m14.456 0a48.108 48.108 0 00-3.478-.397m-12 .562c.34-.059.68-.114 1.022-.165m0 0a48.11 48.11 0 013.478-.397m7.5 0v-.916c0-1.18-.91-2.164-2.09-2.201a51.964 51.964 0 00-3.32 0c-1.18.037-2.09 1.022-2.09 2.201v.916m7.5 0a48.667 48.667 0 00-7.5 0"
              />
            </svg>
          </button>
        </div>
      </div>
    </div>
    """
  end
end
