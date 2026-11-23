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

  scope "/", GetInTouchWeb do
    pipe_through :browser

    get "/", PageController, :home
  end

  # Swoosh mailbox preview in development
  if Application.compile_env(:get_in_touch, :dev_routes) do
    scope "/dev" do
      pipe_through :browser

      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
