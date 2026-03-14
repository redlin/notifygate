defmodule NotifyGate.Workspaces.Workspace do
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Workspaces,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "workspaces"
    repo NotifyGate.Repo
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      accept [:name, :slug, :type]
    end

    update :update do
      accept [:name, :slug, :type]
    end
  end

  policies do
    # Members can read the workspace
    policy action_type(:read) do
      authorize_if relates_to_actor_via(:users)
    end

    # Only owner/admin can update or destroy
    policy action_type([:update, :destroy]) do
      authorize_if expr(exists(memberships, user_id == ^actor(:id) and role in [:owner, :admin]))
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
    end

    attribute :slug, :ci_string do
      allow_nil? false
      public? true
    end

    attribute :type, :atom do
      allow_nil? false
      constraints one_of: [:personal, :team]
      default :personal
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    has_many :memberships, NotifyGate.Workspaces.Membership

    many_to_many :users, NotifyGate.Accounts.User do
      through NotifyGate.Workspaces.Membership
      source_attribute_on_join_resource :workspace_id
      destination_attribute_on_join_resource :user_id
    end
  end

  identities do
    identity :unique_slug, [:slug]
  end
end
