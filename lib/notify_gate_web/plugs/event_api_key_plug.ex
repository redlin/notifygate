defmodule NotifyGateWeb.Plugs.EventApiKeyPlug do
  @moduledoc """
  Authenticates requests using Event API keys from the Authorization header.
  Sets up the workspace tenant and actor for event ingestion.
  """

  import Plug.Conn
  require Ash.Query
  require Logger

  def init(opts), do: opts

  def call(conn, _opts) do
    with {:ok, token} <- extract_token(conn),
         {:ok, api_key} <- verify_api_key(token),
         true <- valid_api_key?(api_key) do
      Logger.debug("Event API key authenticated: workspace_id=#{inspect(api_key.workspace_id)}")

      # Set workspace tenant and create a system actor for event ingestion
      conn
      |> put_private(:ash_tenant, api_key.workspace_id)
      |> put_private(:ash_actor, %{
        id: nil,
        type: :api_key,
        api_key_id: api_key.id,
        current_workspace_id: api_key.workspace_id,
        scopes: api_key.scopes
      })
      |> assign(:current_workspace_id, api_key.workspace_id)
      |> assign(:event_api_key, api_key)
      |> mark_api_key_used(api_key.id, api_key.workspace_id)
    else
      error ->
        Logger.debug("Event API key authentication failed: #{inspect(error)}")
        # Pass through - let CurrentWorkspacePlug handle user authentication
        conn
    end
  end

  defp extract_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] -> {:ok, token}
      _ -> {:error, :no_token}
    end
  end

  defp verify_api_key(token) do
    # Query directly from database since Event API keys are multi-tenant
    # and we don't have tenant context yet
    import Ecto.Query

    query =
      from k in "event_api_keys",
        where: is_nil(k.revoked_at),
        select: %{
          id: k.id,
          workspace_id: k.workspace_id,
          hashed_secret: k.hashed_secret,
          scopes: k.scopes,
          revoked_at: k.revoked_at
        }

    try do
      api_keys = NotifyGate.Repo.all(query)
      Logger.debug("Found #{length(api_keys)} active API keys")

      api_key =
        Enum.find(api_keys, fn key ->
          match = Bcrypt.verify_pass(token, key.hashed_secret)
          Logger.debug("Checking API key #{inspect(key.id)}: #{match}")
          match
        end)

      if api_key, do: {:ok, api_key}, else: {:error, :invalid_key}
    rescue
      error ->
        Logger.error("API key query failed: #{inspect(error)}")
        {:error, :query_failed}
    end
  end

  defp valid_api_key?(api_key) do
    is_nil(api_key.revoked_at) && "events:write" in api_key.scopes
  end

  defp mark_api_key_used(conn, api_key_id, _workspace_id) do
    # Asynchronously update last_used_at directly in database
    Task.start(fn ->
      import Ecto.Query

      from(k in "event_api_keys",
        where: k.id == ^api_key_id,
        update: [set: [last_used_at: ^DateTime.utc_now()]]
      )
      |> NotifyGate.Repo.update_all([])
    end)

    conn
  end
end
