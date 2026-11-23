defmodule GetInTouchWeb.RequireFeature do
  @moduledoc """
  Answers 404 for the routes of a feature that is switched off
  (`CONTACT_ENABLED=false`, `BOOKING_ENABLED=false`). Read on each request,
  like all runtime config.
  """
  @behaviour Plug

  alias GetInTouch.Booking
  alias GetInTouch.Contact

  @impl Plug
  def init(feature) when feature in [:contact, :booking], do: feature

  @impl Plug
  def call(conn, feature) do
    if enabled?(feature) do
      conn
    else
      raise Phoenix.Router.NoRouteError, conn: conn, router: GetInTouchWeb.Router
    end
  end

  defp enabled?(:contact), do: Contact.Config.fetch!().enabled?
  defp enabled?(:booking), do: Booking.Config.fetch!().enabled?
end
