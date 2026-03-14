#!/usr/bin/env elixir
#
# Elixir test script for Throttle rule action
#
# This script sends test events to verify the throttle action functionality.
#
# Usage:
#   ./scripts/test_throttle_action.exs [api_key]
#
# Example:
#   ./scripts/test_throttle_action.exs your-api-key-here
#
# Note: Get your API key from the seeds output or dashboard
#

Mix.install([
  {:req, "~> 0.5"}
])

defmodule ThrottleActionTest do
  @moduledoc """
  Test script for the Throttle rule action functionality.

  Tests throttling by various keys:
  - event_type
  - project
  - module
  - environment
  - level
  """

  @api_base_url System.get_env("API_BASE_URL", "http://localhost:4000")

  def run(args \\ []) do
    api_key = Enum.at(args, 0)

    if is_nil(api_key) do
      IO.puts("\n❌ Error: API key required")
      IO.puts("\nUsage: ./scripts/test_throttle_action.exs <api_key>")
      IO.puts("\nExample: ./scripts/test_throttle_action.exs your-api-key")
      IO.puts("\nRun 'mix run priv/repo/seeds.exs' to get your API key")
      System.halt(1)
    end

    IO.puts("\n" <> IO.ANSI.blue() <> "================================================" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.blue() <> "  NotifyGate Throttle Action Test" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.blue() <> "================================================" <> IO.ANSI.reset())
    IO.puts("")

    IO.puts("📍 API Endpoint:   #{@api_base_url}/api/v1/events")
    IO.puts("🔑 API Key:        #{String.slice(api_key, 0..15)}...")
    IO.puts("")

    # Run test scenarios
    test_throttle_by_event_type(api_key)
    # test_throttle_by_project(api_key)
    # test_throttle_by_module(api_key)
    # test_throttle_by_environment(api_key)
    # test_throttle_by_level(api_key)

    IO.puts("\n" <> IO.ANSI.blue() <> "================================================" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.blue() <> "  Test Summary" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.blue() <> "================================================" <> IO.ANSI.reset())
    IO.puts("\nAll throttle test events have been sent!")
    IO.puts("\n" <> IO.ANSI.yellow() <> "Expected Behavior:" <> IO.ANSI.reset())
    IO.puts("- First N events should pass through (based on burst limit)")
    IO.puts("- Subsequent events should be throttled within the time window")
    IO.puts("- Check event logs to verify throttling occurred")
    IO.puts("")
    IO.puts(IO.ANSI.green() <> "Next steps:" <> IO.ANSI.reset())
    IO.puts("1. Check the NotifyGate dashboard for event status")
    IO.puts("2. Verify throttled events in the event logs")
    IO.puts("3. Check that only allowed events were routed to channels")
    IO.puts("")
    IO.puts(IO.ANSI.green() <> "Tip:" <> IO.ANSI.reset() <> " Monitor events in real-time:")
    IO.puts("  - Dashboard: #{@api_base_url}/dashboard/events")
    IO.puts("  - Logs: tail -f log/dev.log")
    IO.puts("")
  end

  defp test_throttle_by_event_type(api_key) do
    IO.puts("\n" <> IO.ANSI.cyan() <> "📝 Test 1: Throttle by event_type" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.cyan() <> "Expected: First 3 events allowed, 4th-6th throttled" <> IO.ANSI.reset())
    IO.puts("")

    # Send 6 events of the same type
    for i <- 1..6 do
      send_event(api_key, %{
        type: "payment.failed",
        title: "Payment Failed - Test #{i}",
        content: "Testing throttle by event_type - Event #{i}/6",
        level: "error",
        project: "test-project",
        module: "payments",
        environment: "production",
        tags: ["throttle-test", "event-type"]
      })

      Process.sleep(500)
    end

    IO.puts(IO.ANSI.yellow() <> "⏳ Waiting 3 seconds before next test..." <> IO.ANSI.reset())
    Process.sleep(3000)
  end

  defp test_throttle_by_project(api_key) do
    IO.puts("\n" <> IO.ANSI.cyan() <> "📝 Test 2: Throttle by project" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.cyan() <> "Expected: Different projects throttled independently" <> IO.ANSI.reset())
    IO.puts("")

    # Project A - send 4 events
    for i <- 1..4 do
      send_event(api_key, %{
        type: "app.error",
        title: "Project A Error #{i}",
        content: "Testing throttle by project - Project A Event #{i}/4",
        level: "error",
        project: "project-a",
        module: "core",
        environment: "production",
        tags: ["throttle-test", "project-a"]
      })

      Process.sleep(500)
    end

    # Project B - should have independent throttle limit
    for i <- 1..4 do
      send_event(api_key, %{
        type: "app.error",
        title: "Project B Error #{i}",
        content: "Testing throttle by project - Project B Event #{i}/4",
        level: "error",
        project: "project-b",
        module: "core",
        environment: "production",
        tags: ["throttle-test", "project-b"]
      })

      Process.sleep(500)
    end

    IO.puts(IO.ANSI.yellow() <> "⏳ Waiting 3 seconds before next test..." <> IO.ANSI.reset())
    Process.sleep(3000)
  end

  defp test_throttle_by_module(api_key) do
    IO.puts("\n" <> IO.ANSI.cyan() <> "📝 Test 3: Throttle by module" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.cyan() <> "Expected: Different modules throttled independently" <> IO.ANSI.reset())
    IO.puts("")

    # Auth module - send 4 events
    for i <- 1..4 do
      send_event(api_key, %{
        type: "auth.failure",
        title: "Auth Module Error #{i}",
        content: "Testing throttle by module - Auth Module Event #{i}/4",
        level: "warn",
        project: "test-project",
        module: "auth",
        environment: "production",
        tags: ["throttle-test", "auth-module"]
      })

      Process.sleep(500)
    end

    # Database module - should have independent throttle limit
    for i <- 1..4 do
      send_event(api_key, %{
        type: "db.error",
        title: "Database Module Error #{i}",
        content: "Testing throttle by module - Database Module Event #{i}/4",
        level: "error",
        project: "test-project",
        module: "database",
        environment: "production",
        tags: ["throttle-test", "db-module"]
      })

      Process.sleep(500)
    end

    IO.puts(IO.ANSI.yellow() <> "⏳ Waiting 3 seconds before next test..." <> IO.ANSI.reset())
    Process.sleep(3000)
  end

  defp test_throttle_by_environment(api_key) do
    IO.puts("\n" <> IO.ANSI.cyan() <> "📝 Test 4: Throttle by environment" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.cyan() <> "Expected: Different environments throttled independently" <> IO.ANSI.reset())
    IO.puts("")

    # Production environment - send 4 events
    for i <- 1..4 do
      send_event(api_key, %{
        type: "deploy.event",
        title: "Production Event #{i}",
        content: "Testing throttle by environment - Production Event #{i}/4",
        level: "info",
        project: "test-project",
        module: "deploy",
        environment: "production",
        tags: ["throttle-test", "production"]
      })

      Process.sleep(500)
    end

    # Staging environment - should have independent throttle limit
    for i <- 1..4 do
      send_event(api_key, %{
        type: "deploy.event",
        title: "Staging Event #{i}",
        content: "Testing throttle by environment - Staging Event #{i}/4",
        level: "info",
        project: "test-project",
        module: "deploy",
        environment: "staging",
        tags: ["throttle-test", "staging"]
      })

      Process.sleep(500)
    end

    IO.puts(IO.ANSI.yellow() <> "⏳ Waiting 3 seconds before next test..." <> IO.ANSI.reset())
    Process.sleep(3000)
  end

  defp test_throttle_by_level(api_key) do
    IO.puts("\n" <> IO.ANSI.cyan() <> "📝 Test 5: Throttle by level" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.cyan() <> "Expected: Different levels throttled independently" <> IO.ANSI.reset())
    IO.puts("")

    # Critical level - send 4 events
    for i <- 1..4 do
      send_event(api_key, %{
        type: "system.alert",
        title: "Critical Alert #{i}",
        content: "Testing throttle by level - Critical Event #{i}/4",
        level: "critical",
        project: "test-project",
        module: "monitoring",
        environment: "production",
        tags: ["throttle-test", "critical"]
      })

      Process.sleep(500)
    end

    # Error level - should have independent throttle limit
    for i <- 1..4 do
      send_event(api_key, %{
        type: "system.alert",
        title: "Error Alert #{i}",
        content: "Testing throttle by level - Error Event #{i}/4",
        level: "error",
        project: "test-project",
        module: "monitoring",
        environment: "production",
        tags: ["throttle-test", "error"]
      })

      Process.sleep(500)
    end

    # Warning level - should have independent throttle limit
    for i <- 1..4 do
      send_event(api_key, %{
        type: "system.alert",
        title: "Warning Alert #{i}",
        content: "Testing throttle by level - Warning Event #{i}/4",
        level: "warn",
        project: "test-project",
        module: "monitoring",
        environment: "production",
        tags: ["throttle-test", "warning"]
      })

      Process.sleep(500)
    end
  end

  defp send_event(api_key, event_data) do
    endpoint = "#{@api_base_url}/api/v1/events"

    event =
      Map.merge(
        %{
          source: "throttle_test_script",
          occurred_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          metadata: %{
            test_run: "throttle_action_test",
            timestamp: System.system_time(:second)
          }
        },
        event_data
      )

    IO.puts(
      IO.ANSI.blue() <>
        "Sending: " <> IO.ANSI.yellow() <> event.title <> IO.ANSI.reset()
    )

    case Req.post(endpoint,
           json: event,
           headers: [
             {"content-type", "application/json"},
             {"authorization", "Bearer #{api_key}"}
           ]
         ) do
      {:ok, %{status: 201, body: body}} ->
        IO.puts(IO.ANSI.green() <> "  ✓ Success (HTTP 201)" <> IO.ANSI.reset())
        IO.puts("  Event ID: #{inspect(body["id"])}")
        :ok

      {:ok, %{status: status, body: body}} ->
        IO.puts(IO.ANSI.red() <> "  ✗ Failed (HTTP #{status})" <> IO.ANSI.reset())
        IO.puts("  Response: #{inspect(body)}")
        :error

      {:error, error} ->
        IO.puts(IO.ANSI.red() <> "  ✗ Request failed" <> IO.ANSI.reset())
        IO.puts("  Error: #{inspect(error)}")
        :error
    end
  end
end

# Run the test
ThrottleActionTest.run(System.argv())
