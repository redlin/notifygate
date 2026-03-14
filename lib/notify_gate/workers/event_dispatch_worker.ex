defmodule NotifyGate.Workers.EventDispatchWorker do
  use Oban.Worker, queue: :default, max_attempts: 5

  require Logger
  require Ash.Query

  alias NotifyGate.Events
  alias NotifyGate.Events.EventLog
  alias NotifyGate.Rules.Engine

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"event_id" => event_id, "workspace_id" => workspace_id}}) do
    Logger.info(
      "🔥 EventDispatchWorker started - event_id: #{event_id}, workspace_id: #{workspace_id}"
    )

    # Set tenant and service actor
    actor = %{
      id: :system,
      current_workspace_id: workspace_id,
      current_workspace_role: :admin
    }

    do_perform(event_id, workspace_id, actor)
  rescue
    e in [ArgumentError, RuntimeError, FunctionClauseError] ->
      stacktrace = __STACKTRACE__

      Logger.error(
        "EventDispatchWorker error: #{Exception.message(e)}\n#{Exception.format_stacktrace(stacktrace)}"
      )

      log_error(
        workspace_id,
        nil,
        "worker_exception",
        "EventDispatchWorker crashed: #{Exception.message(e)}",
        %{
          event_id: event_id,
          exception: Exception.message(e),
          stacktrace: Exception.format_stacktrace(stacktrace)
        }
      )

      {:error, e}

    e ->
      stacktrace = __STACKTRACE__

      Logger.error(
        "EventDispatchWorker error: #{inspect(e)}\n#{Exception.format_stacktrace(stacktrace)}"
      )

      log_error(
        workspace_id,
        nil,
        "worker_exception",
        "EventDispatchWorker crashed: #{inspect(e)}",
        %{
          event_id: event_id,
          exception: inspect(e),
          stacktrace: Exception.format_stacktrace(stacktrace)
        }
      )

      {:error, e}
  end

  defp do_perform(event_id, workspace_id, actor) do
    # Load event
    Logger.debug("Loading event from database...")

    event =
      Events.Event
      |> Ash.Query.filter(id == ^event_id)
      |> Ash.Query.set_tenant(workspace_id)
      |> Ash.read_one!(actor: actor)

    if is_nil(event) do
      Logger.error("Event not found: #{event_id}")

      log_error(workspace_id, actor, "event_not_found", "Event not found: #{event_id}", %{
        event_id: event_id
      })

      {:error, :event_not_found}
    else
      Logger.info("Event loaded: #{event.title} (level: #{event.level})")

      # Process event through rule engine
      Logger.info("Processing event through rule engine...")
      {:ok, updated_event} = Engine.handle_event(event)

      Logger.info(
        "Rule engine completed - matched_rules: #{inspect(updated_event.routing_decision.matched_rules)}"
      )

      # Update event with routing decision and destination results
      event
      |> Ash.Changeset.for_update(
        :update,
        %{
          routing_decision: updated_event.routing_decision,
          destination_results: updated_event.destination_results,
          status: if(updated_event.routing_decision.muted, do: :silenced, else: :open)
        },
        actor: actor
      )
      |> Ash.update!()

      :ok
    end
  end

  defp log_error(workspace_id, actor, error_code, title, payload) do
    try do
      EventLog
      |> Ash.Changeset.for_create(
        :create,
        %{
          workspace_id: workspace_id,
          level: "error",
          title: title,
          alert_content: Jason.encode!(payload),
          error_code: error_code,
          payload: payload,
          status: "failed",
          occurred_at: DateTime.utc_now()
        },
        actor: actor
      )
      |> Ash.create!(tenant: workspace_id, authorize?: false)
    rescue
      e ->
        Logger.error("Failed to log error to event_logs: #{inspect(e)}")
    end
  end
end
