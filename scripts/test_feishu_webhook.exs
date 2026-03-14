#!/usr/bin/env elixir
#
# Elixir test script for Feishu webhook connector
#
# This script sends test events to verify the Feishu webhook integration.
#
# Usage:
#   ./scripts/test_feishu_webhook.exs [api_key]
#
# Example:
#   ./scripts/test_feishu_webhook.exs your-api-key-here
#
# Note: Get your API key from the seeds output or dashboard
#

Mix.install([
  {:req, "~> 0.5"}
])

defmodule FeishuWebhookTest do
  @moduledoc """
  Test script for Feishu webhook integration.
  """

  @api_base_url System.get_env("API_BASE_URL", "http://localhost:4000")

  def run(args \\ []) do
    api_key = Enum.at(args, 0)

    if is_nil(api_key) do
      IO.puts("\n❌ Error: API key required")
      IO.puts("\nUsage: ./scripts/test_feishu_webhook.exs <api_key>")
      IO.puts("\nExample: ./scripts/test_feishu_webhook.exs your-api-key")
      IO.puts("\nRun 'mix run priv/repo/seeds.exs' to get your API key")
      System.halt(1)
    end

    IO.puts("\n" <> IO.ANSI.blue() <> "================================================" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.blue() <> "  NotifyGate Feishu Webhook Test" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.blue() <> "================================================" <> IO.ANSI.reset())
    IO.puts("")

    IO.puts("📍 API Endpoint:   #{@api_base_url}/api/v1/events")
    IO.puts("🔑 API Key:        #{String.slice(api_key, 0..15)}...")
    IO.puts("")

    # Send test events
    run_tests(api_key)

    IO.puts("\n" <> IO.ANSI.blue() <> "================================================" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.blue() <> "  Test Summary" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.blue() <> "================================================" <> IO.ANSI.reset())
    IO.puts("\nAll test events have been sent!")
    IO.puts("\n" <> IO.ANSI.yellow() <> "Next steps:" <> IO.ANSI.reset())
    IO.puts("1. Check your Feishu webhook channel for messages")
    IO.puts("2. Verify that all events were routed correctly")
    IO.puts("3. Check the NotifyGate dashboard for event status")
    IO.puts("")
    IO.puts(IO.ANSI.green() <> "Tip:" <> IO.ANSI.reset() <> " Monitor events in real-time:")
    IO.puts("  - Dashboard: #{@api_base_url}/dashboard/events")
    IO.puts("  - Logs: tail -f log/dev.log")
    IO.puts("")
  end

  defp run_tests(api_key) do
    endpoint = "#{@api_base_url}/api/v1/events"

    # Test 1: Simple info event
    send_event(endpoint, api_key, %{
      title: "Test Info Event",
      content: "This is a test info level event to verify basic routing",
      level: "info"
    })

    # Process.sleep(2000)

    # # Test 2: Warning event with context
    # send_event(endpoint, api_key, %{
    #   title: "Payment Gateway Warning",
    #   content: "Payment processing is experiencing delays",
    #   level: "warn",
    #   project: "handmall",
    #   module: "payments",
    #   environment: "production",
    #   tags: ["payment", "gateway", "plutu"]
    # })

    # Process.sleep(2000)

    # # Test 3: Error event
    # send_event(endpoint, api_key, %{
    #   title: "Database Connection Error",
    #   content: "Failed to connect to database after 3 retries",
    #   level: "error",
    #   project: "handmall",
    #   module: "inventory",
    #   environment: "production",
    #   tags: ["database", "connection", "critical"]
    # })

    # Process.sleep(2000)

    # # Test 4: Critical event
    # send_event(endpoint, api_key, %{
    #   title: "Critical System Failure",
    #   content: "System experiencing critical failure - immediate attention required",
    #   level: "critical",
    #   project: "handmall",
    #   module: "core",
    #   environment: "production",
    #   tags: ["system", "critical", "emergency"]
    # })

    # Process.sleep(2000)

  end

  defp send_event(endpoint, api_key, event_data) do
    event = Map.merge(%{
      type: "test",
      source: "test_script",
      occurred_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      metadata: %{
        test_run: "feishu_webhook_test",
        timestamp: System.system_time(:second)
      }
    }, event_data)

    IO.puts(IO.ANSI.blue() <> "Sending event: " <> IO.ANSI.yellow() <> event.title <> IO.ANSI.reset())

    case Req.post(endpoint,
           json: event,
           headers: [
             {"content-type", "application/json"},
             {"authorization", "Bearer #{api_key}"}
           ]
         ) do
      {:ok, %{status: 201, body: body}} ->
        IO.puts(IO.ANSI.green() <> "✓ Success (HTTP 201)" <> IO.ANSI.reset())
        IO.puts("  Response: #{inspect(body)}")
        IO.puts("")
        :ok

      {:ok, %{status: status, body: body}} ->
        IO.puts(IO.ANSI.red() <> "✗ Failed (HTTP #{status})" <> IO.ANSI.reset())
        IO.puts("  Response: #{inspect(body)}")
        IO.puts("")
        :error

      {:error, error} ->
        IO.puts(IO.ANSI.red() <> "✗ Request failed" <> IO.ANSI.reset())
        IO.puts("  Error: #{inspect(error)}")
        IO.puts("")
        :error
    end
  end
end

# Run the test
FeishuWebhookTest.run(System.argv())
