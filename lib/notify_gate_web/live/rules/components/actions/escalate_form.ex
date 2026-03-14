defmodule NotifyGateWeb.RulesLive.Components.Actions.EscalateForm do
  @moduledoc """
  Form component for escalate action configuration
  """
  use NotifyGateWeb, :html

  attr :action, :map, required: true
  attr :index, :integer, required: true
  attr :connectors, :list, default: []
  attr :templates, :list, default: []
  attr :errors, :map, default: %{}

  def escalate_form(assigns) do
    # Get IDs of already selected connectors
    selected_ids =
      (assigns.action["to"] || [])
      |> Enum.map(& &1["connector_id"])
      |> MapSet.new()

    # Filter out already selected connectors
    available_connectors =
      assigns.connectors
      |> Enum.reject(fn conn -> MapSet.member?(selected_ids, conn.id) end)

    assigns = assign(assigns, :available_connectors, available_connectors)

    ~H"""
    <div
      class="alert mb-4"
      style="background: linear-gradient(135deg, rgba(251, 146, 60, 0.1) 0%, rgba(234, 88, 12, 0.1) 100%); border: 1px solid var(--border-color)"
    >
      <div class="flex items-start gap-3">
        <svg
          xmlns="http://www.w3.org/2000/svg"
          class="h-5 w-5 flex-shrink-0"
          style="color: rgb(251, 146, 60)"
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
        <div class="flex-1">
          <div class="font-semibold text-sm mb-1" style="color: var(--text-primary)">
            Re-route Events After A Time Delay
          </div>
          <div class="text-xs leading-relaxed" style="color: var(--text-secondary)">
            Waits for a specified time period before routing events to different channels. Perfect for escalating unresolved issues to higher priority channels or on-call teams.
          </div>
        </div>
      </div>
    </div>
    <div class="space-y-3">
      <div class="grid grid-cols-2 gap-4">
        <div class="form-control">
          <label class="label">
            <span class="label-text" style="color: var(--text-secondary)">
              Delay (seconds)
            </span>
          </label>
          <input
            type="number"
            class="input input-bordered"
            value={@action["after_seconds"] || 900}
            phx-blur="update_action_field"
            phx-value-index={@index}
            phx-value-field="after_seconds"
          />
        </div>
        <div class="form-control">
          <label class="label">
            <span class="label-text" style="color: var(--text-secondary)">
              Minimum Level
            </span>
          </label>
          <input
            type="text"
            class="input input-bordered"
            value={@action["min_level"] || ""}
            placeholder="e.g., error"
            phx-blur="update_action_field"
            phx-value-index={@index}
            phx-value-field="min_level"
          />
        </div>
      </div>

      <div>
        <div class="flex justify-between items-center mb-3">
          <span class="text-sm font-medium" style="color: var(--text-secondary)">
            Escalate To
          </span>
          <%= if @available_connectors != [] do %>
            <div class="dropdown dropdown-end" id={"add-escalate-connector-dropdown-#{@index}"}>
              <div tabindex="0" role="button" class="btn btn-sm btn-success">
                + Add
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
                class="dropdown-content menu bg-base-100 rounded-box z-[1] w-72 p-2 shadow-lg"
                style="border: 1px solid var(--border-color)"
              >
                <%= for connector <- @available_connectors do %>
                  <li>
                    <a
                      phx-click="add_escalate_connector"
                      phx-value-action_index={@index}
                      phx-value-connector_id={connector.id}
                      onclick="document.activeElement.blur()"
                    >
                      <div
                        class="h-8 w-8 rounded flex items-center justify-center flex-shrink-0"
                        style="background-color: var(--secondary)"
                      >
                        <img
                          src={connector_icon_path(connector.kind)}
                          alt={to_string(connector.kind)}
                          class="w-5 h-5"
                        />
                      </div>
                      <div class="flex-1">
                        <div class="flex items-center gap-2">
                          <div class="font-semibold text-sm">{connector.name}</div>
                          <%= if !connector.is_enabled do %>
                            <span
                              class="px-1.5 py-0.5 text-xs font-semibold rounded"
                              style="background-color: rgba(245, 158, 11, 0.1); color: #f59e0b"
                            >
                              DISABLED
                            </span>
                          <% end %>
                        </div>
                        <div class="text-xs opacity-60">
                          {String.capitalize(to_string(connector.kind))}
                        </div>
                      </div>
                    </a>
                  </li>
                <% end %>
              </ul>
            </div>
          <% end %>
        </div>
        <%= if @action["to"] == [] or is_nil(@action["to"]) do %>
          <div
            class={[
              "text-center py-6 text-sm rounded-lg",
              if(@errors[:to], do: "border-2 border-error", else: "")
            ]}
            style="color: var(--text-secondary); background-color: var(--secondary)"
          >
            <%= if @connectors == [] do %>
              No connectors available.
              <a href="/dashboard/connectors" class="link link-primary">
                Create connectors first
              </a>
              to enable escalation.
            <% else %>
              <div class={if @errors[:to], do: "text-error font-semibold", else: ""}>
                <%= if @errors[:to] do %>
                  {@errors[:to]}
                <% else %>
                  No connectors selected for escalation. Select a connector from the dropdown above.
                <% end %>
              </div>
            <% end %>
          </div>
        <% else %>
          <div class="space-y-3">
            <%= for {connector_ref, conn_idx} <- Enum.with_index(@action["to"]) do %>
              <% connector = Enum.find(@connectors, fn c -> c.id == connector_ref["connector_id"] end) %>
              <%= if connector do %>
                <div
                  class="card p-4"
                  style="background-color: var(--secondary); border: 1px solid var(--border-color)"
                >
                  <div class="flex justify-between items-start mb-3">
                    <div class="flex items-center gap-3">
                      <div
                        class="h-10 w-10 rounded-lg flex items-center justify-center"
                        style="background-color: var(--secondary)"
                      >
                        <img
                          src={connector_icon_path(connector.kind)}
                          alt={to_string(connector.kind)}
                          class="w-6 h-6"
                        />
                      </div>
                      <div class="flex-1">
                        <div class="flex items-center gap-2">
                          <div class="font-semibold text-sm" style="color: var(--text-primary)">
                            {connector.name}
                          </div>
                          <%= if !connector.is_enabled do %>
                            <span
                              class="px-2 py-0.5 text-xs font-semibold rounded"
                              style="background-color: rgba(245, 158, 11, 0.1); color: #f59e0b; border: 1px solid #f59e0b"
                            >
                              Disabled
                            </span>
                          <% end %>
                        </div>
                        <div class="text-xs" style="color: var(--text-secondary)">
                          {String.capitalize(to_string(connector.kind))}
                        </div>
                      </div>
                    </div>
                    <button
                      type="button"
                      class="btn btn-xs btn-ghost btn-circle"
                      phx-click="remove_escalate_connector"
                      phx-value-action_index={@index}
                      phx-value-connector_index={conn_idx}
                      title="Remove connector"
                    >
                      <svg
                        xmlns="http://www.w3.org/2000/svg"
                        class="h-4 w-4"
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
                  <div class="form-control">
                    <label class="label">
                      <span class="label-text text-xs" style="color: var(--text-secondary)">
                        Template (optional)
                      </span>
                    </label>
                    <%= if @templates == [] do %>
                      <div
                        class="alert alert-info py-2 px-3"
                        style="background-color: var(--secondary); border: 1px solid var(--border-color)"
                      >
                        <div class="flex items-center gap-2">
                          <svg
                            xmlns="http://www.w3.org/2000/svg"
                            class="h-4 w-4"
                            fill="none"
                            viewBox="0 0 24 24"
                            stroke="currentColor"
                          >
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                            />
                          </svg>
                          <span class="text-xs">
                            No templates available.
                            <a
                              href="/dashboard/templates"
                              class="link link-primary"
                            >
                              Create templates
                            </a>
                            to customize message formatting.
                          </span>
                        </div>
                      </div>
                    <% else %>
                      <select
                        id={"escalate-template-select-#{@index}-#{conn_idx}"}
                        class="select select-bordered select-sm"
                        data-action-index={@index}
                        data-connector-index={conn_idx}
                        phx-change="update_escalate_connector_template"
                        name={"escalate_template_#{@index}_#{conn_idx}"}
                      >
                        <option value="">None (use connector default)</option>
                        <%= for template <- @templates do %>
                          <option
                            value={template.template_id}
                            selected={connector_ref["template_id"] == template.template_id}
                          >
                            {template.template_id} ({String.capitalize(to_string(template.kind))})
                          </option>
                        <% end %>
                      </select>
                      <label class="label">
                        <span class="label-text-alt text-xs" style="color: var(--text-secondary)">
                          Override message template for this connector
                        </span>
                      </label>
                    <% end %>
                  </div>
                </div>
              <% end %>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp connector_icon_path(kind) do
    case kind do
      :feishu -> "/images/feishu.svg"
      :slack -> "/images/slack.svg"
      :discord -> "/images/discord.svg"
      :email -> "/images/email.svg"
      :webhook -> "/images/webhook.svg"
      :push -> "/images/push.svg"
      :teams -> "/images/teams.svg"
      :telegram -> "/images/telegram.svg"
      _ -> "/images/webhook.svg"
    end
  end
end
