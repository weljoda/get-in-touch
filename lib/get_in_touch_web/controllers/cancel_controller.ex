defmodule GetInTouchWeb.CancelController do
  @moduledoc """
  `/cancel/:token`: the link in the confirmation mail. `GET` asks, `POST`
  cancels: mail scanners and link previews open links, and must not cancel.

  The page speaks the visitor's language from the token. A booking that is
  gone, or was booked again by someone else since, counts as cancelled.
  """
  use GetInTouchWeb, :controller

  alias GetInTouch.Booking
  alias GetInTouchWeb.BookingToken

  def edit(conn, %{"token" => token}) do
    with_booking(conn, token, fn conn, booking ->
      render(conn, :edit, booking: booking, token: token)
    end)
  end

  def delete(conn, %{"token" => token}) do
    with_booking(conn, token, fn conn, booking ->
      case Booking.cancel(booking) do
        :ok -> render(conn, :cancelled, booking: booking)
        {:error, :not_found} -> render(conn, :already_cancelled)
        {:error, :calendar} -> calendar_error(conn)
      end
    end)
  end

  defp with_booking(conn, token, fun) do
    case BookingToken.verify(token) do
      {:ok, data} ->
        conn = put_locale(conn, data.locale)

        case Booking.lookup(data.href, data.uid) do
          {:ok, booking} -> fun.(conn, %{booking | time_zone: data.time_zone, locale: data.locale})
          {:error, :not_found} -> render(conn, :already_cancelled)
          {:error, :calendar} -> calendar_error(conn)
        end

      {:error, :past} ->
        render(conn, :past)

      {:error, :invalid} ->
        raise Phoenix.Router.NoRouteError, conn: conn, router: GetInTouchWeb.Router
    end
  end

  defp put_locale(conn, locale) do
    locale = if GetInTouchWeb.Locale.supported?(locale), do: locale, else: GetInTouchWeb.Locale.default()
    Gettext.put_locale(GetInTouchWeb.Gettext, locale)
    _previous = Localize.put_locale(locale)
    assign(conn, :locale, locale)
  end

  defp calendar_error(conn),
    do: conn |> put_status(503) |> put_view(GetInTouchWeb.BookingHTML) |> render(:calendar_error)
end
