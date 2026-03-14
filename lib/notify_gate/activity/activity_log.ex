defmodule NotifyGate.Activity.ActivityLog do
  @moduledoc """
  ActivityLog resource for tracking all system, user, and automated activities.

  This provides a complete audit trail for:
  - System operations (retention cleanup, billing, etc.)
  - User actions (login, settings changes, etc.)
  - API activity
  - Security events
  - Data modifications
  """
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Activity,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "activity_logs"
    repo NotifyGate.Repo
  end

  actions do
    defaults [:read]

    create :create do
      accept [
        :workspace_id,
        :actor_type,
        :actor_id,
        :action,
        :resource_type,
        :resource_id,
        :metadata,
        :status,
        :error_message,
        :duration_ms,
        :ip_address,
        :user_agent,
        :occurred_at
      ]

      change fn changeset, _context ->
        # Set occurred_at if not provided
        occurred_at = Ash.Changeset.get_attribute(changeset, :occurred_at) || DateTime.utc_now()

        changeset
        |> Ash.Changeset.change_attribute(:occurred_at, occurred_at)
      end
    end
  end

  policies do
    # Admins and owners can read all activity logs for their workspace
    policy action_type(:read) do
      authorize_if expr(
                     workspace_id == ^actor(:current_workspace_id) and
                       ^actor(:current_workspace_role) in [:owner, :admin]
                   )
    end

    # System can create activity logs without authorization
    policy action_type(:create) do
      authorize_if actor_attribute_equals(:current_workspace_role, :system)
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    # Context
    attribute :workspace_id, :uuid do
      public? true
      description "Workspace context (null for system-wide activities)"
    end

    # Actor information
    attribute :actor_type, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:user, :system, :worker, :api, :webhook]
      description "Type of actor performing the action"
    end

    attribute :actor_id, :uuid do
      public? true
      description "ID of the actor (user_id, api_key_id, etc.)"
    end

    # Action details
    attribute :action, :string do
      allow_nil? false
      public? true
      constraints max_length: 128
      description "Action performed (e.g., 'retention.cleanup', 'subscription.upgraded')"
    end

    attribute :resource_type, :string do
      public? true
      constraints max_length: 64
      description "Type of resource affected"
    end

    attribute :resource_id, :uuid do
      public? true
      description "ID of affected resource"
    end

    # Additional data
    attribute :metadata, :map do
      default %{}
      public? true
      description "Flexible JSONB field for additional context"
    end

    # Outcome
    attribute :status, :atom do
      allow_nil? false
      default :success
      public? true
      constraints one_of: [:success, :failed, :partial]
      description "Outcome of the action"
    end

    attribute :error_message, :string do
      public? true
      description "Error details if status is failed"
    end

    attribute :duration_ms, :integer do
      public? true
      description "Duration of operation in milliseconds"
    end

    # Request context (for user/API actions)
    attribute :ip_address, :string do
      public? true
      constraints max_length: 45
      description "IP address for user/API actions"
    end

    attribute :user_agent, :string do
      public? true
      constraints max_length: 512
      description "User agent for user/API actions"
    end

    # Timestamps
    attribute :occurred_at, :utc_datetime do
      allow_nil? false
      public? true
      description "When the action occurred"
    end

    create_timestamp :inserted_at
  end

  relationships do
    belongs_to :workspace, NotifyGate.Workspaces.Workspace
  end
end
