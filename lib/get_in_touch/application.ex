defmodule GetInTouch.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  alias GetInTouch.Booking
  alias GetInTouch.Contact
  alias GetInTouchWeb.ContentSecurityPolicy

  @impl true
  def start(_type, _args) do
    # Fail at boot, not on the first request, when the env config is invalid.
    _ = ContentSecurityPolicy.frame_ancestors!()
    _ = GetInTouchWeb.Theme.css_url!()
    _ = GetInTouchWeb.Site.fetch!()
    _ = Contact.Config.fetch!()
    _ = Booking.Config.fetch!()
    _ = GetInTouch.MailTheme.fetch!()

    children = [
      GetInTouchWeb.Telemetry,
      {Phoenix.PubSub, name: GetInTouch.PubSub},
      {GetInTouch.RateLimiter, clean_period: to_timeout(minute: 10)},
      GetInTouch.Booking.Writer,
      GetInTouch.Booking.SlotCache,
      # Start a worker by calling: GetInTouch.Worker.start_link(arg)
      # {GetInTouch.Worker, arg},
      # Start to serve requests, typically the last entry
      GetInTouchWeb.Endpoint
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: GetInTouch.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    GetInTouchWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
