defmodule NotifyGate.Events.Rule do
  @moduledoc """
  Rule resource implementing Condition → Action pattern.

  Scope: tenant/project/module hierarchy
  Match: filter conditions (level, tags, event_key, etc.)
  Schedule: silence windows and active hours
  Actions: ordered list of actions (throttle, mute, route, escalate, transform)
  """
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Events,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "rules"
    repo NotifyGate.Repo
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      accept [
        :workspace_id,
        :name,
        :is_enabled,
        :priority,
        :scope,
        :match,
        :schedule,
        :actions,
        :stop_on_match
      ]
    end

    update :update do
      accept [
        :name,
        :is_enabled,
        :priority,
        :scope,
        :match,
        :schedule,
        :actions,
        :stop_on_match
      ]
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if expr(workspace_id == ^actor(:current_workspace_id))
    end

    policy action_type([:create, :update, :destroy]) do
      authorize_if expr(
                     workspace_id == ^actor(:current_workspace_id) and
                       ^actor(:current_workspace_role) in [:owner, :admin, :editor]
                   )
    end
  end

  multitenancy do
    strategy :attribute
    attribute :workspace_id
  end

  attributes do
    uuid_primary_key :id

    attribute :workspace_id, :uuid do
      allow_nil? false
      public? true
    end

    attribute :name, :string do
      allow_nil? false
      public? true
    end

    attribute :is_enabled, :boolean do
      allow_nil? false
      default true
      public? true
    end

    attribute :priority, :integer do
      allow_nil? false
      default 100
      public? true
      description "Lower number = higher priority (1 is highest)"
    end

    # Scope defines hierarchy: tenant -> project -> module
    attribute :scope, :map do
      allow_nil? false
      default %{}
      public? true

      description ~s"""
      {
        "tenant_id": "optional",
        "project": "optional",
        "module": "optional"
      }
      """
    end

    # Match conditions
    attribute :match, :map do
      allow_nil? false
      default %{}
      public? true

      description ~s"""
      {
        "level": ["warn", "error"],
        "tags_any": ["plutu"],
        "tags_all": ["payment"],
        "event_type": ["payment.charge_failed"],
        "dedup_key_prefix": ["order:"],
        "title_regex": "支付失败|charge failed",
        "metadata_match": {"gateway": "plutu"},
        "environment": ["prod"]
      }
      Note: "event_key" is deprecated, use "event_type" instead
      """
    end

    # Schedule for silence windows and active hours
    attribute :schedule, :map do
      default %{}
      public? true

      description ~s"""
      {
        "active": true,
        "timezone": "UTC",
        "silence_windows": [
          {"cron": "0 0 * * SUN", "duration_minutes": 180},
          {"range": ["2025-11-10T09:00:00Z", "2025-11-10T11:00:00Z"]}
        ],
        "only_when": {"hours": [8,9,10,11,12,13,14,15,16,17]}
      }
      """
    end

    # Ordered list of actions to execute
    attribute :actions, {:array, :map} do
      allow_nil? false
      default []
      public? true

      description ~s"""
      [
        {"type": "throttle", "key": "event_type", "window_seconds": 300, "burst": 3},
        {"type": "mute", "reason": "maintenance window"},
        {"type": "route", "channels": [...]},
        {"type": "escalate", "after_seconds": 900, "to": [...]},
        {"type": "transform", "set_level": "critical", "add_tags": ["hotpath"]}
      ]
      Throttle keys: event_type, project, module, environment, level, dedup_key, fingerprint
      Note: Legacy "event_key" is deprecated, use "event_type"
      """
    end

    attribute :stop_on_match, :boolean do
      allow_nil? false
      default false
      public? true
      description "Stop processing other rules after this one matches"
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :workspace, NotifyGate.Workspaces.Workspace
  end
end
