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

  # Booking pages: /de/…, /en/…. An unsupported locale is a 404.
  pipeline :localized do
    plug GetInTouchWeb.RequireLocale
    plug Localize.Plug.PutLocale, from: [:path], gettext: GetInTouchWeb.Gettext
    plug :assign_locale
  end

  scope "/", GetInTouchWeb do
    pipe_through :browser

    get "/", PageController, :redirect_to_locale
  end

  scope "/:locale", GetInTouchWeb do
    pipe_through [:browser, :localized]

    get "/", PageController, :home
  end

  # Swoosh mailbox preview in development
  if Application.compile_env(:get_in_touch, :dev_routes) do
    scope "/dev" do
      pipe_through :browser

      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  defp assign_locale(conn, _opts), do: assign(conn, :locale, conn.path_params["locale"])
end
