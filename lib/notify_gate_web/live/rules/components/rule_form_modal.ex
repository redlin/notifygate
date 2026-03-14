defmodule NotifyGateWeb.RulesLive.Components.RuleFormModal do
  @moduledoc """
  Component for the rule form modal with tabs
  """
  use NotifyGateWeb, :html

  import NotifyGateWeb.RulesLive.Components.BasicTab
  import NotifyGateWeb.RulesLive.Components.MatchConditionsTab
  import NotifyGateWeb.RulesLive.Components.ActionsTab
  import NotifyGateWeb.RulesLive.Components.ScheduleTab

  attr :show, :boolean, required: true
  attr :form, :any, required: true
  attr :selected_rule, :any, default: nil
  attr :current_step, :integer, required: true
  attr :actions, :list, required: true
  attr :validation_errors, :map, default: %{}
  attr :connectors, :list, default: []
  attr :templates, :list, default: []

  def rule_form_modal(assigns) do
    ~H"""
    <%= if @show do %>
      <div class="fixed inset-0 z-50 flex items-center justify-center overflow-y-auto">
        <div class="absolute inset-0 bg-black/50" phx-click="close_form"></div>
        <div class="relative bg-base-100 rounded-2xl shadow-xl w-full max-w-5xl my-8 max-h-[90vh] overflow-hidden flex flex-col">
          <%!-- Header --%>
          <div
            class="px-6 py-4 border-b flex items-center justify-between"
            style="border-color: var(--border-color)"
          >
            <h2 class="text-2xl font-bold" style="color: var(--text-primary)">
              {if @selected_rule, do: "Edit Rule", else: "New Rule"}
            </h2>
            <button
              type="button"
              class="btn btn-sm btn-ghost"
              phx-click="close_form"
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-6 w-6"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M6 18L18 6M6 6l12 12"
                />
              </svg>
            </button>
          </div>
          <%!-- Step Wizard Content --%>
          <div class="flex-1 overflow-y-auto flex">
            <%!-- Left: Step Indicators --%>
            <div class="w-64 px-6 py-6 border-r" style="border-color: var(--border-color)">
              <ul class="steps steps-vertical w-full">
                <li
                  class={[
                    "step",
                    if(@current_step >= 1, do: "step-success", else: "")
                  ]}
                  phx-click="goto_step"
                  phx-value-step="1"
                >
                  <div class="text-left">
                    <div class="font-semibold">Basic</div>
                    <div class="text-xs opacity-60">Name and scope</div>
                  </div>
                </li>
                <li
                  class={[
                    "step",
                    if(@current_step >= 2, do: "step-success", else: "")
                  ]}
                  phx-click="goto_step"
                  phx-value-step="2"
                >
                  <div class="text-left">
                    <div class="font-semibold">Match Conditions</div>
                    <div class="text-xs opacity-60">Event filters</div>
                  </div>
                </li>
                <li
                  class={[
                    "step",
                    if(@current_step >= 3, do: "step-success", else: "")
                  ]}
                  phx-click="goto_step"
                  phx-value-step="3"
                >
                  <div class="text-left">
                    <div class="font-semibold">Actions</div>
                    <div class="text-xs opacity-60">What to do</div>
                  </div>
                </li>
                <li
                  class={[
                    "step",
                    if(@current_step >= 4, do: "step-success", else: "")
                  ]}
                  phx-click="goto_step"
                  phx-value-step="4"
                >
                  <div class="text-left">
                    <div class="font-semibold">Schedule</div>
                    <div class="text-xs opacity-60">When to run</div>
                  </div>
                </li>
              </ul>
            </div>
            <%!-- Right: Form Content --%>
            <.form
              for={@form}
              id="rule-form"
              phx-submit="save_rule"
              phx-change="update_form"
              class="flex-1 overflow-y-auto p-6 space-y-6"
            >
              <.basic_tab form={@form} visible={@current_step == 1} errors={@validation_errors} />
              <.match_conditions_tab
                form={@form}
                visible={@current_step == 2}
                errors={@validation_errors}
              />
              <.actions_tab
                actions={@actions}
                visible={@current_step == 3}
                errors={@validation_errors}
                connectors={@connectors}
                templates={@templates}
              />
              <.schedule_tab form={@form} visible={@current_step == 4} errors={@validation_errors} />
            </.form>
          </div>
          <%!-- Footer --%>
          <div
            class="px-6 py-4 border-t flex justify-between gap-2"
            style="border-color: var(--border-color)"
          >
            <button
              type="button"
              class="btn btn-ghost"
              phx-click="close_form"
            >
              Cancel
            </button>
            <div class="flex gap-2">
              <%= if @current_step > 1 do %>
                <button
                  type="button"
                  class="btn"
                  phx-click="prev_step"
                >
                  Previous
                </button>
              <% end %>
              <%= if @current_step < 4 do %>
                <button
                  type="button"
                  class="btn btn-success"
                  phx-click="next_step"
                >
                  Next
                </button>
              <% else %>
                <button
                  type="submit"
                  form="rule-form"
                  class="btn btn-success"
                >
                  {if @selected_rule, do: "Update Rule", else: "Create Rule"}
                </button>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    <% end %>
    """
  end
end
