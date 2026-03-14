defmodule NotifyGateWeb.LiveUserAuth do
  @moduledoc """
  Helpers for authenticating users in LiveViews.
  """

  import Phoenix.Component
  use NotifyGateWeb, :verified_routes

  # This is used for nested liveviews to fetch the current user.
  # To use, place the following at the top of that liveview:
  # on_mount {NotifyGateWeb.LiveUserAuth, :current_user}
  def on_mount(:current_user, _params, session, socket) do
    {:cont, AshAuthentication.Phoenix.LiveSession.assign_new_resources(socket, session)}
  end

  def on_mount(:live_user_optional, _params, _session, socket) do
    if socket.assigns[:current_user] do
      {:cont, socket}
    else
      {:cont, assign(socket, :current_user, nil)}
    end
  end

  def on_mount(:live_user_required, _params, session, socket) do
    require Logger

    # First load current_user from session
    socket = AshAuthentication.Phoenix.LiveSession.assign_new_resources(socket, session)

    Logger.debug(
      "LiveUserAuth - current_user assigned: #{inspect(socket.assigns[:current_user])}"
    )

    if socket.assigns[:current_user] do
      user = socket.assigns[:current_user]

      # Get first workspace for the user based on their actual membership
      # Ash policies will automatically filter to only workspaces the user is a member of
      workspace =
        NotifyGate.Workspaces.Workspace
        |> Ash.Query.limit(1)
        |> Ash.read!(actor: user, authorize?: true)
        |> List.first()

      Logger.debug("LiveUserAuth - workspace found: #{inspect(workspace)}")

      socket =
        if workspace do
          assign(socket, :current_workspace_id, workspace.id)
        else
          assign(socket, :current_workspace_id, nil)
        end

      Logger.debug(
        "LiveUserAuth - current_workspace_id assigned: #{inspect(socket.assigns[:current_workspace_id])}"
      )

      {:cont, socket}
    else
      {:halt, Phoenix.LiveView.redirect(socket, to: ~p"/login")}
    end
  end

  def on_mount(:live_no_user, _params, session, socket) do
    # First load current_user from session
    socket = AshAuthentication.Phoenix.LiveSession.assign_new_resources(socket, session)

    if socket.assigns[:current_user] do
      {:halt, Phoenix.LiveView.redirect(socket, to: ~p"/dashboard")}
    else
      {:cont, assign(socket, :current_user, nil)}
    end
  end
end
