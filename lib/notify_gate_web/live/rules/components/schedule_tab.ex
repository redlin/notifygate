defmodule NotifyGateWeb.RulesLive.Components.ScheduleTab do
  @moduledoc """
  Component for the Schedule tab in the rule form
  """
  use NotifyGateWeb, :html

  attr :form, :any, required: true
  attr :visible, :boolean, default: true
  attr :errors, :map, default: %{}

  # Common timezones list - format: {label, value} where value is IANA identifier
  @timezones [
    {"UTC", "UTC"},
    {"America/New_York (EST/EDT)", "America/New_York"},
    {"America/Chicago (CST/CDT)", "America/Chicago"},
    {"America/Denver (MST/MDT)", "America/Denver"},
    {"America/Los_Angeles (PST/PDT)", "America/Los_Angeles"},
    {"Europe/London (GMT/BST)", "Europe/London"},
    {"Europe/Paris (CET/CEST)", "Europe/Paris"},
    {"Europe/Berlin (CET/CEST)", "Europe/Berlin"},
    {"Asia/Dubai (GST)", "Asia/Dubai"},
    {"Asia/Shanghai (CST)", "Asia/Shanghai"},
    {"Asia/Tokyo (JST)", "Asia/Tokyo"},
    {"Asia/Singapore (SGT)", "Asia/Singapore"},
    {"Australia/Sydney (AEST/AEDT)", "Australia/Sydney"}
  ]

  def schedule_tab(assigns) do
    assigns = assign(assigns, :timezones, @timezones)

    ~H"""
    <div style={if !@visible, do: "display: none"}>
      <div class="card rounded-xl" style="background-color: var(--secondary)">
        <div class="card-body">
          <h3 class="card-title text-lg" style="color: var(--text-primary)">Schedule</h3>
          <p class="text-sm mb-4" style="color: var(--text-secondary)">
            Configure when this rule is active
          </p>

          <div class="grid grid-cols-2 gap-4">
            <div class="form-control">
              <label class="label">
                <span class="label-text" style="color: var(--text-secondary)">
                  Timezone
                </span>
              </label>
              <.input
                field={@form[:schedule_timezone]}
                type="select"
                options={@timezones}
              />
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text" style="color: var(--text-secondary)">
                  Active Time Range (24-hour format)
                </span>
              </label>
              <.input
                field={@form[:schedule_time_range]}
                type="text"
                placeholder="e.g., 09:00-17:00"
              />
              <%= if @errors[:schedule_time_range] do %>
                <label class="label">
                  <span class="label-text-alt text-error">
                    {@errors[:schedule_time_range]}
                  </span>
                </label>
              <% else %>
                <label class="label">
                  <span class="label-text-alt" style="color: var(--text-secondary)">
                    Format: HH:MM-HH:MM (leave empty for 24/7)
                  </span>
                </label>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
