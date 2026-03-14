defmodule NotifyGate.Telemetry do
  @moduledoc """
  Telemetry event handlers for NotifyGate application.
  """

  require Logger
  alias NotifyGate.Activity.ActivityLogger

  def setup do
    events = [
      [:notify_gate, :event_retention, :cleanup],
      [:notify_gate, :event_retention, :error]
    ]

    :telemetry.attach_many(
      "notify-gate-telemetry-handler",
      events,
      &handle_event/4,
      nil
    )
  end

  def handle_event([:notify_gate, :event_retention, :cleanup], measurements, metadata, _config) do
    Logger.info("""
    [Telemetry] Event Retention Cleanup Completed
    - Events deleted: #{measurements.events_deleted}
    - Workspaces processed: #{measurements.workspaces_processed}
    - Timestamp: #{metadata.timestamp}
    """)

    # Persist system-level retention cleanup summary to activity logs
    ActivityLogger.log_system(
      action: "retention.cleanup.summary",
      resource_type: "event",
      metadata: %{
        events_deleted: measurements.events_deleted,
        workspaces_processed: measurements.workspaces_processed
      },
      status: :success,
      occurred_at: metadata.timestamp
    )
  end

  def handle_event([:notify_gate, :event_retention, :error], measurements, metadata, _config) do
    Logger.error("""
    [Telemetry] Event Retention Error
    - Workspace ID: #{metadata.workspace_id}
    - Error: #{metadata.error}
    - Duration: #{measurements.duration_ms}ms
    - Timestamp: #{metadata.timestamp}
    """)

    # Persist system-level error to activity logs
    ActivityLogger.log_system(
      action: "retention.cleanup.error",
      resource_type: "event",
      metadata: %{
        workspace_id: metadata.workspace_id,
        error: metadata.error,
        duration_ms: measurements.duration_ms
      },
      status: :failed,
      occurred_at: metadata.timestamp
    )
  end

  # Uncomment and configure based on your monitoring service
  # defp send_to_datadog(measurements) do
  #   # Use dogstatsd or datadog API
  #   # DogStatsd.gauge("notify_gate.retention.events_deleted", measurements.events_deleted)
  #   # DogStatsd.gauge("notify_gate.retention.workspaces_processed", measurements.workspaces_processed)
  # end
end
