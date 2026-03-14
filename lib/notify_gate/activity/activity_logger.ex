defmodule NotifyGate.Activity.ActivityLogger do
  @moduledoc """
  Helper module for logging activities across the application.

  Provides convenient functions for logging various types of activities:
  - System operations (retention, billing, etc.)
  - User actions (login, changes, etc.)
  - API activity
  - Security events
  """

  alias NotifyGate.Activity.ActivityLog

  @doc """
  Log a system operation (worker, background job, etc.)

  ## Examples

      ActivityLogger.log_system(
        action: "retention.cleanup",
        metadata: %{events_deleted: 100, workspaces_processed: 5},
        duration_ms: 1234
      )
  """
  def log_system(opts) do
    create_log(
      Keyword.merge(opts,
        actor_type: :system,
        actor_id: nil
      )
    )
  end

  @doc """
  Log a user action

  ## Examples

      ActivityLogger.log_user(
        workspace_id: workspace_id,
        actor_id: user_id,
        action: "subscription.upgraded",
        metadata: %{from: "hobby", to: "pro"}
      )
  """
  def log_user(opts) do
    create_log(Keyword.merge(opts, actor_type: :user))
  end

  @doc """
  Log an API action

  ## Examples

      ActivityLogger.log_api(
        workspace_id: workspace_id,
        actor_id: api_key_id,
        action: "event.created",
        resource_type: "event",
        resource_id: event_id,
        ip_address: "192.168.1.1"
      )
  """
  def log_api(opts) do
    create_log(Keyword.merge(opts, actor_type: :api))
  end

  @doc """
  Log a worker action

  ## Examples

      ActivityLogger.log_worker(
        workspace_id: workspace_id,
        action: "retention.cleanup",
        metadata: %{events_deleted: 50},
        duration_ms: 500
      )
  """
  def log_worker(opts) do
    create_log(Keyword.merge(opts, actor_type: :worker))
  end

  @doc """
  Generic log creation function
  """
  def create_log(opts) do
    attrs = %{
      workspace_id: Keyword.get(opts, :workspace_id),
      actor_type: Keyword.fetch!(opts, :actor_type),
      actor_id: Keyword.get(opts, :actor_id),
      action: Keyword.fetch!(opts, :action),
      resource_type: Keyword.get(opts, :resource_type),
      resource_id: Keyword.get(opts, :resource_id),
      metadata: Keyword.get(opts, :metadata, %{}),
      status: Keyword.get(opts, :status, :success),
      error_message: Keyword.get(opts, :error_message),
      duration_ms: Keyword.get(opts, :duration_ms),
      ip_address: Keyword.get(opts, :ip_address),
      user_agent: Keyword.get(opts, :user_agent),
      occurred_at: Keyword.get(opts, :occurred_at, DateTime.utc_now())
    }

    ActivityLog
    |> Ash.Changeset.for_create(:create, attrs, authorize?: false)
    |> Ash.create()
  end
end
