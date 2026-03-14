defmodule NotifyGate.Events.InboundWebhook do
  @moduledoc """
  Inbound webhook resource for receiving events from external systems.
  Users can create webhooks with unique URLs to send events to NotifyGate.
  """
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Events,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "inbound_webhooks"
    repo NotifyGate.Repo
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      accept [:workspace_id, :project_id, :name, :metadata]

      change fn changeset, _context ->
        # Generate a random webhook token (URL-safe)
        webhook_token = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
        hashed = Bcrypt.hash_pwd_salt(webhook_token)

        changeset
        |> Ash.Changeset.change_attribute(:hashed_token, hashed)
        |> Ash.Changeset.after_action(fn _changeset, record ->
          # Return the plain webhook token in metadata for the user to save
          {:ok, Ash.Resource.put_metadata(record, :webhook_token, webhook_token)}
        end)
      end
    end

    update :update do
      accept [:name, :metadata, :is_enabled]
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

    attribute :hashed_token, :string do
      allow_nil? false
      sensitive? true
    end

    attribute :metadata, :map do
      allow_nil? false
      default %{}
      public? true
      description "Optional metadata like source, description, tags"
    end

    attribute :is_enabled, :boolean do
      allow_nil? false
      default true
      public? true
    end

    attribute :last_used_at, :utc_datetime
    attribute :request_count, :integer, default: 0

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :workspace, NotifyGate.Workspaces.Workspace
    belongs_to :project, NotifyGate.Events.Project
  end

  calculations do
    calculate :active,
              :boolean,
              expr((is_enabled and is_nil(last_used_at) == false) or is_enabled)
  end
end
