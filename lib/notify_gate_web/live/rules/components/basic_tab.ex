defmodule NotifyGateWeb.RulesLive.Components.BasicTab do
  @moduledoc """
  Component for the Basic tab in the rule form
  """
  use NotifyGateWeb, :html

  attr :form, :any, required: true
  attr :visible, :boolean, default: true
  attr :errors, :map, default: %{}

  def basic_tab(assigns) do
    ~H"""
    <div style={if !@visible, do: "display: none"}>
      <div class="card rounded-xl" style="background-color: var(--secondary)">
        <div class="card-body">
          <div class="flex justify-between items-start mb-4">
            <h3 class="card-title text-lg" style="color: var(--text-primary)">
              Basic Information
            </h3>
            <div class="flex items-center gap-2">
              <span class="text-sm font-medium" style="color: var(--text-secondary)">Enabled</span>
              <input
                type="checkbox"
                name="is_enabled"
                value="true"
                class="toggle toggle-success toggle-sm"
                checked={@form[:is_enabled].value == true || @form[:is_enabled].value == "true"}
              />
            </div>
          </div>

          <div class="space-y-4">
            <div class="form-control">
              <label class="label">
                <span class="label-text font-medium" style="color: var(--text-secondary)">
                  Rule Name <span class="text-error">*</span>
                </span>
              </label>
              <input
                type="text"
                name="name"
                value={@form[:name].value}
                placeholder="e.g., Prod/Payments Error → Feishu+Slack"
                class={[
                  "input input-bordered w-full",
                  @errors[:name] && "input-error"
                ]}
              />
              <%= if @errors[:name] do %>
                <label class="label">
                  <span class="label-text-alt text-error">{@errors[:name]}</span>
                </label>
              <% end %>
            </div>

            <div class="divider my-2"></div>

            <div class="form-control">
              <label class="label cursor-pointer justify-start gap-3 py-2">
                <input
                  type="checkbox"
                  name="stop_on_match"
                  value="true"
                  class="checkbox checkbox-success checkbox-sm"
                  checked={
                    @form[:stop_on_match].value == true || @form[:stop_on_match].value == "true"
                  }
                />
                <div class="flex flex-col">
                  <span class="label-text font-medium" style="color: var(--text-secondary)">
                    Stop on Match
                  </span>
                  <span class="text-xs mt-0.5" style="color: var(--text-tertiary)">
                    Stop processing additional rules if this rule matches
                  </span>
                </div>
              </label>
            </div>
          </div>
        </div>
      </div>

      <div class="card rounded-xl mt-4" style="background-color: var(--secondary)">
        <div class="card-body">
          <h3 class="card-title text-lg mb-4" style="color: var(--text-primary)">Scope</h3>

          <p class="text-sm mb-4" style="color: var(--text-tertiary)">
            Define the scope of events this rule will apply to. Leave fields empty to match all.
          </p>

          <div class="grid grid-cols-2 gap-4">
            <div class="form-control">
              <label class="label">
                <span class="label-text font-medium" style="color: var(--text-secondary)">
                  Project
                </span>
                <span class="label-text-alt" style="color: var(--text-tertiary)">
                  Optional
                </span>
              </label>
              <.input
                field={@form[:scope_project]}
                type="text"
                placeholder="e.g., handmall, inventory"
              />
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text font-medium" style="color: var(--text-secondary)">
                  Module
                </span>
                <span class="label-text-alt" style="color: var(--text-tertiary)">
                  Optional
                </span>
              </label>
              <.input
                field={@form[:scope_module]}
                type="text"
                placeholder="e.g., payments, checkout"
              />
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
