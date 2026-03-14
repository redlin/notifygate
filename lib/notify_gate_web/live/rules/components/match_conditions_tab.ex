defmodule NotifyGateWeb.RulesLive.Components.MatchConditionsTab do
  @moduledoc """
  Component for the Match Conditions tab in the rule form
  """
  use NotifyGateWeb, :html

  attr :form, :any, required: true
  attr :visible, :boolean, default: true
  attr :errors, :map, default: %{}

  def match_conditions_tab(assigns) do
    ~H"""
    <div style={if !@visible, do: "display: none"}>
      <div class="card rounded-xl" style="background-color: var(--secondary)">
        <div class="card-body">
          <h3 class="card-title text-lg" style="color: var(--text-primary)">
            Match Conditions
          </h3>
          <p class="text-sm mb-4" style="color: var(--text-secondary)">
            Events must match ALL specified conditions. Leave empty to match all.
          </p>

          <div class="grid grid-cols-2 gap-4">
            <div class="form-control">
              <label class="label">
                <span class="label-text" style="color: var(--text-secondary)">
                  Level (comma-separated)
                </span>
              </label>
              <.input
                field={@form[:match_levels]}
                type="text"
                placeholder="e.g., warn, error, critical"
              />
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text" style="color: var(--text-secondary)">
                  Environment (comma-separated)
                </span>
              </label>
              <.input
                field={@form[:match_environment]}
                type="text"
                placeholder="e.g., prod, staging"
              />
            </div>
          </div>

          <div class="grid grid-cols-2 gap-4">
            <div class="form-control">
              <label class="label">
                <span class="label-text" style="color: var(--text-secondary)">
                  Tags Any (match at least one)
                </span>
              </label>
              <.input
                field={@form[:match_tags_any]}
                type="text"
                placeholder="e.g., plutu, checkout, payment"
              />
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text" style="color: var(--text-secondary)">
                  Tags All (match all)
                </span>
              </label>
              <.input
                field={@form[:match_tags_all]}
                type="text"
                placeholder="e.g., critical, payment"
              />
            </div>
          </div>

          <div class="grid grid-cols-2 gap-4">
            <div class="form-control">
              <label class="label">
                <span class="label-text" style="color: var(--text-secondary)">
                  Event Type (comma-separated)
                </span>
              </label>
              <.input
                field={@form[:match_event_type]}
                type="text"
                placeholder="e.g., payment.charge_failed, order.timeout"
              />
              <label class="label">
                <span class="label-text-alt" style="color: var(--text-secondary)">
                  Matches the 'type' field in events
                </span>
              </label>
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text" style="color: var(--text-secondary)">
                  Dedup Key Prefix (comma-separated)
                </span>
              </label>
              <.input
                field={@form[:match_dedup_prefix]}
                type="text"
                placeholder="e.g., order:, user:"
              />
            </div>
          </div>

          <div class="grid grid-cols-2 gap-4">
            <div class="form-control">
              <label class="label">
                <span class="label-text" style="color: var(--text-secondary)">
                  Title Regex
                </span>
              </label>
              <.input
                field={@form[:match_title_regex]}
                type="text"
                placeholder="e.g., payment.*failed|charge.*error"
              />
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text" style="color: var(--text-secondary)">
                  Metadata Match (key=value; semicolon-separated)
                </span>
              </label>
              <.input
                field={@form[:match_metadata]}
                type="text"
                placeholder="e.g., gateway=plutu; country=LY"
              />
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
