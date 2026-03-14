defmodule NotifyGateWeb.ProfileLive do
  use NotifyGateWeb, :live_view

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
     |> assign(:page_title, "Profile")
     |> assign(:active_path, "/dashboard/profile")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:current_user, current_user)
     |> assign(:show_change_password_form, false)
     |> assign(:password_form, to_form(%{}))
     |> assign(:password_errors, %{})}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/profile?ws=#{workspace_id}")}
  end

  def handle_event("show_change_password_form", _params, socket) do
    form_data = %{
      "current_password" => "",
      "password" => "",
      "password_confirmation" => ""
    }

    {:noreply,
     socket
     |> assign(:show_change_password_form, true)
     |> assign(:password_form, to_form(form_data))
     |> assign(:password_errors, %{})}
  end

  def handle_event("close_change_password_form", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_change_password_form, false)
     |> assign(:password_form, to_form(%{}))
     |> assign(:password_errors, %{})}
  end

  def handle_event("update_password_form", params, socket) do
    {:noreply, assign(socket, :password_form, to_form(params))}
  end

  def handle_event("change_password", params, socket) do
    require Logger
    current_user = socket.assigns.current_user

    Logger.debug("change_password - params: #{inspect(params)}")
    Logger.debug("change_password - current_user: #{inspect(current_user.id)}")

    changeset =
      current_user
      |> Ash.Changeset.for_update(:change_password, %{
        current_password: params["current_password"],
        password: params["password"],
        password_confirmation: params["password_confirmation"]
      })

    Logger.debug("change_password - changeset valid?: #{changeset.valid?}")
    Logger.debug("change_password - changeset errors: #{inspect(changeset.errors)}")

    result = Ash.update(changeset, authorize?: false)

    Logger.debug("change_password - result: #{inspect(result)}")

    case result do
      {:ok, _user} ->
        {:noreply,
         socket
         |> assign(:show_change_password_form, false)
         |> assign(:password_form, to_form(%{}))
         |> assign(:password_errors, %{})
         |> put_flash(:info, "Password changed successfully")}

      {:error, error} ->
        Logger.error("change_password - error: #{inspect(error)}")

        # Extract field-specific errors
        errors_map =
          cond do
            # Check if it's an Ash.Error with nested errors
            is_struct(error, Ash.Error.Invalid) or is_struct(error, Ash.Error.Forbidden) ->
              error.errors
              |> Enum.reduce(%{}, fn err, acc ->
                cond do
                  # Handle field-specific errors
                  Map.has_key?(err, :field) and Map.has_key?(err, :message) ->
                    Map.put(acc, err.field, err.message)

                  # Handle authentication failed errors
                  is_struct(err, AshAuthentication.Errors.AuthenticationFailed) ->
                    Map.put(acc, :current_password, "Current password is incorrect")

                  true ->
                    acc
                end
              end)

            # Fallback for other error types
            is_struct(error, Ash.Changeset) ->
              error.errors
              |> Enum.reduce(%{}, fn err, acc ->
                if Map.has_key?(err, :field) and Map.has_key?(err, :message) do
                  Map.put(acc, err.field, err.message)
                else
                  acc
                end
              end)

            true ->
              %{}
          end

        # If no field-specific errors, add a general error
        errors_map =
          if Enum.empty?(errors_map) do
            %{general: "Failed to change password"}
          else
            errors_map
          end

        {:noreply,
         socket
         |> assign(:password_errors, errors_map)}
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
end
