# Test send_notification MCP component directly
import Ecto.Query

IO.puts("\n🧪 Testing send_notification MCP component\n")

# Get workspace ID
query = from k in "event_api_keys",
  where: is_nil(k.revoked_at),
  limit: 1,
  select: %{workspace_id: type(k.workspace_id, :string)}

case NotifyGate.Repo.one(query) do
  nil ->
    IO.puts("❌ No active API keys found")
    System.halt(1)

  %{workspace_id: workspace_id} ->
    IO.puts("✅ Using workspace: #{workspace_id}")

    # Create a test frame
    frame = %Hermes.Server.Frame{
      assigns: %{workspace_id: workspace_id}
    }

    # Test params
    params = %{
      "title" => "Test MCP Notification",
      "content" => "Testing direct component call",
      "level" => "info",
      "tags" => [],
      "metadata" => %{}
    }

    IO.puts("\n📝 Calling send_notification component...")
    IO.puts("   Params: #{inspect(params)}")

    try do
      result = NotifyGate.MCP.Components.SendNotification.execute(params, frame)

      case result do
        {:reply, response, _frame} ->
          IO.puts("\n✅ Success!")
          IO.inspect(response, label: "Response")

        {:error, error} ->
          IO.puts("\n❌ Error!")
          IO.inspect(error, label: "Error")

        other ->
          IO.puts("\n⚠️  Unexpected result!")
          IO.inspect(other, label: "Result")
      end
    rescue
      e ->
        IO.puts("\n❌ Exception!")
        IO.puts("   #{Exception.message(e)}")
        IO.puts("\n#{Exception.format_stacktrace()}")
    end
end
