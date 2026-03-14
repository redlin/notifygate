defmodule NotifyGate.Accounts.Changes.CreateDefaultWorkspace do
  @moduledoc """
  Automatically creates a default personal workspace for new users.

  This change is triggered after user creation to ensure every user
  has at least one workspace they can access immediately.
  """
  use Ash.Resource.Change
  require Logger

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.after_action(changeset, fn _changeset, user ->
      # Only create workspace for newly created users (not upsert updates)
      # When an upsert updates an existing record, inserted_at != updated_at
      # For brand new records, they will be equal (or very close)
      if is_new_user?(user) do
        create_default_workspace(user)
      else
        Logger.debug("Skipping workspace creation for existing user #{user.id}")
      end

      {:ok, user}
    end)
  end

  defp is_new_user?(user) do
    # A new user will have inserted_at equal to updated_at (within the same transaction)
    # An upserted (existing) user will have different timestamps
    case {user.inserted_at, user.updated_at} do
      {nil, _} -> true
      {_, nil} -> true
      {inserted, updated} -> DateTime.compare(inserted, updated) == :eq
    end
  end

  defp create_default_workspace(user) do
    # Generate a unique slug based on user ID
    slug = generate_slug(user.id)

    # Create the workspace
    case create_workspace(slug) do
      {:ok, workspace} ->
        Logger.info("Created default workspace for user #{user.id}: #{workspace.slug}")

        # Create membership
        case create_membership(workspace.id, user.id) do
          {:ok, _membership} ->
            Logger.info(
              "Created owner membership for user #{user.id} in workspace #{workspace.id}"
            )

            {:ok, workspace}

          {:error, error} ->
            Logger.error("Failed to create membership for user #{user.id}: #{inspect(error)}")
            {:error, error}
        end

      {:error, error} ->
        Logger.error("Failed to create workspace for user #{user.id}: #{inspect(error)}")
        {:error, error}
    end
  rescue
    error ->
      Logger.error("Exception creating default workspace for user #{user.id}: #{inspect(error)}")
      {:error, error}
  end

  defp generate_slug(user_id) do
    # Use first 8 characters of user ID for readability
    short_id = String.slice(user_id, 0, 8)
    "user-#{short_id}"
  end

  defp create_workspace(slug) do
    NotifyGate.Workspaces.Workspace
    |> Ash.Changeset.for_create(:create, %{
      name: "My Workspace",
      slug: slug,
      type: :personal
    })
    |> Ash.create(authorize?: false)
  end

  defp create_membership(workspace_id, user_id) do
    NotifyGate.Workspaces.Membership
    |> Ash.Changeset.for_create(:create, %{
      workspace_id: workspace_id,
      user_id: user_id,
      role: :owner
    })
    |> Ash.create(tenant: workspace_id, authorize?: false)
  end
end
