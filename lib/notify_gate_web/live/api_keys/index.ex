defmodule NotifyGateWeb.ApiKeysLive.Index do
  use NotifyGateWeb, :live_view

  alias NotifyGate.Events
  require Ash.Query

  @impl true
  def mount(_params, _session, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    current_user = socket.assigns.current_user

    workspaces = list_user_workspaces(current_user)

    workspace_name =
      Enum.find(workspaces, fn w -> w.id == workspace_id end)
      |> case do
        nil -> "Unknown"
        ws -> ws.name
      end

    initials = get_user_initials(current_user.email)

    {:ok,
     socket
     |> assign(:page_title, "API Keys")
     |> assign(:active_path, "/dashboard/api-keys")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:show_form, false)
     |> assign(:show_key_modal, false)
     |> assign(:new_api_key, nil)
     |> assign(:form, to_form(%{}))
     |> load_api_keys()}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("new_api_key", _params, socket) do
    form_data = %{
      "name" => "",
      "scopes" => ["events:write"]
    }

    {:noreply,
     socket
     |> assign(:show_form, true)
     |> assign(:form, to_form(form_data))}
  end

  def handle_event("close_form", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_form, false)
     |> assign(:form, to_form(%{}))}
  end

  def handle_event("close_key_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_key_modal, false)
     |> assign(:new_api_key, nil)}
  end

  def handle_event("create_api_key", params, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    attrs = %{
      workspace_id: workspace_id,
      name: params["name"],
      scopes: params["scopes"] || ["events:write"]
    }

    case Events.ApiKey
         |> Ash.Changeset.for_create(:create, attrs)
         |> Ash.create(tenant: workspace_id, authorize?: false) do
      {:ok, api_key} ->
        # Get the plain API key from metadata
        plain_key = Ash.Resource.get_metadata(api_key, :api_key)

        {:noreply,
         socket
         |> assign(:show_form, false)
         |> assign(:show_key_modal, true)
         |> assign(:new_api_key, plain_key)
         |> load_api_keys()
         |> put_flash(:info, "API key created successfully")}

      {:error, changeset} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to create API key: #{inspect(changeset.errors)}")}
    end
  end

  def handle_event("revoke_api_key", %{"id" => key_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    api_key =
      Events.ApiKey
      |> Ash.Query.filter(id == ^key_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    case api_key
         |> Ash.Changeset.for_update(:update, %{revoked_at: DateTime.utc_now()})
         |> Ash.update(tenant: workspace_id, authorize?: false) do
      {:ok, _} ->
        {:noreply,
         socket
         |> load_api_keys()
         |> put_flash(:info, "API key revoked successfully")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to revoke API key")}
    end
  end

  def handle_event("delete_api_key", %{"id" => key_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    Events.ApiKey
    |> Ash.Query.filter(id == ^key_id)
    |> Ash.read_one!(tenant: workspace_id, authorize?: false)
    |> Ash.destroy!(tenant: workspace_id, authorize?: false)

    {:noreply,
     socket
     |> load_api_keys()
     |> put_flash(:info, "API key deleted successfully")}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/api-keys?ws=#{workspace_id}")}
  end

  defp load_api_keys(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    if workspace_id do
      api_keys =
        Events.ApiKey
        |> Ash.Query.sort(inserted_at: :desc)
        |> Ash.read!(tenant: workspace_id, authorize?: false)

      assign(socket, :api_keys, api_keys)
    else
      assign(socket, :api_keys, [])
    end
  end

  defp list_user_workspaces(user) do
    # Ash policies will automatically filter to only workspaces the user is a member of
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

  defp format_scopes(scopes) when is_list(scopes) do
    scopes
    |> Enum.map(&String.replace(&1, "_", " "))
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(", ")
  end

  defp format_scopes(_), do: "Unknown"

  defp is_revoked?(api_key) do
    !is_nil(api_key.revoked_at)
  end
end
