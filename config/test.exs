import Config

config :get_in_touch, GetInTouch.Booking.Config,
  username: "user@example.com",
  password: "secret",
  bookable_url: "https://dav.example/cal/bookable/",
  busy_urls: "https://dav.example/cal/main/",
  meeting_url: "https://meet.example/intro",
  contact_urls: %{"de" => "https://example.com/kontakt", "en" => "https://example.com/en/contact"},
  uid_domain: "call.example.com"

# Every test has its own fake calendar: no cached slots.
config :get_in_touch, GetInTouch.Booking.SlotCache, ttl_ms: 0

# CalDAV requests go to a Req.Test stub.
config :get_in_touch, GetInTouch.CalDAV, req_options: [plug: {Req.Test, GetInTouch.CalDAV}]

config :get_in_touch, GetInTouch.Contact.Config,
  success_urls: %{"de" => "https://example.com/kontakt/danke", "en" => "https://example.com/en/contact/thanks"},
  error_urls: %{"de" => "https://example.com/kontakt/fehler", "en" => "https://example.com/en/contact/error"}

# In test we don't send emails
config :get_in_touch, GetInTouch.Mailer, adapter: Swoosh.Adapters.Test

# All test requests come from one address. A test of a limit switches it on.
config :get_in_touch, GetInTouch.RateLimiter, enabled?: false

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :get_in_touch, GetInTouchWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "Oa49I5lvXb6+yrPU1+uov9Whj0Rsm9qK0LKPhnHKe8fP1pbx/o+7fP8Qj2KB6BHT",
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

config :phoenix_test, :endpoint, GetInTouchWeb.Endpoint

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false
