defmodule NotifyGate.Events.Template do
  @moduledoc """
  Template resource for message rendering.
  Supports Mustache/Handlebars-style templates.
  """
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Events,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "templates"
    repo NotifyGate.Repo
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      accept [:workspace_id, :template_id, :kind, :body, :subject]
    end

    update :update do
      accept [:body, :subject]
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

    attribute :template_id, :string do
      allow_nil? false
      public? true
      description "Unique template identifier (e.g., 'tpl_incident', 'tpl_short')"
    end

    attribute :kind, :atom do
      allow_nil? false
      constraints one_of: [:feishu, :slack, :discord, :email, :push, :generic]
      public? true
    end

    attribute :body, :string do
      allow_nil? false
      public? true

      description ~s"""
      Template body with variables:
      {{title}}, {{content}}, {{level}}, {{project}}, {{module}},
      {{tags}}, {{links.0.href}}, {{metadata.sku}}, {{count}}
      """
    end

    attribute :subject, :string do
      public? true
      description "Subject line (email only)"
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :workspace, NotifyGate.Workspaces.Workspace
  end

  identities do
    identity :unique_template_id, [:workspace_id, :template_id]
  end
end
