import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/get_in_touch start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if System.get_env("PHX_SERVER") do
  config :get_in_touch, GetInTouchWeb.Endpoint, server: true
end

config :get_in_touch, GetInTouchWeb.Endpoint, http: [port: String.to_integer(System.get_env("PORT", "4000"))]

if config_env() == :dev do
  # Reload browser tabs when matching files change.
  config :get_in_touch, GetInTouchWeb.Endpoint,
    live_reload: [
      web_console_logger: true,
      patterns: [
        # Static assets, except user uploads
        ~r"priv/static/(?!uploads/).*\.(js|css|png|jpeg|jpg|gif|svg)$"E,
        # Gettext translations
        ~r"priv/gettext/.*\.po$"E,
        # Router, Controllers, LiveViews and LiveComponents
        ~r"lib/get_in_touch_web/router\.ex$"E,
        ~r"lib/get_in_touch_web/(controllers|live|components)/.*\.(ex|heex)$"E
      ]
    ]
end

# Origins allowed to frame the booking pages, e.g. a homepage that embeds them:
# "https://example.com https://www.example.com". Unset: only this app.
# Checked at boot (GetInTouch.Application).
config :get_in_touch, GetInTouchWeb.ContentSecurityPolicy, frame_ancestors: System.get_env("CSP_FRAME_ANCESTORS")

# The site the service belongs to: SITE_URL is linked at the top left (the
# theme can show the logo there), the legal pages in the footer, each only
# when set for the page's language. Checked at boot (GetInTouchWeb.Site).
config :get_in_touch, GetInTouchWeb.Site,
  url: System.get_env("SITE_URL"),
  imprint: %{"de" => System.get_env("IMPRINT_URL_DE"), "en" => System.get_env("IMPRINT_URL_EN")},
  privacy: %{"de" => System.get_env("PRIVACY_URL_DE"), "en" => System.get_env("PRIVACY_URL_EN")},
  terms: %{"de" => System.get_env("TERMS_URL_DE"), "en" => System.get_env("TERMS_URL_EN")}

# The site the service belongs to: SITE_URL is linked at the top left, with
# the logo from SITE_LOGO_URL (else the host as text); the legal pages go in
# the footer, each only when set for the page's language. Checked at boot
# (GetInTouchWeb.Site).
config :get_in_touch, GetInTouchWeb.Site,
  url: System.get_env("SITE_URL"),
  logo_url: System.get_env("SITE_LOGO_URL"),
  imprint: %{"de" => System.get_env("IMPRINT_URL_DE"), "en" => System.get_env("IMPRINT_URL_EN")},
  privacy: %{"de" => System.get_env("PRIVACY_URL_DE"), "en" => System.get_env("PRIVACY_URL_EN")},
  terms: %{"de" => System.get_env("TERMS_URL_DE"), "en" => System.get_env("TERMS_URL_EN")}

# A stylesheet loaded after app.css to restyle the pages (README, "Page
# design"), e.g. "https://example.com/css/get-in-touch.css". Checked at boot
# (GetInTouchWeb.Theme); its origin is allowed in the CSP.
config :get_in_touch, GetInTouchWeb.Theme, css_url: System.get_env("THEME_CSS_URL")

# ## Booking
#
# Raw values, parsed and checked at boot by GetInTouch.Booking.Config (see
# docs/design.md). In development, booking stays off unless CALDAV_USERNAME
# is set: then the dev server works against the real calendar.
if config_env() != :test do
  booking_default = if config_env() == :dev and System.get_env("CALDAV_USERNAME") in [nil, ""], do: "false"

  config :get_in_touch, GetInTouch.Booking.Config,
    enabled: System.get_env("BOOKING_ENABLED", booking_default),
    username: System.get_env("CALDAV_USERNAME"),
    password: System.get_env("CALDAV_PASSWORD"),
    bookable_url: System.get_env("CALDAV_BOOKABLE_URL"),
    busy_urls: System.get_env("CALDAV_BUSY_URLS"),
    booking_url: System.get_env("CALDAV_BOOKING_URL"),
    meeting_url: System.get_env("MEETING_URL"),
    contact_urls: %{"de" => System.get_env("BOOKING_CONTACT_URL_DE"), "en" => System.get_env("BOOKING_CONTACT_URL_EN")},
    time_zone: System.get_env("BOOKING_TIME_ZONE"),
    slot_minutes: System.get_env("SLOT_MINUTES"),
    buffer_minutes: System.get_env("BUFFER_MINUTES"),
    min_notice_hours: System.get_env("MIN_NOTICE_HOURS"),
    horizon_days: System.get_env("HORIZON_DAYS"),
    rate_limit: System.get_env("BOOKING_RATE_LIMIT"),
    uid_domain: System.get_env("PHX_HOST")
