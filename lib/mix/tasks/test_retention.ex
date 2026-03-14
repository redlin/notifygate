defmodule Mix.Tasks.TestRetention do
  @moduledoc """
  Test the event retention worker and view telemetry output.

  Usage:
    mix test_retention
  """
  use Mix.Task

  @shortdoc "Manually trigger event retention worker to test and view telemetry"

  def run(_args) do
    Mix.Task.run("app.start")

    IO.puts("\n🔧 Running Event Retention Worker...\n")

    NotifyGate.Workers.EventRetentionWorker.perform(%Oban.Job{})

    IO.puts("\n✅ Event retention worker completed successfully!")
    IO.puts("📊 Check the logs above for telemetry data\n")
  end
end
