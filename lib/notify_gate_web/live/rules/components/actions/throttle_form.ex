defmodule NotifyGateWeb.RulesLive.Components.Actions.ThrottleForm do
  @moduledoc """
  Form component for throttle action configuration
  """
  use NotifyGateWeb, :html

  attr :action, :map, required: true
  attr :index, :integer, required: true

  def throttle_form(assigns) do
    ~H"""
    <div
      class="alert mb-4"
      style="background: linear-gradient(135deg, rgba(59, 130, 246, 0.1) 0%, rgba(147, 51, 234, 0.1) 100%); border: 1px solid var(--border-color)"
    >
      <div class="flex items-start gap-3">
        <svg
          xmlns="http://www.w3.org/2000/svg"
          class="h-5 w-5 flex-shrink-0"
          style="color: rgb(59, 130, 246)"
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
        <div class="flex-1">
          <div class="font-semibold text-sm mb-1" style="color: var(--text-primary)">
            Limit Event Frequency Over Time
          </div>
          <div class="text-xs leading-relaxed" style="color: var(--text-secondary)">
            Controls how many events can be processed within a specific time window. For example, allow maximum 3 events per 5 minutes to prevent notification spam.
          </div>
        </div>
      </div>
    </div>
    <div class="grid grid-cols-2 gap-4">
      <div class="form-control">
        <label class="label">
          <span class="label-text" style="color: var(--text-secondary)">
            Throttle By
          </span>
        </label>
        <select
          id={"throttle_key_#{@index}"}
          class="select select-bordered"
          phx-change="update_action_field"
          phx-value-index={@index}
          phx-value-field="key"
          title="Choose what aspect to throttle on"
        >
          <option
            value="event_type"
            selected={@action["key"] == "event_type" || @action["key"] == "event_key"}
          >
            Event Type (recommended)
          </option>
          <option value="project" selected={@action["key"] == "project"}>
            Project
          </option>
          <option value="module" selected={@action["key"] == "module"}>
            Module
          </option>
          <option value="environment" selected={@action["key"] == "environment"}>
            Environment
          </option>
          <option value="level" selected={@action["key"] == "level"}>
            Level (error, warn, etc.)
          </option>
          <option value="dedup_key" selected={@action["key"] == "dedup_key"}>
            Deduplication Key
          </option>
          <option value="fingerprint" selected={@action["key"] == "fingerprint"}>
            Fingerprint (exact match)
          </option>
        </select>
        <label class="label">
          <span class="label-text-alt" style="color: var(--text-secondary)">
            Group events by this field for throttling
          </span>
        </label>
      </div>
      <div class="form-control">
        <label class="label">
          <span class="label-text" style="color: var(--text-secondary)">
            Time Window (seconds)
          </span>
        </label>
        <input
          type="number"
          class="input input-bordered"
          value={@action["window_seconds"] || 300}
          phx-blur="update_action_field"
          phx-value-index={@index}
          phx-value-field="window_seconds"
          min="1"
          placeholder="300"
          title="Duration of the throttle window"
        />
        <label class="label">
          <span class="label-text-alt" style="color: var(--text-secondary)">
            Default: 300 (5 minutes)
          </span>
        </label>
      </div>
      <div class="form-control">
        <label class="label">
          <span class="label-text" style="color: var(--text-secondary)">
            Max Events (Burst)
          </span>
        </label>
        <input
          type="number"
          class="input input-bordered"
          value={@action["burst"] || 3}
          phx-blur="update_action_field"
          phx-value-index={@index}
          phx-value-field="burst"
          min="1"
          placeholder="3"
          title="Maximum number of events allowed in the time window"
        />
        <label class="label">
          <span class="label-text-alt" style="color: var(--text-secondary)">
            Allow up to N events in the window
          </span>
        </label>
      </div>
    </div>
    """
  end
end
