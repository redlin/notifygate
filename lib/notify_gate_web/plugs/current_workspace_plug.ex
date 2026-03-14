defmodule NotifyGateWeb.Plugs.CurrentWorkspacePlug do
  @moduledoc """
  Determines the current workspace from path parameter and ensures the user has access to it.
  """

  import Plug.Conn
  import Phoenix.Controller
  require Ash.Query

  def init(opts), do: opts

  def call(conn, _opts) do
    # Check if already authenticated via Event API key or Webhook
    if conn.private[:ash_tenant] && conn.private[:ash_actor] do
      # Already authenticated via API key or webhook
      # Workspace context is already set, just pass through
      conn
    else
      # No API authentication found
      conn
      |> put_status(:unauthorized)
      |> put_view(NotifyGateWeb.ErrorJSON)
      |> render(:"401")
      |> halt()
    end
  end
end
