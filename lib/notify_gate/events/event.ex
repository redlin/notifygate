defmodule NotifyGate.Events.Event do
  @moduledoc """
  Event resource with simplified schema.
  Only title and content are required. All other fields are optional.
  """
  use Ash.Resource,
    otp_app: :notify_gate,
    domain: NotifyGate.Events,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "events"
    repo NotifyGate.Repo
  end

  actions do
    defaults [:read]

    update :update do
      accept [:routing_decision, :destination_results, :status, :count]
    end

    create :ingest do
      accept [
        :workspace_id,
        :title,
        :content,
        :level,
        :project,
        :module,
        :tags,
        :environment,
        :type,
        :source,
        :occurred_at,
        :dedup_key,
        :correlation_id,
        :trace_id,
        :span_id,
        :priority,
        :links,
        :metadata
      ]

      change fn changeset, _context ->
        workspace_id = Ash.Changeset.get_attribute(changeset, :workspace_id)
        dedup_key = Ash.Changeset.get_attribute(changeset, :dedup_key)
        project = Ash.Changeset.get_attribute(changeset, :project)
        mod = Ash.Changeset.get_attribute(changeset, :module)
        title = Ash.Changeset.get_attribute(changeset, :title)
        level = Ash.Changeset.get_attribute(changeset, :level) || :info
        content = Ash.Changeset.get_attribute(changeset, :content)
        tags = Ash.Changeset.get_attribute(changeset, :tags) || []

        # Compute fingerprint for deduplication
        fingerprint =
          if dedup_key do
            :crypto.hash(:sha256, "#{workspace_id}|#{dedup_key}") |> Base.encode16(case: :lower)
          else
            normalized_content = String.trim(content || "")
            sorted_tags = Enum.sort(tags) |> Enum.join(",")

            :crypto.hash(
              :sha256,
              "#{workspace_id}|#{project}|#{mod}|#{title}|#{level}|#{normalized_content}|#{sorted_tags}"
            )
            |> Base.encode16(case: :lower)
          end

        # Set occurred_at if not provided
        occurred_at = Ash.Changeset.get_attribute(changeset, :occurred_at) || DateTime.utc_now()

        changeset
        |> Ash.Changeset.change_attribute(:fingerprint, fingerprint)
        |> Ash.Changeset.change_attribute(:occurred_at, occurred_at)
        |> Ash.Changeset.change_attribute(:received_at, DateTime.utc_now())
        |> Ash.Changeset.change_attribute(:status, :open)
        |> Ash.Changeset.change_attribute(:count, 1)
        |> Ash.Changeset.change_attribute(:version, 1)
      end

      change after_action(fn _changeset, record, _context ->
               # Enqueue Oban job for routing and delivery
               %{event_id: record.id, workspace_id: record.workspace_id}
               |> NotifyGate.Workers.EventDispatchWorker.new()
               |> Oban.insert()

               {:ok, record}
             end)
    end

    update :update_status do
      accept [:status, :count, :routing_decision, :destination_results]
    end

    update :increment_count do
      require_atomic? false

      change fn changeset, _context ->
        current_count = Ash.Changeset.get_attribute(changeset, :count) || 1
        Ash.Changeset.change_attribute(changeset, :count, current_count + 1)
      end
    end
  end

  policies do
    policy action_type([:read, :create]) do
      authorize_if expr(workspace_id == ^actor(:current_workspace_id))
    end

    policy action_type(:update) do
      authorize_if expr(
                     workspace_id == ^actor(:current_workspace_id) and
                       ^actor(:current_workspace_role) in [:owner, :admin, :editor, :system]
                   )
    end
  end

  multitenancy do
    strategy :attribute
    attribute :workspace_id
  end

  attributes do
    uuid_primary_key :id

    # System fields
    attribute :version, :integer do
      allow_nil? false
      default 1
    end

    attribute :workspace_id, :uuid do
      allow_nil? false
      public? true
    end

    # Required fields (client must provide)
    attribute :title, :string do
      allow_nil? false
      public? true
      constraints max_length: 240
    end

    attribute :content, :string do
      allow_nil? false
      public? true
      constraints max_length: 8192
    end

    # Optional categorization fields
    attribute :level, :atom do
      constraints one_of: [:debug, :info, :notice, :warn, :error, :critical, :alert, :emergency]
      default :info
      public? true
    end

    attribute :project, :string do
      public? true
      constraints max_length: 64
    end

    attribute :module, :string do
      public? true
      constraints max_length: 64
    end

    attribute :tags, {:array, :string} do
      default []
      public? true
    end

    attribute :environment, :string do
      public? true
      constraints max_length: 32
    end

    attribute :type, :string do
      public? true
      constraints max_length: 128
    end

    attribute :source, :string do
      public? true
      constraints max_length: 64
    end

    # Timing fields
    attribute :occurred_at, :utc_datetime do
      allow_nil? false
    end

    attribute :received_at, :utc_datetime do
      allow_nil? false
    end

    # Deduplication and tracing
    attribute :dedup_key, :string do
      public? true
      constraints max_length: 256
    end

    attribute :correlation_id, :string do
      public? true
      constraints max_length: 128
    end

    attribute :trace_id, :string do
      public? true
      constraints max_length: 128
    end

    attribute :span_id, :string do
      public? true
      constraints max_length: 64
    end

    attribute :priority, :atom do
      constraints one_of: [:low, :normal, :high]
      default :normal
      public? true
    end

    # Computed/internal fields
    attribute :fingerprint, :string do
      allow_nil? false
    end

    attribute :tenant_id, :string

    attribute :status, :atom do
      allow_nil? false
      constraints one_of: [:open, :acknowledged, :silenced, :resolved]
      default :open
      public? true
    end

    attribute :count, :integer do
      allow_nil? false
      default 1
    end

    # Structured data fields (JSONB)
    attribute :links, {:array, :map} do
      default []
      public? true
    end

    attribute :metadata, :map do
      default %{}
      public? true
    end

    attribute :routing_decision, :map do
      default %{}
    end

    attribute :destination_results, {:array, :map} do
      default []
    end

    attribute :ttl, :integer

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :workspace, NotifyGate.Workspaces.Workspace
  end
end
