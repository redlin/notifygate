defmodule NotifyGateWeb.HealthController do
  @moduledoc """
  Health check endpoint for monitoring and load balancer probes.

  Returns:
  - 200 OK with status info when the application is healthy
  - 503 Service Unavailable when critical services are down
  """
  use NotifyGateWeb, :controller

  def index(conn, _params) do
    health_status = check_health()

    status_code = if health_status.healthy?, do: 200, else: 503

    conn
    |> put_status(status_code)
    |> json(health_status)
  end

  defp check_health do
    db_ok? = check_database()
    oban_ok? = check_oban()

    %{
      status: if(db_ok? && oban_ok?, do: "ok", else: "degraded"),
      healthy?: db_ok?
    }
  end

  defp check_database do
    case Ecto.Adapters.SQL.query(NotifyGate.Repo, "SELECT 1", []) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  rescue
    _ -> false
  end

  defp check_oban do
    match?(%Oban.Config{}, Oban.config())
  rescue
    ArgumentError -> false
  end
end
