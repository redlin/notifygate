defmodule NotifyGate.Events.ApiKey do
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Events,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "event_api_keys"
    repo NotifyGate.Repo
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      accept [:workspace_id, :project_id, :name, :scopes]

      change fn changeset, _context ->
        # Generate a random API key
        api_key = :crypto.strong_rand_bytes(32) |> Base.encode64(padding: false)
        hashed = Bcrypt.hash_pwd_salt(api_key)

        changeset
        |> Ash.Changeset.change_attribute(:hashed_secret, hashed)
        |> Ash.Changeset.after_action(fn _changeset, record ->
          # Return the plain API key in metadata for the user to save
          {:ok, Ash.Resource.put_metadata(record, :api_key, api_key)}
        end)
      end
    end

    update :update do
      accept [:name, :scopes, :revoked_at]
    end

    update :mark_used do
      accept []
      change set_attribute(:last_used_at, &DateTime.utc_now/0)
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if expr(workspace_id == ^actor(:current_workspace_id))
    end

    policy action_type([:create, :update, :destroy]) do
      authorize_if expr(
                     workspace_id == ^actor(:current_workspace_id) and
                       ^actor(:current_workspace_role) in [:owner, :admin]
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

    attribute :project_id, :uuid do
      public? true
    end

    attribute :name, :string do
      allow_nil? false
      public? true
    end

    attribute :hashed_secret, :string do
      allow_nil? false
      sensitive? true
    end

    attribute :scopes, {:array, :string} do
      allow_nil? false
      default ["events:write"]
      public? true
    end

    attribute :last_used_at, :utc_datetime
    attribute :revoked_at, :utc_datetime

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :workspace, NotifyGate.Workspaces.Workspace
    belongs_to :project, NotifyGate.Events.Project
  end

  calculations do
    calculate :valid, :boolean, expr(is_nil(revoked_at))
  end
end
