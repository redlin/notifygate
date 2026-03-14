workspace_id = "202d4662-156f-48aa-80b9-6b65a1f2919e"

IO.puts("Deleting existing rules...")
NotifyGate.Events.Rule
|> Ash.read!(tenant: workspace_id, authorize?: false)
|> Enum.each(fn rule ->
  Ash.destroy!(rule, tenant: workspace_id, authorize?: false)
end)

IO.puts("Deleting existing templates...")
NotifyGate.Events.Template
|> Ash.read!(tenant: workspace_id, authorize?: false)
|> Enum.each(fn template ->
  Ash.destroy!(template, tenant: workspace_id, authorize?: false)
end)

IO.puts("Deleting existing connectors...")
NotifyGate.Events.Connector
|> Ash.read!(tenant: workspace_id, authorize?: false)
|> Enum.each(fn connector ->
  Ash.destroy!(connector, tenant: workspace_id, authorize?: false)
end)

IO.puts("✓ Cleanup complete")
