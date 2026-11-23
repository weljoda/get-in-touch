defmodule GetInTouchWeb.RequireLocale do
  @moduledoc """
  Answers 404 for a `/:locale/…` path whose locale is not supported, before
  `Localize.Plug.PutLocale` would silently fall back to the default.
  """
  @behaviour Plug

  alias GetInTouchWeb.Locale

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(%Plug.Conn{path_params: %{"locale" => locale}} = conn, _opts) do
    if Locale.supported?(locale) do
      conn
    else
      raise Phoenix.Router.NoRouteError, conn: conn, router: GetInTouchWeb.Router
    end
  end
end
