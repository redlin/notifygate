defmodule NotifyGate.Workspaces.Membership do
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Workspaces,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "workspace_memberships"
    repo NotifyGate.Repo
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      accept [:workspace_id, :user_id, :role]
    end

    update :update do
      accept [:role]
    end
  end

  policies do
    # Can read if in same workspace
    policy action_type(:read) do
      authorize_if expr(workspace_id == ^actor(:current_workspace_id))
    end

    # Can create/update/destroy if owner or admin in the workspace
    policy action_type([:create, :update, :destroy]) do
      authorize_if expr(
                     exists(
                       workspace.memberships,
                       user_id == ^actor(:id) and role in [:owner, :admin]
                     )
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

    attribute :user_id, :uuid do
      allow_nil? false
      public? true
    end

    attribute :role, :atom do
      allow_nil? false
      constraints one_of: [:owner, :admin, :editor, :viewer]
      default :viewer
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :workspace, NotifyGate.Workspaces.Workspace
    belongs_to :user, NotifyGate.Accounts.User
  end

  identities do
    identity :unique_workspace_user, [:workspace_id, :user_id]
  end
end
