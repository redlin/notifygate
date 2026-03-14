defmodule NotifyGateWeb.RulesLive.Components.Actions.MuteForm do
  @moduledoc """
  Form component for mute action configuration
  """
  use NotifyGateWeb, :html

  attr :action, :map, required: true
  attr :index, :integer, required: true

  def mute_form(assigns) do
    ~H"""
    <div
      class="alert mb-4"
      style="background: linear-gradient(135deg, rgba(239, 68, 68, 0.1) 0%, rgba(251, 146, 60, 0.1) 100%); border: 1px solid var(--border-color)"
    >
      <div class="flex items-start gap-3">
        <svg
          xmlns="http://www.w3.org/2000/svg"
          class="h-5 w-5 flex-shrink-0"
          style="color: rgb(239, 68, 68)"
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
        <div class="flex-1">
          <div class="font-semibold text-sm mb-1" style="color: var(--text-primary)">
            Block Events From Being Sent
          </div>
          <div class="text-xs leading-relaxed" style="color: var(--text-secondary)">
            Completely blocks matching events from being processed or routed. Useful during maintenance windows or to silence known issues temporarily.
          </div>
        </div>
      </div>
    </div>
    <div class="form-control">
      <label class="label">
        <span class="label-text" style="color: var(--text-secondary)">
          Reason
        </span>
      </label>
      <input
        type="text"
        class="input input-bordered"
        value={@action["reason"] || ""}
        placeholder="e.g., Maintenance window"
        phx-blur="update_action_field"
        phx-value-index={@index}
        phx-value-field="reason"
      />
    </div>
    """
  end
end
