defmodule NotifyGateWeb.RulesLive.Components.Actions.ChannelForm do
  @moduledoc """
  Form component for channel configuration within route action
  """
  use NotifyGateWeb, :html

  attr :channel, :map, required: true
  attr :action_index, :integer, required: true
  attr :channel_index, :integer, required: true

  def channel_form(assigns) do
    ~H"""
    <div
      class="card p-3"
      style="background-color: var(--secondary); border: 1px solid var(--border-color)"
    >
      <div class="flex justify-between items-center mb-3">
        <span class="text-xs font-semibold" style="color: var(--text-primary)">
          Channel #{@channel_index + 1}
        </span>
        <button
          type="button"
          class="btn btn-xs btn-error btn-outline"
          phx-click="remove_channel"
          phx-value-action_index={@action_index}
          phx-value-channel_index={@channel_index}
        >
          Remove
        </button>
      </div>
      <div class="grid grid-cols-2 gap-3">
        <div class="form-control">
          <label class="label">
            <span class="label-text text-xs" style="color: var(--text-secondary)">
              Kind
            </span>
          </label>
          <select
            class="select select-bordered"
            phx-change="update_channel_field"
            phx-value-action_index={@action_index}
            phx-value-channel_index={@channel_index}
            phx-value-field="kind"
          >
            <option value="feishu" selected={@channel["kind"] == "feishu"}>
              Feishu
            </option>
            <option value="slack" selected={@channel["kind"] == "slack"}>
              Slack
            </option>
            <option value="discord" selected={@channel["kind"] == "discord"}>
              Discord
            </option>
            <option value="email" selected={@channel["kind"] == "email"}>
              Email
            </option>
            <option value="webhook" selected={@channel["kind"] == "webhook"}>
              Webhook
            </option>
          </select>
        </div>
        <div class="form-control">
          <label class="label">
            <span class="label-text text-xs" style="color: var(--text-secondary)">
              Template ID
            </span>
          </label>
          <input
            type="text"
            class="input input-bordered"
            value={@channel["template_id"] || ""}
            phx-blur="update_channel_field"
            phx-value-action_index={@action_index}
            phx-value-channel_index={@channel_index}
            phx-value-field="template_id"
          />
        </div>
        <%= cond do %>
          <% @channel["kind"] in ["feishu", "slack", "discord"] -> %>
            <div class="form-control col-span-2">
              <label class="label">
                <span class="label-text text-xs" style="color: var(--text-secondary)">
                  Channel ID
                </span>
              </label>
              <input
                type="text"
                class="input input-bordered"
                value={@channel["channel_id"] || ""}
                phx-blur="update_channel_field"
                phx-value-action_index={@action_index}
                phx-value-channel_index={@channel_index}
                phx-value-field="channel_id"
              />
            </div>
          <% @channel["kind"] == "email" -> %>
            <div class="form-control col-span-2">
              <label class="label">
                <span class="label-text text-xs" style="color: var(--text-secondary)">
                  Recipients (comma-separated)
                </span>
              </label>
              <input
                type="text"
                class="input input-bordered"
                value={
                  if is_list(@channel["to"]),
                    do: Enum.join(@channel["to"], ", "),
                    else: @channel["to"] || ""
                }
                placeholder="user@example.com, team@example.com"
                phx-blur="update_channel_field"
                phx-value-action_index={@action_index}
                phx-value-channel_index={@channel_index}
                phx-value-field="to"
              />
            </div>
            <div class="form-control col-span-2">
              <label class="label">
                <span class="label-text text-xs" style="color: var(--text-secondary)">
                  Subject
                </span>
              </label>
              <input
                type="text"
                class="input input-bordered"
                value={@channel["subject"] || ""}
                phx-blur="update_channel_field"
                phx-value-action_index={@action_index}
                phx-value-channel_index={@channel_index}
                phx-value-field="subject"
              />
            </div>
          <% @channel["kind"] == "webhook" -> %>
            <div class="form-control col-span-2">
              <label class="label">
                <span class="label-text text-xs" style="color: var(--text-secondary)">
                  Webhook URL
                </span>
              </label>
              <input
                type="text"
                class="input input-bordered"
                value={@channel["url"] || ""}
                placeholder="https://..."
                phx-blur="update_channel_field"
                phx-value-action_index={@action_index}
                phx-value-channel_index={@channel_index}
                phx-value-field="url"
              />
            </div>
          <% true -> %>
        <% end %>
      </div>
    </div>
    """
  end
end
