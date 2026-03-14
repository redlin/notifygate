#!/usr/bin/env elixir
#
# Helper script to get your workspace ID and API key for testing
#
# Usage:
#   mix run scripts/get_test_credentials.exs [email]
#
# Example:
#   mix run scripts/get_test_credentials.exs user@example.com
#

email = System.argv() |> List.first()

if is_nil(email) do
  IO.puts("\n❌ Usage: mix run scripts/get_test_credentials.exs <email>\n")
  System.halt(1)
end

IO.puts("\n🔍 Looking up credentials for: #{email}\n")

# Get user
case NotifyGate.Accounts.User
     |> Ash.Query.filter(email == ^email)
     |> Ash.read_one() do
  {:ok, nil} ->
    IO.puts("❌ User not found with email: #{email}\n")
    System.halt(1)

  {:ok, user} ->
    IO.puts("✅ User found: #{user.id}\n")

    # Get workspace
    case NotifyGate.Accounts.Workspace
         |> Ash.Query.filter(owner_id == ^user.id)
         |> Ash.read_one() do
      {:ok, nil} ->
        IO.puts("❌ No workspace found for this user\n")
        System.halt(1)

      {:ok, workspace} ->
        IO.puts("✅ Workspace found: #{workspace.name}\n")

        # Get API key
        case NotifyGate.Events.ApiKey
             |> Ash.Query.filter(user_id == ^user.id and is_active == true)
             |> Ash.read_one() do
          {:ok, nil} ->
            IO.puts("❌ No active API key found")
            IO.puts("\nPlease create an API key:")
            IO.puts("  1. Log in to NotifyGate dashboard")
            IO.puts("  2. Go to /dashboard/api-keys")
            IO.puts("  3. Click 'Create API Key'")
            IO.puts("  4. Copy the key and run this script again\n")
            System.halt(1)

          {:ok, api_key} ->
            IO.puts("✅ Active API key found\n")
            IO.puts("─────────────────────────────────────────────────────")
            IO.puts("\n📋 Your Test Credentials:\n")
            IO.puts("Workspace ID:  #{workspace.id}")
            IO.puts("API Key:       #{api_key.key}")
            IO.puts("\n─────────────────────────────────────────────────────")
            IO.puts("\n🚀 Run the test script:\n")
            IO.puts("  Bash:")
            IO.puts("    ./scripts/test_feishu_webhook.sh '#{workspace.id}' '#{api_key.key}'")
            IO.puts("\n  Elixir:")
            IO.puts("    mix run scripts/test_feishu_webhook.exs #{email}")
            IO.puts("\n  Curl:")
            IO.puts(~s[    curl -X POST http://localhost:4000/api/v1/events \\])
            IO.puts(~s[      -H "Content-Type: application/json" \\])
            IO.puts(~s[      -H "Authorization: Bearer #{api_key.key}" \\])
            IO.puts(~s[      -d '{"title": "Test", "content": "Testing", "level": "info"}'])
            IO.puts("")

          {:error, error} ->
            IO.puts("❌ Error fetching API key: #{inspect(error)}\n")
            System.halt(1)
        end

      {:error, error} ->
        IO.puts("❌ Error fetching workspace: #{inspect(error)}\n")
        System.halt(1)
    end

  {:error, error} ->
    IO.puts("❌ Error fetching user: #{inspect(error)}\n")
    System.halt(1)
end
