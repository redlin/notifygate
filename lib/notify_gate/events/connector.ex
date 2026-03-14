defmodule NotifyGate.Events.Connector do
  @moduledoc """
  Connector resource for channel configurations.
  Supports feishu, slack, discord, email, push, webhook, teams, telegram.
  """
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Events,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "connectors"
    repo NotifyGate.Repo
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      accept [:workspace_id, :kind, :name, :config, :scope, :is_enabled]
    end

    update :update do
      accept [:name, :config, :scope, :is_enabled]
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

    attribute :kind, :atom do
      allow_nil? false
      constraints one_of: [:feishu, :slack, :discord, :email, :push, :webhook, :teams, :telegram]
      public? true
    end

    attribute :name, :string do
      allow_nil? false
      public? true
    end

    attribute :config, :map do
      allow_nil? false
      default %{}
      public? true

      description ~s"""
      Kind-specific configuration:
      - feishu: {"app_id": "...", "app_secret": "...", "default_chat_id": "ou_123"}
      - slack: {"bot_token": "xoxb-...", "default_channel": "C123"}
      - discord: {"webhook_url": "https://..."}
      - email: {"smtp_host": "...", "user": "...", "from": "alert@x.com"}
      - push: {"provider": "fcm", "server_key": "...", "topic_prefix": "..."}
      - webhook: {"url": "https://...", "headers": {...}}
      - teams: {"webhook_url": "https://prod-XX.westus.logic.azure.com:443/workflows/..."}
      - telegram: {"bot_token": "123456:ABC-DEF...", "chat_id": "-1001234567890"}
      """
    end

    attribute :scope, :map do
      allow_nil? false
      default %{}
      public? true
      description "Scope this connector to specific project/module"
    end

    attribute :is_enabled, :boolean do
      allow_nil? false
      default true
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :workspace, NotifyGate.Workspaces.Workspace
  end
end
