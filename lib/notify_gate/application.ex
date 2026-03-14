defmodule NotifyGate.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # Attach telemetry handlers
    NotifyGate.Telemetry.setup()

    children = [
      NotifyGateWeb.Telemetry,
      NotifyGate.Repo,
      {DNSCluster, query: Application.get_env(:notify_gate, :dns_cluster_query) || :ignore},
      {Cachex, name: :ng_cache},
      # Start the rate limiter (Hammer v7.x with ETS backend)
      NotifyGateWeb.Plugs.RateLimitPlug,
      {Oban,
       AshOban.config(
         Application.fetch_env!(:notify_gate, :ash_domains),
         Application.fetch_env!(:notify_gate, Oban)
       )},
      {Phoenix.PubSub, name: NotifyGate.PubSub},
      # Start to serve requests, typically the last entry
      NotifyGateWeb.Endpoint,
      {AshAuthentication.Supervisor, [otp_app: :notify_gate]}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: NotifyGate.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    NotifyGateWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
