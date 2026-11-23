defmodule GetInTouchWeb.RequireFeature do
  @moduledoc """
  Answers 404 for the routes of a feature that is switched off
  (`CONTACT_ENABLED=false`). Read on each request, like all runtime config.
  """
  @behaviour Plug

  alias GetInTouch.Contact

  @impl Plug
  def init(feature) when feature in [:contact], do: feature

  @impl Plug
  def call(conn, :contact) do
    if Contact.Config.fetch!().enabled? do
      conn
    else
      raise Phoenix.Router.NoRouteError, conn: conn, router: GetInTouchWeb.Router
    end
  end
end
