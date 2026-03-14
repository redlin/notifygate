# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

# Configure Elixir to use tzdata for timezone support
config :elixir, :time_zone_database, Tzdata.TimeZoneDatabase

config :ash_oban, pro?: false

config :notify_gate, Oban,
  engine: Oban.Engines.Basic,
  notifier: Oban.Notifiers.Postgres,
  queues: [default: 10],
  repo: NotifyGate.Repo,
  plugins: [
    {Oban.Plugins.Cron,
     crontab: [
       # Daily event retention cleanup at 02:00 UTC
       {"0 2 * * *", NotifyGate.Workers.EventRetentionWorker}
     ]}
  ]

config :mime,
  extensions: %{"json" => "application/vnd.api+json"},
  types: %{"application/vnd.api+json" => ["json"]}

config :ash_json_api,
  show_public_calculations_when_loaded?: false,
  authorize_update_destroy_with_error?: true

config :ash,
  allow_forbidden_field_for_relationships_by_default?: true,
  include_embedded_source_by_default?: false,
  show_keysets_for_all_actions?: false,
  default_page_type: :keyset,
  policies: [no_filter_static_forbidden_reads?: false],
  keep_read_action_loads_when_loading?: false,
  default_actions_require_atomic?: true,
  read_action_after_action_hooks_in_order?: true,
  bulk_actions_default_to_errors?: true,
  transaction_rollback_on_error?: true

config :spark,
  formatter: [
    remove_parens?: true,
    "Ash.Resource": [
      section_order: [
        :admin,
        :authentication,
        :token,
        :user_identity,
        :postgres,
        :json_api,
        :resource,
        :code_interface,
        :actions,
        :policies,
        :pub_sub,
        :preparations,
        :changes,
        :validations,
        :multitenancy,
        :attributes,
        :relationships,
        :calculations,
        :aggregates,
        :identities
      ]
    ],
    "Ash.Domain": [
      section_order: [
        :admin,
        :json_api,
        :resources,
        :policies,
        :authorization,
        :domain,
        :execution
      ]
    ]
  ]

config :notify_gate,
  ecto_repos: [NotifyGate.Repo],
  generators: [timestamp_type: :utc_datetime],
  ash_domains: [
    NotifyGate.Accounts,
    NotifyGate.Workspaces,
    NotifyGate.Events,
    NotifyGate.Activity
  ]

# Configures the endpoint
config :notify_gate, NotifyGateWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: NotifyGateWeb.ErrorHTML, json: NotifyGateWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: NotifyGate.PubSub,
  live_view: [signing_salt: "cVa6Qy05"]

# Configures the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
# For development, use Local adapter to view emails at /dev/mailbox
# Comment this out and use the SMTP config below if you want real email sending
config :notify_gate, NotifyGate.Mailer, adapter: Swoosh.Adapters.Local

# Uncomment and configure for real SMTP email sending:
# config :notify_gate, NotifyGate.Mailer,
#   adapter: Swoosh.Adapters.SMTP,
#   relay: "smtp.gmail.com",  # Change to your SMTP server
#   username: System.get_env("SMTP_USERNAME"),
#   password: System.get_env("SMTP_PASSWORD"),
#   port: 587,  # or 465 for SSL
#   tls: :always,  # or ssl: true for port 465
#   auth: :always,
#   retries: 3,
#   tls_options: [
#     verify: :verify_none  # For development only! Use verify_peer in production with proper cacerts
#   ]

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  notify_gate: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.7",
  notify_gate: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

# Configures Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Hammer v7.x no longer needs global backend configuration
# Rate limiters are now defined per-module using `use Hammer`

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
