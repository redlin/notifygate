defmodule NotifyGate.Events.EventTemplate do
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Events,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "event_templates"
    repo NotifyGate.Repo
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      accept [:workspace_id, :name, :format, :template, :max_length]
    end

    update :update do
      accept [:name, :format, :template, :max_length]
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

    attribute :format, :atom do
      allow_nil? false
      constraints one_of: [:text, :markdown, :html]
      public? true
    end

    attribute :template, :string do
      allow_nil? false
      public? true
    end

    attribute :max_length, :integer do
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :workspace, NotifyGate.Workspaces.Workspace
  end
end
