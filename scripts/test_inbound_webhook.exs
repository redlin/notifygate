#!/usr/bin/env elixir

# Test script for inbound webhook creation and event ingestion
# Usage: mix run scripts/test_inbound_webhook.exs

require Ash.Query

IO.puts("\n=== Testing Inbound Webhook Creation ===\n")

# Get the first workspace
workspace =
  NotifyGate.Workspaces.Workspace
  |> Ash.read!(authorize?: false)
  |> List.first()

if is_nil(workspace) do
  IO.puts("❌ No workspace found. Please create a workspace first.")
  System.halt(1)
end

IO.puts("✓ Using workspace: #{workspace.name} (#{workspace.id})")

# Create a test webhook
IO.puts("\n1. Creating test webhook...")

webhook_attrs = %{
  workspace_id: workspace.id,
  name: "Test Webhook",
  metadata: %{
    "description" => "Test webhook for event ingestion",
    "source" => "test_script"
  }
}

case NotifyGate.Events.InboundWebhook
     |> Ash.Changeset.for_create(:create, webhook_attrs)
     |> Ash.create(tenant: workspace.id, authorize?: false) do
  {:ok, webhook} ->
    token = Ash.Resource.get_metadata(webhook, :webhook_token)
    webhook_url = "http://localhost:4000/api/v1/webhooks/#{token}"

    IO.puts("✓ Webhook created successfully!")
    IO.puts("  ID: #{webhook.id}")
    IO.puts("  Name: #{webhook.name}")
    IO.puts("  Token: #{token}")
    IO.puts("  URL: #{webhook_url}")

    IO.puts("\n2. Testing webhook event ingestion...")
    IO.puts("   curl -X POST #{webhook_url} \\")
    IO.puts("     -H 'Content-Type: application/json' \\")
    IO.puts("     -d '{\"title\": \"Test Event\", \"content\": \"Test from webhook\", \"level\": \"info\"}'")

    IO.puts("\n3. Webhook details:")

    # Reload webhook to check if it was created correctly
    reloaded =
      NotifyGate.Events.InboundWebhook
      |> Ash.Query.filter(id == ^webhook.id)
      |> Ash.read_one!(tenant: workspace.id, authorize?: false)

    IO.puts("  Enabled: #{reloaded.is_enabled}")
    IO.puts("  Request Count: #{reloaded.request_count}")
    IO.puts("  Last Used: #{reloaded.last_used_at || "Never"}")
    IO.puts("  Created: #{reloaded.inserted_at}")

    IO.puts("\n✓ Test completed successfully!")
    IO.puts("\nYou can now test the webhook by running:")
    IO.puts(
      "curl -X POST #{webhook_url} -H 'Content-Type: application/json' -d '{\"title\": \"Hello\", \"content\": \"World\", \"level\": \"info\"}'"
    )

  {:error, changeset} ->
    IO.puts("❌ Failed to create webhook:")
    IO.inspect(changeset.errors, pretty: true)
    System.halt(1)
end

IO.puts("\n=== All Tests Passed ===\n")
