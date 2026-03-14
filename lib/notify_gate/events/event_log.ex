defmodule NotifyGate.Events.EventLog do
  @moduledoc """
  EventLog resource for tracking processing errors and important system events.
  This is separate from Event which represents incoming notifications.
  """
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Events,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "event_logs"
    repo NotifyGate.Repo

    references do
      reference :event, on_delete: :delete
    end
  end

  actions do
    defaults [:read]

    create :create do
      accept [
        :workspace_id,
        :project_id,
        :module_id,
        :rule_id,
        :level,
        :title,
        :alert_content,
        :tags,
        :fingerprint,
        :payload,
        :status,
        :error_code,
        :retry_count,
        :occurred_at
      ]

      argument :event_id, :uuid do
        allow_nil? true
      end

      change manage_relationship(:event_id, :event, type: :append)

      change fn changeset, _context ->
        # Set occurred_at if not provided
        occurred_at = Ash.Changeset.get_attribute(changeset, :occurred_at) || DateTime.utc_now()

        # Generate fingerprint if not provided
        fingerprint =
          Ash.Changeset.get_attribute(changeset, :fingerprint) ||
            generate_fingerprint(changeset)

        changeset
        |> Ash.Changeset.change_attribute(:occurred_at, occurred_at)
        |> Ash.Changeset.change_attribute(:fingerprint, fingerprint)
      end
    end

    update :update_status do
      accept [:status, :retry_count, :error_code]
    end
  end

  policies do
    policy action_type([:read, :create, :update]) do
      authorize_if expr(workspace_id == ^actor(:current_workspace_id))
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

    attribute :module_id, :uuid do
      public? true
    end

    attribute :rule_id, :uuid do
      public? true
    end

    attribute :level, :string do
      public? true
    end

    attribute :title, :string do
      allow_nil? false
      public? true
      constraints max_length: 500
    end

    attribute :alert_content, :string do
      allow_nil? false
      public? true
      constraints max_length: 8192
    end

    attribute :tags, {:array, :string} do
      default []
      public? true
    end

    attribute :fingerprint, :string do
      allow_nil? false
      constraints max_length: 64
    end

    attribute :payload, :map do
      default %{}
      public? true
    end

    attribute :status, :string do
      allow_nil? false
      default "enqueued"
      public? true
      constraints max_length: 32
    end

    attribute :error_code, :string do
      public? true
      constraints max_length: 64
    end

    attribute :retry_count, :integer do
      allow_nil? false
      default 0
      public? true
    end

    attribute :occurred_at, :utc_datetime do
      allow_nil? false
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :workspace, NotifyGate.Workspaces.Workspace
    belongs_to :project, NotifyGate.Events.Project
    belongs_to :module, NotifyGate.Events.Module
    belongs_to :rule, NotifyGate.Events.Rule

    belongs_to :event, NotifyGate.Events.Event do
      attribute_type :uuid
      public? true
    end
  end

  defp generate_fingerprint(changeset) do
    workspace_id = Ash.Changeset.get_attribute(changeset, :workspace_id)
    title = Ash.Changeset.get_attribute(changeset, :title)
    error_code = Ash.Changeset.get_attribute(changeset, :error_code)
    event_id = Ash.Changeset.get_argument(changeset, :event_id)

    :crypto.hash(
      :sha256,
      "#{workspace_id}|#{title}|#{error_code}|#{event_id}|#{System.system_time(:millisecond)}"
    )
    |> Base.encode16(case: :lower)
  end
end
