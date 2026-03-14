defmodule NotifyGateWeb.Plugs.InboundWebhookPlug do
  @moduledoc """
  Authenticates requests using inbound webhook tokens from the URL path.
  Sets up the workspace tenant and actor for event ingestion via webhooks.
  """

  import Plug.Conn
  require Ash.Query
  require Logger

  def init(opts), do: opts

  def call(conn, _opts) do
    with {:ok, token} <- extract_token(conn),
         {:ok, webhook} <- verify_webhook(token),
         true <- valid_webhook?(webhook) do
      Logger.debug("Inbound webhook authenticated: workspace_id=#{inspect(webhook.workspace_id)}")

      # Set workspace tenant and create a system actor for event ingestion
      # Convert UUID binaries to strings using Ecto.UUID
      webhook_id_str = Ecto.UUID.cast!(webhook.id)
      workspace_id_str = Ecto.UUID.cast!(webhook.workspace_id)
      project_id_str = webhook.project_id && Ecto.UUID.cast!(webhook.project_id)

      conn
      |> put_private(:ash_tenant, webhook.workspace_id)
      |> put_private(:ash_actor, %{
        id: nil,
        type: :webhook,
        webhook_id: webhook_id_str,
        current_workspace_id: workspace_id_str,
        project_id: project_id_str
      })
      |> assign(:current_workspace_id, webhook.workspace_id)
      |> assign(:inbound_webhook, webhook)
      |> mark_webhook_used(webhook.id)
    else
      error ->
        Logger.debug("Inbound webhook authentication failed: #{inspect(error)}")

        conn
        |> put_status(:unauthorized)
        |> Phoenix.Controller.json(%{error: "Invalid or disabled webhook"})
        |> halt()
    end
  end

  defp extract_token(conn) do
    case conn.path_params do
      %{"token" => token} when is_binary(token) and token != "" ->
        {:ok, token}

      _ ->
        {:error, :no_token}
    end
  end

  defp verify_webhook(token) do
    # Query directly from database since webhooks are multi-tenant
    # and we don't have tenant context yet
    import Ecto.Query

    query =
      from w in "inbound_webhooks",
        where: w.is_enabled == true,
        select: %{
          id: w.id,
          workspace_id: w.workspace_id,
          project_id: w.project_id,
          hashed_token: w.hashed_token,
          is_enabled: w.is_enabled
        }

    try do
      webhooks = NotifyGate.Repo.all(query)
      Logger.debug("Found #{length(webhooks)} active inbound webhooks")

      webhook =
        Enum.find(webhooks, fn wh ->
          match = Bcrypt.verify_pass(token, wh.hashed_token)
          Logger.debug("Checking webhook #{inspect(wh.id)}: #{match}")
          match
        end)

      if webhook, do: {:ok, webhook}, else: {:error, :invalid_webhook}
    rescue
      error ->
        Logger.error("Webhook query failed: #{inspect(error)}")
        {:error, :query_failed}
    end
  end

  defp valid_webhook?(webhook) do
    webhook.is_enabled
  end

  defp mark_webhook_used(conn, webhook_id) do
    # Asynchronously update last_used_at and increment request_count
    Task.start(fn ->
      import Ecto.Query

      from(w in "inbound_webhooks",
        where: w.id == ^webhook_id,
        update: [
          set: [last_used_at: ^DateTime.utc_now()],
          inc: [request_count: 1]
        ]
      )
      |> NotifyGate.Repo.update_all([])
    end)

    conn
  end
end
