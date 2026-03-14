defmodule NotifyGateWeb.RulesLive.Components.ActionsTab do
  @moduledoc """
  Component for the Actions tab in the rule form
  """
  use NotifyGateWeb, :html

  import NotifyGateWeb.RulesLive.Components.Actions.ThrottleForm
  import NotifyGateWeb.RulesLive.Components.Actions.MuteForm
  import NotifyGateWeb.RulesLive.Components.Actions.RouteForm
  import NotifyGateWeb.RulesLive.Components.Actions.EscalateForm
  import NotifyGateWeb.RulesLive.Components.Actions.TransformForm

  attr :actions, :list, required: true
  attr :visible, :boolean, default: true
  attr :errors, :map, default: %{}
  attr :connectors, :list, default: []
  attr :templates, :list, default: []

  def actions_tab(assigns) do
    ~H"""
    <div style={if !@visible, do: "display: none"}>
      <div class="card rounded-xl" style="background-color: var(--secondary)">
        <div class="card-body">
          <div class="flex justify-between items-center mb-4">
            <h3 class="card-title text-lg" style="color: var(--text-primary)">Actions</h3>
            <div class="dropdown dropdown-end" id="add-action-dropdown">
              <div tabindex="0" role="button" class="btn btn-sm btn-success">
                + Add Action
                <svg
                  xmlns="http://www.w3.org/2000/svg"
                  class="h-4 w-4 ml-1"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 9l-7 7-7-7"
                  />
                </svg>
              </div>
              <ul
                tabindex="0"
                class="dropdown-content menu bg-base-100 rounded-box z-[1] w-64 p-2 shadow-lg"
                style="border: 1px solid var(--border-color)"
              >
                <li>
                  <a
                    phx-click="add_action"
                    phx-value-type="throttle"
                    onclick="document.activeElement.blur()"
                  >
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-5 w-5"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke="currentColor"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                      />
                    </svg>
                    <div>
                      <div class="font-semibold">Throttle</div>
                      <div class="text-xs opacity-60">Limit event frequency over time</div>
                    </div>
                  </a>
                </li>
                <li>
                  <a
                    phx-click="add_action"
                    phx-value-type="mute"
                    onclick="document.activeElement.blur()"
                  >
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-5 w-5"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke="currentColor"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M5.586 15H4a1 1 0 01-1-1v-4a1 1 0 011-1h1.586l4.707-4.707C10.923 3.663 12 4.109 12 5v14c0 .891-1.077 1.337-1.707.707L5.586 15z"
                      />
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M17 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2"
                      />
                    </svg>
                    <div>
                      <div class="font-semibold">Mute</div>
                      <div class="text-xs opacity-60">Block events from being sent</div>
                    </div>
                  </a>
                </li>
                <li>
                  <a
                    phx-click="add_action"
                    phx-value-type="route"
                    onclick="document.activeElement.blur()"
                  >
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-5 w-5"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke="currentColor"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M8 12h.01M12 12h.01M16 12h.01M21 12c0 4.418-4.03 8-9 8a9.863 9.863 0 01-4.255-.949L3 20l1.395-3.72C3.512 15.042 3 13.574 3 12c0-4.418 4.03-8 9-8s9 3.582 9 8z"
                      />
                    </svg>
                    <div>
                      <div class="font-semibold">Route</div>
                      <div class="text-xs opacity-60">Send events to notification channels</div>
                    </div>
                  </a>
                </li>
                <li>
                  <a
                    phx-click="add_action"
                    phx-value-type="escalate"
                    onclick="document.activeElement.blur()"
                  >
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-5 w-5"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke="currentColor"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
                      />
                    </svg>
                    <div>
                      <div class="font-semibold">Escalate</div>
                      <div class="text-xs opacity-60">Re-route events after a time delay</div>
                    </div>
                  </a>
                </li>
                <li>
                  <a
                    phx-click="add_action"
                    phx-value-type="transform"
                    onclick="document.activeElement.blur()"
                  >
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-5 w-5"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke="currentColor"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                      />
                    </svg>
                    <div>
                      <div class="font-semibold">Transform</div>
                      <div class="text-xs opacity-60">Modify event data before routing</div>
                    </div>
                  </a>
                </li>
              </ul>
            </div>
          </div>

          <%= if @actions == [] do %>
            <div class="text-center py-12">
              <p class="text-lg mb-2" style="color: var(--text-secondary)">No actions configured</p>
              <p
                class={[
                  "text-sm",
                  if(@errors[:actions_count], do: "text-error", else: "")
                ]}
                style={if !@errors[:actions_count], do: "color: var(--text-secondary)"}
              >
                <%= if @errors[:actions_count] do %>
                  {@errors[:actions_count]}. Select an action type and click "Add Action" to get started (at least one action and maximum 10).
                <% else %>
                  Select an action type and click "Add Action" to get started (at least one action and maximum 10)
                <% end %>
              </p>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for {action, index} <- Enum.with_index(@actions) do %>
                <div
                  class="card"
                  style="background-color: var(--background); border: 1px solid var(--border-color)"
                >
                  <div class="card-body p-4">
                    <div class="flex justify-between items-center mb-4">
                      <h4 class="font-semibold text-base" style="color: var(--text-primary)">
                        #{index + 1} - {String.capitalize(action["type"] || "unknown")}
                      </h4>
                      <button
                        type="button"
                        class="btn btn-sm btn-ghost btn-circle"
                        phx-click="remove_action"
                        phx-value-index={index}
                        title="Remove action"
                      >
                        <svg
                          xmlns="http://www.w3.org/2000/svg"
                          class="h-5 w-5"
                          fill="none"
                          viewBox="0 0 24 24"
                          stroke="currentColor"
                        >
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16"
                          />
                        </svg>
                      </button>
                    </div>
                    <%= cond do %>
                      <% action["type"] == "throttle" -> %>
                        <.throttle_form action={action} index={index} />
                      <% action["type"] == "mute" -> %>
                        <.mute_form action={action} index={index} />
                      <% action["type"] == "route" -> %>
                        <.route_form
                          action={action}
                          index={index}
                          connectors={@connectors}
                          templates={@templates}
                          errors={Map.get(@errors, :"action_#{index}", %{})}
                        />
                      <% action["type"] == "escalate" -> %>
                        <.escalate_form
                          action={action}
                          index={index}
                          connectors={@connectors}
                          templates={@templates}
                          errors={Map.get(@errors, :"action_#{index}", %{})}
                        />
                      <% action["type"] == "transform" -> %>
                        <.transform_form action={action} index={index} />
                      <% true -> %>
                        <div class="text-sm" style="color: var(--text-secondary)">
                          Unknown action type
                        </div>
                    <% end %>
                  </div>
                </div>
              <% end %>
            </div>
            <%= if @errors[:actions_count] && length(@actions) > 0 do %>
              <div class="mt-2">
                <p class="text-sm text-error">{@errors[:actions_count]}</p>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end
end
