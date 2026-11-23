defmodule GetInTouchWeb.Router do
  use GetInTouchWeb, :router

  # The CSP is set by GetInTouchWeb.ContentSecurityPolicy (configurable framing),
  # which Sobelow's check cannot see.
  # sobelow_skip ["Config.CSP"]
  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {GetInTouchWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug GetInTouchWeb.ContentSecurityPolicy
  end

  pipeline :booking do
    plug GetInTouchWeb.RequireFeature, :booking
  end

  # Booking pages: /de/…, /en/…. An unsupported locale is a 404.
  pipeline :localized do
    plug GetInTouchWeb.RequireLocale
    plug Localize.Plug.PutLocale, from: [:path], gettext: GetInTouchWeb.Gettext
    plug :assign_locale
  end

  # The contact form is posted from the static site, another origin: there is
  # no session and no CSRF token to check. The Origin check, the honeypot and
  # the per-IP rate limit protect it instead (GetInTouchWeb.ContactController).
  # A forged post could only send a message to the site owner, which anyone can.
  # The CSP is set by GetInTouchWeb.ContentSecurityPolicy, as for :browser.
  # sobelow_skip ["Config.CSRF", "Config.CSP"]
  pipeline :contact do
    plug :accepts, ["html"]
    plug :put_secure_browser_headers
    plug GetInTouchWeb.ContentSecurityPolicy
    plug GetInTouchWeb.RequireFeature, :contact
  end

  scope "/", GetInTouchWeb do
    pipe_through [:browser, :booking]

    get "/", PageController, :redirect_to_locale
    get "/cancel/:token", CancelController, :edit
    post "/cancel/:token", CancelController, :delete
  end

  scope "/", GetInTouchWeb do
    pipe_through :contact

    post "/contact", ContactController, :create
  end

  scope "/:locale", GetInTouchWeb do
    pipe_through [:browser, :booking, :localized]

    get "/", BookingController, :index
    get "/days/:date", BookingController, :day
    get "/book", BookingController, :new
    post "/book", BookingController, :confirm
    post "/bookings", BookingController, :create
    get "/bookings/:token", BookingController, :show
  end

  # Development only: the Swoosh mailbox and a stand-in for the static site's contact form
  if Application.compile_env(:get_in_touch, :dev_routes) do
    scope "/dev" do
      pipe_through :browser

      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end

    scope "/dev", GetInTouchWeb do
      pipe_through :browser

      get "/contact", DevContactController, :form
    end
  end

  defp assign_locale(conn, _opts), do: assign(conn, :locale, conn.path_params["locale"])
end