end

# ## Mail design
#
# Look of the HTML mails to visitors, parsed and checked at boot by
# GetInTouch.MailTheme. All optional; see README.md, "Mail design".
if config_env() != :test do
  config :get_in_touch, GetInTouch.MailTheme,
    accent_color: System.get_env("EMAIL_ACCENT_COLOR"),
    logo_url: System.get_env("EMAIL_LOGO_URL"),
    footer_url: System.get_env("EMAIL_FOOTER_URL")
end

if config_env() == :prod do
  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  # Links in mails (confirmation, cancel) are built from it.
  host = System.get_env("PHX_HOST") || raise "environment variable PHX_HOST is missing, e.g. call.example.com"

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :get_in_touch, GetInTouchWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://plug.hexdocs.pm/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :get_in_touch, GetInTouchWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.

  # ## Mailer (SMTP, e.g. Hetzner: mail.your-server.de)
  #
  # Port 587 = STARTTLS (SMTP_TLS=always, the default). Port 465 = implicit TLS:
  # set SMTP_SSL=true and SMTP_TLS=never.
  smtp_relay =
    System.get_env("SMTP_RELAY") ||
      raise "environment variable SMTP_RELAY is missing, e.g. mail.your-server.de"

  smtp_tls =
    case System.get_env("SMTP_TLS", "always") do
      "always" -> :always
      "if_available" -> :if_available
      "never" -> :never
      other -> raise "SMTP_TLS must be always, if_available or never, got: #{inspect(other)}"
    end

  # OTP 26+ defaults gen_smtp's TLS verification to :verify_peer but supplies no
  # CA store, so handshakes fail unless we pass one. Use the OS trust store.
  # SMTP_TLS_VERIFY=false turns verification off, for self-signed relays only.
  smtp_tls_options =
    if System.get_env("SMTP_TLS_VERIFY") in ~w(false 0) do
      [verify: :verify_none]
    else
      [
        verify: :verify_peer,
        cacerts: :public_key.cacerts_get(),
        server_name_indication: String.to_charlist(smtp_relay),
        depth: 99,
        customize_hostname_check: [match_fun: :public_key.pkix_verify_hostname_match_fun(:https)]
      ]
    end

  # ## Contact form
  #
  # Raw values, parsed and checked at boot by GetInTouch.Contact.Config.
  # The URLs are pages of the static site. CONTACT_ALLOWED_ORIGINS defaults to
  # their origins; CONTACT_RATE_LIMIT is count/seconds per IP (default 5/3600).
  config :get_in_touch, GetInTouch.Contact.Config,
    enabled: System.get_env("CONTACT_ENABLED"),
    success_urls: %{"de" => System.get_env("CONTACT_SUCCESS_URL_DE"), "en" => System.get_env("CONTACT_SUCCESS_URL_EN")},
    error_urls: %{"de" => System.get_env("CONTACT_ERROR_URL_DE"), "en" => System.get_env("CONTACT_ERROR_URL_EN")},
    allowed_origins: System.get_env("CONTACT_ALLOWED_ORIGINS"),
    rate_limit: System.get_env("CONTACT_RATE_LIMIT")

  config :get_in_touch, GetInTouch.Mailer,
    adapter: Swoosh.Adapters.SMTP,
    relay: smtp_relay,
    port: String.to_integer(System.get_env("SMTP_PORT", "587")),
    username: System.get_env("SMTP_USERNAME") || raise("environment variable SMTP_USERNAME is missing"),
    password: System.get_env("SMTP_PASSWORD") || raise("environment variable SMTP_PASSWORD is missing"),
    tls: smtp_tls,
    tls_options: smtp_tls_options,
    ssl: System.get_env("SMTP_SSL") in ~w(true 1),
    sockopts: if(System.get_env("SMTP_SSL") in ~w(true 1), do: smtp_tls_options, else: []),
    auth: :always,
    retries: 2

  config :get_in_touch, GetInTouchWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://bandit.hexdocs.pm/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0}
    ],
    secret_key_base: secret_key_base

  config :get_in_touch, :email,
    from_name: System.get_env("EMAIL_FROM_NAME", "get-in-touch"),
    from_address: System.get_env("EMAIL_FROM_ADDRESS") || raise("environment variable EMAIL_FROM_ADDRESS is missing"),
    # Where contact messages and booking notifications go. Unset: EMAIL_FROM_ADDRESS.
    notify_address: System.get_env("NOTIFY_EMAIL")
end
