user_id = "f61e81df-c5e8-4cfa-bd06-77cf376f5ebc"

IO.puts("\n=== Verifying User Workspace Access ===")

{:ok, result} = Ecto.Adapters.SQL.query(NotifyGate.Repo, """
  SELECT w.id, w.name, w.slug, wm.role
  FROM workspaces w
  INNER JOIN workspace_memberships wm ON wm.workspace_id = w.id
  WHERE wm.user_id::text = $1
""", [user_id])

IO.puts("User: antlin2010@gmail.com")
IO.puts("Workspaces: #{result.num_rows}")
IO.puts("")

Enum.each(result.rows, fn [_ws_id, name, slug, role] ->
  IO.puts("  ✓ #{name} (#{slug}) - Role: #{role}")
end)

IO.puts("\n=== Verification Complete ===")
