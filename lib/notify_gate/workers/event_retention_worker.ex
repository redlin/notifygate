defmodule NotifyGate.Workers.EventRetentionWorker do
  @moduledoc """
  Daily Oban worker for event retention enforcement.

  Runs daily at 02:00 UTC to delete events older than the configured
  retention period. Processes deletions in batches to avoid database overload.
  """
  use Oban.Worker, queue: :default, max_attempts: 3

  require Logger
  import Ecto.Query

  alias NotifyGate.Repo
  alias NotifyGate.Activity.ActivityLogger
  alias NotifyGate.Events.Event

  # Default retention: 90 days. Override with RETENTION_DAYS env var.
  @default_retention_days 90
  @batch_size 1000
  @sleep_between_batches 100

  @impl Oban.Worker
  def perform(%Oban.Job{}) do
    Logger.info("Starting event retention cleanup...")

    workspace_ids = list_workspace_ids()
    Logger.info("Processing retention for #{length(workspace_ids)} workspaces")

    total_deleted =
      Enum.reduce(workspace_ids, 0, fn workspace_id, acc ->
        acc + process_workspace_retention(workspace_id)
      end)

    emit_telemetry_event(total_deleted, length(workspace_ids))
    Logger.info("Event retention cleanup completed. Total events deleted: #{total_deleted}")
    :ok
  end

  defp list_workspace_ids do
    Repo.all(from(w in NotifyGate.Workspaces.Workspace, select: w.id))
  rescue
    error ->
      Logger.error("Failed to list workspaces: #{inspect(error)}")
      []
  end

  defp retention_days do
    case System.get_env("RETENTION_DAYS") do
      nil -> @default_retention_days
      val -> String.to_integer(val)
    end
  end

  defp process_workspace_retention(workspace_id) do
    start_time = System.monotonic_time(:millisecond)
    days = retention_days()
    cutoff_datetime = DateTime.add(DateTime.utc_now(), -days, :day)

    Logger.info(
      "Processing retention for workspace #{workspace_id}: #{days} days (cutoff: #{cutoff_datetime})"
    )

    deleted_count = delete_expired_events(workspace_id, cutoff_datetime)
    duration_ms = System.monotonic_time(:millisecond) - start_time
    Logger.info("Deleted #{deleted_count} events for workspace #{workspace_id}")

    if deleted_count > 0 do
      ActivityLogger.log_worker(
        workspace_id: workspace_id,
        action: "retention.cleanup",
        resource_type: "event",
        metadata: %{
          events_deleted: deleted_count,
          retention_days: days,
          cutoff_datetime: cutoff_datetime
        },
        status: :success,
        duration_ms: duration_ms
      )
    end

    deleted_count
  end

  defp delete_expired_events(workspace_id, cutoff_datetime) do
    delete_in_batches(workspace_id, cutoff_datetime, 0)
  end

  defp delete_in_batches(workspace_id, cutoff_datetime, total_deleted) do
    event_ids =
      from(e in Event,
        where: e.workspace_id == ^workspace_id and e.inserted_at < ^cutoff_datetime,
        select: e.id,
        limit: ^@batch_size
      )
      |> Repo.all()

    case event_ids do
      [] ->
        total_deleted

      ids ->
        {events_deleted, _} =
          from(e in Event, where: e.id in ^ids)
          |> Repo.delete_all()

        Logger.debug("Batch deleted #{events_deleted} events for workspace #{workspace_id}")
        Process.sleep(@sleep_between_batches)
        delete_in_batches(workspace_id, cutoff_datetime, total_deleted + events_deleted)
    end
  end

  defp emit_telemetry_event(total_deleted, workspaces_processed) do
    :telemetry.execute(
      [:notify_gate, :event_retention, :cleanup],
      %{events_deleted: total_deleted, workspaces_processed: workspaces_processed},
      %{timestamp: DateTime.utc_now()}
    )
  end
end
