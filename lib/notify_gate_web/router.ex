defmodule NotifyGateWeb.Router do
  use NotifyGateWeb, :router

  import Oban.Web.Router
  use AshAuthentication.Phoenix.Router

  import AshAuthentication.Plug.Helpers

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {NotifyGateWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :load_from_session
  end

  pipeline :api do
    plug :accepts, ["json"]

    plug AshAuthentication.Strategy.ApiKey.Plug,
      resource: NotifyGate.Accounts.User,
      # if you want to require an api key to be supplied, set `required?` to true
      required?: false

    plug :load_from_bearer
    plug :set_actor, :user
  end

  # Health check endpoint (no auth required)
  scope "/", NotifyGateWeb do
    pipe_through :api

    get "/health", HealthController, :index
  end

  pipeline :event_api do
    plug :accepts, ["json"]
    plug NotifyGateWeb.Plugs.EventApiKeyPlug
    plug NotifyGateWeb.Plugs.CurrentWorkspacePlug
  end

  pipeline :webhook_api do
    plug :accepts, ["json"]
    plug NotifyGateWeb.Plugs.InboundWebhookPlug
  end

  pipeline :api_rate_limited do
    plug :accepts, ["json"]

    plug NotifyGateWeb.Plugs.RateLimitPlug,
      bucket: "api:ingest",
      scale_ms: 10_000,
      limit: 100,
      by: :ip
  end

  pipeline :auth_rate_limited do
    plug NotifyGateWeb.Plugs.RateLimitPlug,
      bucket: "auth:login",
      scale_ms: 60_000,
      limit: 10,
      by: :ip
  end

  pipeline :workspace_scoped do
    plug :fetch_session
    plug NotifyGateWeb.Plugs.CurrentWorkspacePlug
  end

  scope "/", NotifyGateWeb do
    pipe_through :browser

    ash_authentication_live_session :authenticated_routes,
      on_mount: [{NotifyGateWeb.LiveUserAuth, :live_user_required}] do
      live "/dashboard", DashboardLive
      live "/dashboard/setup", Setup.WizardLive
      live "/dashboard/events", EventsLive.Index
      live "/dashboard/event-logs", EventLogsLive.Index
      live "/dashboard/activity-logs", ActivityLogsLive.Index

      live "/dashboard/rules", RulesLive.Index
      live "/dashboard/connectors", ConnectorsLive.Index
      live "/dashboard/templates", TemplatesLive.Index
      live "/dashboard/api-keys", ApiKeysLive.Index
      live "/dashboard/webhooks", WebhooksLive.Index
      live "/dashboard/api-console", ApiConsoleLive
      live "/dashboard/profile", ProfileLive
      live "/dashboard/settings/workspace", Settings.WorkspaceLive
    end
  end

  scope "/api/json" do
    pipe_through [:api]

    forward "/swaggerui", OpenApiSpex.Plug.SwaggerUI,
      path: "/api/json/open_api",
      default_model_expand_depth: 4

    forward "/", NotifyGateWeb.AshJsonApiRouter
  end

  scope "/", NotifyGateWeb do
    pipe_through :browser

    get "/", PageController, :home
    get "/integration", PageController, :integration
    get "/thumbnail", PageController, :thumbnail

    # Custom authentication pages
    live "/login", Auth.LoginLive
    live "/register", Auth.RegisterLive
    live "/forgot-password", Auth.ForgotPasswordLive
    live "/reset-password/:token", Auth.ResetPasswordLive
    live "/confirm_new_user/:token", Auth.ConfirmEmailLive

    # Auth routes - AshAuthentication handles OAuth flow
    # Note: Custom LiveViews handle /login, /register, /forgot-password above
    sign_in_route(auth_routes_prefix: "/auth")

    sign_out_route(AuthController)

    # Auth callbacks
    get "/auth/user/password/success", AuthController, :password_success

    # Auth routes for magic link and other strategies
    auth_routes AuthController, NotifyGate.Accounts.User, path: "/auth"

    # Sign out
    delete "/sign-out", AuthController, :sign_out
  end

  # Event ingestion API with Event API key support
  scope "/api/v1", NotifyGateWeb do
    pipe_through [:event_api, :api_rate_limited]

    post "/events", EventIngestController, :create
  end

  # Webhook ingestion API with inbound webhook token
  scope "/api/v1/webhooks", NotifyGateWeb do
    pipe_through [:webhook_api]

    post "/:token", WebhookIngestController, :create
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:notify_gate, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: NotifyGateWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
      live "/console", NotifyGateWeb.Dev.DevConsoleLive
    end

    scope "/" do
      pipe_through :browser

      oban_dashboard("/oban")
    end
  end

  if Application.compile_env(:notify_gate, :dev_routes) do
    import AshAdmin.Router

    scope "/dev/ash-admin" do
      pipe_through :browser

      ash_admin "/"
    end
  end
end
