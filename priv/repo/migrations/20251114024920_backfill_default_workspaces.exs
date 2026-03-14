defmodule NotifyGate.Repo.Migrations.BackfillDefaultWorkspaces do
  use Ecto.Migration
  require Logger

  def up do
    # Find all users without any workspace memberships
    users_without_workspaces = """
    SELECT u.id, u.email
    FROM users u
    LEFT JOIN workspace_memberships wm ON wm.user_id = u.id
    WHERE wm.id IS NULL
    """

    {:ok, result} = Ecto.Adapters.SQL.query(repo(), users_without_workspaces, [])

    Logger.info("Found #{result.num_rows} users without workspaces")

    # Create workspace and membership for each user
    Enum.each(result.rows, fn [user_id_binary, email] ->
      # Convert binary UUID to string
      user_id = Ecto.UUID.cast!(user_id_binary)

      # Generate slug from user_id
      short_id = String.slice(user_id, 0, 8)
      slug = "user-#{short_id}"
      workspace_name = "My Workspace"

      # Insert workspace
      {:ok, workspace_result} =
        Ecto.Adapters.SQL.query(
          repo(),
          """
          INSERT INTO workspaces (id, name, slug, type, inserted_at, updated_at)
          VALUES (gen_random_uuid(), $1, $2, 'personal', NOW(), NOW())
          RETURNING id
          """,
          [workspace_name, slug]
        )

      workspace_id_binary = workspace_result.rows |> List.first() |> List.first()

      # Insert membership (convert user_id back to binary for insertion)
      {:ok, user_id_binary} = Ecto.UUID.dump(user_id)

      Ecto.Adapters.SQL.query!(
        repo(),
        """
        INSERT INTO workspace_memberships (id, workspace_id, user_id, role, inserted_at, updated_at)
        VALUES (gen_random_uuid(), $1, $2, 'owner', NOW(), NOW())
        """,
        [workspace_id_binary, user_id_binary]
      )

      Logger.info("Created workspace '#{slug}' for user #{email}")
    end)

    Logger.info("Backfill complete!")
  end

  def down do
    # This migration is not reversible since we can't easily identify
    # which workspaces were created by the backfill vs manually
    Logger.warning("Backfill migration is not reversible")
  end
end
