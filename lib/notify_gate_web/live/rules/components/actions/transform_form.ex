defmodule NotifyGateWeb.RulesLive.Components.Actions.TransformForm do
  @moduledoc """
  Form component for transform action configuration
  """
  use NotifyGateWeb, :html

  attr :action, :map, required: true
  attr :index, :integer, required: true

  def transform_form(assigns) do
    ~H"""
    <div
      class="alert mb-4"
      style="background: linear-gradient(135deg, rgba(168, 85, 247, 0.1) 0%, rgba(139, 92, 246, 0.1) 100%); border: 1px solid var(--border-color)"
    >
      <div class="flex items-start gap-3">
        <svg
          xmlns="http://www.w3.org/2000/svg"
          class="h-5 w-5 flex-shrink-0"
          style="color: rgb(168, 85, 247)"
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
        <div class="flex-1">
          <div class="font-semibold text-sm mb-1" style="color: var(--text-primary)">
            Modify Event Data Before Routing
          </div>
          <div class="text-xs leading-relaxed" style="color: var(--text-secondary)">
            Changes event properties before they're sent to notification channels. You can override severity levels or add custom tags to enrich event metadata.
          </div>
        </div>
      </div>
    </div>
    <div class="space-y-4">
      <div class="grid grid-cols-2 gap-4">
        <div class="form-control">
          <label class="label">
            <span class="label-text" style="color: var(--text-secondary)">
              Set Level
            </span>
          </label>
          <form phx-change="update_action_field">
            <input type="hidden" name="index" value={@index} />
            <input type="hidden" name="field" value="set_level" />
            <select
              id={"transform_level_#{@index}"}
              name="value"
              class="select select-bordered w-full"
            >
              <option value="" selected={is_nil(@action["set_level"]) || @action["set_level"] == ""}>
                No change
              </option>
              <option value="debug" selected={@action["set_level"] == "debug"}>Debug</option>
              <option value="info" selected={@action["set_level"] == "info"}>Info</option>
              <option value="notice" selected={@action["set_level"] == "notice"}>Notice</option>
              <option value="warn" selected={@action["set_level"] == "warn"}>Warning</option>
              <option value="error" selected={@action["set_level"] == "error"}>Error</option>
              <option value="critical" selected={@action["set_level"] == "critical"}>
                Critical
              </option>
              <option value="alert" selected={@action["set_level"] == "alert"}>Alert</option>
              <option value="emergency" selected={@action["set_level"] == "emergency"}>
                Emergency
              </option>
            </select>
          </form>
          <label class="label">
            <span class="label-text-alt" style="color: var(--text-secondary)">
              Override event severity level
            </span>
          </label>
        </div>
        <div class="form-control">
          <label class="label">
            <span class="label-text" style="color: var(--text-secondary)">
              Set Priority
            </span>
          </label>
          <form phx-change="update_action_field">
            <input type="hidden" name="index" value={@index} />
            <input type="hidden" name="field" value="set_priority" />
            <select
              id={"transform_priority_#{@index}"}
              name="value"
              class="select select-bordered w-full"
            >
              <option
                value=""
                selected={is_nil(@action["set_priority"]) || @action["set_priority"] == ""}
              >
                No change
              </option>
              <option value="low" selected={@action["set_priority"] == "low"}>Low</option>
              <option value="normal" selected={@action["set_priority"] == "normal"}>Normal</option>
              <option value="high" selected={@action["set_priority"] == "high"}>High</option>
              <option value="urgent" selected={@action["set_priority"] == "urgent"}>Urgent</option>
            </select>
          </form>
          <label class="label">
            <span class="label-text-alt" style="color: var(--text-secondary)">
              Override event priority
            </span>
          </label>
        </div>
      </div>
      <div class="grid grid-cols-2 gap-4">
        <div class="form-control">
          <label class="label">
            <span class="label-text" style="color: var(--text-secondary)">
              Add Tags (comma-separated)
            </span>
          </label>
          <input
            type="text"
            class="input input-bordered"
            value={
              if is_list(@action["add_tags"]),
                do: Enum.join(@action["add_tags"], ", "),
                else: @action["add_tags"] || ""
            }
            placeholder="tag1, tag2, tag3"
            phx-blur="update_action_field"
            phx-value-index={@index}
            phx-value-field="add_tags"
          />
          <label class="label">
            <span class="label-text-alt" style="color: var(--text-secondary)">
              Add these tags to the event
            </span>
          </label>
        </div>
        <div class="form-control">
          <label class="label">
            <span class="label-text" style="color: var(--text-secondary)">
              Remove Tags (comma-separated)
            </span>
          </label>
          <input
            type="text"
            class="input input-bordered"
            value={
              if is_list(@action["remove_tags"]),
                do: Enum.join(@action["remove_tags"], ", "),
                else: @action["remove_tags"] || ""
            }
            placeholder="tag1, tag2"
            phx-blur="update_action_field"
            phx-value-index={@index}
            phx-value-field="remove_tags"
          />
          <label class="label">
            <span class="label-text-alt" style="color: var(--text-secondary)">
              Remove these tags from the event
            </span>
          </label>
        </div>
      </div>
      <div class="divider" style="color: var(--text-secondary)">Metadata Transformations</div>
      <div class="space-y-3">
        <div class="form-control">
          <label class="label">
            <span class="label-text" style="color: var(--text-secondary)">
              Set Metadata (JSON)
            </span>
          </label>
          <textarea
            id={"transform_metadata_#{@index}"}
            class={[
              "textarea textarea-bordered font-mono text-sm",
              if(@action["_metadata_error"], do: "textarea-error", else: "")
            ]}
            rows="4"
            placeholder='{"key": "value", "count": 123}'
            phx-blur="update_action_field"
            phx-value-index={@index}
            phx-value-field="set_metadata"
          >{@action["set_metadata"] || ""}</textarea>
          <%= if @action["_metadata_error"] do %>
            <label class="label">
              <span class="label-text-alt text-error">
                ❌ {@action["_metadata_error"]}
              </span>
            </label>
          <% else %>
            <label class="label">
              <span class="label-text-alt" style="color: var(--text-secondary)">
                Merge or set custom metadata fields (must be valid JSON object)
              </span>
            </label>
          <% end %>
        </div>
        <div class="form-control">
          <label class="label">
            <span class="label-text" style="color: var(--text-secondary)">
              Remove Metadata Keys (comma-separated)
            </span>
          </label>
          <input
            type="text"
            class="input input-bordered"
            value={
              if is_list(@action["remove_metadata_keys"]),
                do: Enum.join(@action["remove_metadata_keys"], ", "),
                else: @action["remove_metadata_keys"] || ""
            }
            placeholder="temp_key, debug_info"
            phx-blur="update_action_field"
            phx-value-index={@index}
            phx-value-field="remove_metadata_keys"
          />
          <label class="label">
            <span class="label-text-alt" style="color: var(--text-secondary)">
              Remove these keys from event metadata
            </span>
          </label>
        </div>
      </div>
    </div>
    """
  end
end
