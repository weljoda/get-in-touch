# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :elixir, :time_zone_database, Tz.TimeZoneDatabase

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  get_in_touch: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :get_in_touch, GetInTouch.Mailer, adapter: Swoosh.Adapters.Local

# Configure the endpoint
config :get_in_touch, GetInTouchWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: GetInTouchWeb.ErrorHTML, json: GetInTouchWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: GetInTouch.PubSub

config :get_in_touch, GetInTouchWeb.Gettext,
  default_locale: "de",
  locales: ~w(de en)

# Sender of all mails. Set from env in prod (config/runtime.exs).
config :get_in_touch, :email,
  from_name: "get-in-touch (dev)",
  from_address: "get-in-touch@localhost",
  notify_address: "owner@localhost"

config :get_in_touch,
  generators: [timestamp_type: :utc_datetime]

# Only `en` ships with Localize: `mix localize.download_locales` (in `mix setup`
# and the Dockerfile) puts the other supported locales under priv/localize/locales.
# A missing locale falls back to `en` without an error.
config :localize,
  otp_app: :get_in_touch,
  default_locale: :de,
  supported_locales: [:de, :en]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Keep form contents out of the logs (Phoenix logs params at debug level).
config :phoenix, :filter_parameters, ["password", "secret", "token", "name", "email", "message", "topic"]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.3.3",
  get_in_touch: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
