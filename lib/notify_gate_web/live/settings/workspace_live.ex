defmodule NotifyGateWeb.Settings.WorkspaceLive do
  use NotifyGateWeb, :live_view

  require Ash.Query

  @impl true
  def mount(_params, _session, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    current_user = socket.assigns.current_user

    workspaces = list_user_workspaces(current_user)

    # Get current workspace details
    current_workspace =
      Enum.find(workspaces, fn w -> w.id == workspace_id end)

    workspace_name = if current_workspace, do: current_workspace.name, else: "Unknown"

    # Get user's role in current workspace
    user_role = get_user_role(current_user.id, workspace_id)

    initials = get_user_initials(current_user.email)

    {:ok,
     socket
     |> assign(:page_title, "Workspace Settings")
     |> assign(:active_path, "/dashboard/settings/workspace")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_workspace, current_workspace)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:user_role, user_role)
     |> assign(:editing_name, false)
     |> assign(:workspace_name_form, to_form(%{"name" => workspace_name}))}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/settings/workspace?ws=#{workspace_id}")}
  end

  def handle_event("edit_name", _params, socket) do
    {:noreply, assign(socket, :editing_name, true)}
  end

  def handle_event("cancel_edit", _params, socket) do
    workspace_name = socket.assigns.current_workspace.name

    {:noreply,
     socket
     |> assign(:editing_name, false)
     |> assign(:workspace_name_form, to_form(%{"name" => workspace_name}))}
  end

  def handle_event("update_name_form", params, socket) do
    {:noreply, assign(socket, :workspace_name_form, to_form(params))}
  end

  def handle_event("save_name", params, socket) do
    workspace_id = socket.assigns.current_workspace_id
    new_name = String.trim(params["name"] || "")

    cond do
      new_name == "" ->
        {:noreply, put_flash(socket, :error, "Workspace name cannot be empty")}

      String.length(new_name) < 3 ->
        {:noreply, put_flash(socket, :error, "Workspace name must be at least 3 characters")}

      true ->
        case update_workspace_name(workspace_id, new_name) do
          {:ok, updated_workspace} ->
            {:noreply,
             socket
             |> assign(:current_workspace, updated_workspace)
             |> assign(:workspace_name, updated_workspace.name)
             |> assign(:editing_name, false)
             |> put_flash(:info, "Workspace name updated successfully")}

          {:error, _error} ->
            {:noreply, put_flash(socket, :error, "Failed to update workspace name")}
        end
    end
  end

  defp update_workspace_name(workspace_id, new_name) do
    workspace =
      NotifyGate.Workspaces.Workspace
      |> Ash.Query.filter(id == ^workspace_id)
      |> Ash.read_one!()

    workspace
    |> Ash.Changeset.for_update(:update, %{name: new_name})
    |> Ash.update(authorize?: false)
  end

  defp get_user_role(user_id, workspace_id) do
    case NotifyGate.Workspaces.Membership
         |> Ash.Query.filter(user_id == ^user_id and workspace_id == ^workspace_id)
         |> Ash.read_one() do
      {:ok, membership} -> membership.role
      _ -> :viewer
    end
  end

  defp list_user_workspaces(user) do
    NotifyGate.Workspaces.Workspace
    |> Ash.read!(actor: user, authorize?: true)
  end

  defp get_user_initials(email) do
    email
    |> to_string()
    |> String.split("@")
    |> List.first()
    |> String.slice(0, 2)
    |> String.upcase()
  end

  defp can_edit?(role) do
    role in [:owner, :admin]
  end
end
