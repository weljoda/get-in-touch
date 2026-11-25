defmodule GetInTouchWeb.BookingController do
  @moduledoc """
  The booking steps under `/:locale`: pick a day, pick a time, enter the
  details, confirm. Every step asks the calendars again, so a slot taken in
  the meantime is noticed early; the final write checks once more.

  The visitor's time zone travels along as `tz` parameter (see
  `GetInTouchWeb.TimeZone`). So does the optional `source` (where the visit
  came from, see `GetInTouch.Validation.source/1`), from the entry page's
  query up to the stored event. It is never shown on the pages.
  """
  use GetInTouchWeb, :controller

  alias GetInTouch.Booking
  alias GetInTouch.Booking.Request
  alias GetInTouch.Format
  alias GetInTouch.RateLimiter
  alias GetInTouch.Validation
  alias GetInTouchWeb.BookingToken
  alias GetInTouchWeb.TimeZone

  plug :assign_settings

  def index(conn, _params) do
    case Booking.slots() do
      {:ok, slots} ->
        days =
          slots
          |> Enum.group_by(&Format.local_date(&1, conn.assigns.time_zone))
          |> Enum.map(fn {date, starts} -> {date, length(starts)} end)
          |> Enum.sort_by(&elem(&1, 0), Date)

        render(conn, :index, days: days)

      {:error, _reason} ->
        calendar_error(conn)
    end
  end

  def day(conn, %{"date" => date}) do
    with {:ok, date} <- Date.from_iso8601(date),
         {:ok, slots} <- Booking.slots() do
      slots = Enum.filter(slots, &(Format.local_date(&1, conn.assigns.time_zone) == date))
      render(conn, :day, date: date, slots: slots)
    else
      {:error, :invalid_format} -> not_found(conn)
      {:error, :invalid_date} -> not_found(conn)
      {:error, _reason} -> calendar_error(conn)
    end
  end

  def new(conn, params) do
    with_free_slot(conn, params["start"], fn start ->
      render(conn, :new, start: start, form: form(%{}))
    end)
  end

  def confirm(conn, %{"booking" => params}) do
    with_free_slot(conn, params["start"], fn start ->
      case Request.new(params) do
        {:ok, request} -> render(conn, :confirm, start: start, request: request)
        {:error, fields} -> conn |> put_status(422) |> render(:new, start: start, form: form(params, fields))
      end
    end)
  end

  def create(conn, %{"booking" => params}) do
    config = conn.assigns.config

    with :allow <- RateLimiter.check(:booking, conn.remote_ip, config.rate_limit),
         {:ok, start} <- parse_start(params["start"]),
         {:ok, request} <- Request.new(params),
         {:ok, booking} <-
           Booking.book(start, request,
             locale: conn.assigns.locale,
             time_zone: conn.assigns.time_zone,
             source: conn.assigns.source
           ) do
      token = BookingToken.sign(booking)
      _sent = Booking.send_confirmation(booking, url(~p"/cancel/#{token}"))

      conn |> put_status(303) |> redirect(to: ~p"/#{conn.assigns.locale}/bookings/#{token}")
    else
      :deny ->
        conn |> put_status(429) |> render(:too_many)

      :error ->
        not_found(conn)

      {:error, fields} when is_list(fields) ->
        conn |> put_status(422) |> render(:new, start: parse_start!(params["start"]), form: form(params, fields))

      {:error, reason} when reason in [:unavailable, :taken] ->
        unavailable(conn)

      {:error, :calendar} ->
        calendar_error(conn)
    end
  end

  def show(conn, %{"token" => token}) do
    case BookingToken.verify(token) do
      {:ok, data} -> render(conn, :show, start: data.start, time_zone: data.time_zone, token: token)
      {:error, :past} -> render(conn, :past)
      {:error, :invalid} -> not_found(conn)
    end
  end

  defp with_free_slot(conn, start_param, fun) do
    with {:ok, start} <- parse_start(start_param),
         {:ok, slots} <- Booking.slots() do
      if Enum.any?(slots, &(DateTime.compare(&1, start) == :eq)), do: fun.(start), else: unavailable(conn)
    else
      :error -> not_found(conn)
      {:error, _reason} -> calendar_error(conn)
    end
  end

  defp parse_start(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, start, _offset} -> {:ok, DateTime.truncate(start, :second)}
      {:error, _reason} -> :error
    end
  end

  defp parse_start(_missing), do: :error

  defp parse_start!(value) do
    {:ok, start} = parse_start(value)
    start
  end

  defp form(params, error_fields \\ []) do
    params = Map.take(params, ~w(name email topic referral))
    Phoenix.Component.to_form(params, as: :booking, errors: Enum.map(error_fields, &{&1, {error_message(&1), []}}))
  end

  defp error_message(:name), do: gettext("Please enter your name (up to 100 characters).")
  defp error_message(:email), do: gettext("Please enter a valid email address.")
  defp error_message(:topic), do: gettext("Please keep the topic under 1000 characters.")

  defp unavailable(conn), do: conn |> put_status(409) |> render(:unavailable)

  defp calendar_error(conn), do: conn |> put_status(503) |> render(:calendar_error)

  defp not_found(conn), do: raise(Phoenix.Router.NoRouteError, conn: conn, router: GetInTouchWeb.Router)

  defp assign_settings(conn, _opts) do
    config = Booking.config()
    time_zone = TimeZone.from_param(conn.params["tz"] || get_in(conn.params, ["booking", "tz"]), config.time_zone)

    conn
    |> assign(:config, config)
    |> assign(:time_zone, time_zone)
    |> assign(:source, Validation.source(conn.params["source"] || get_in(conn.params, ["booking", "source"])))
    |> assign(:time_zones, TimeZone.options(time_zone, config.time_zone))
  end
end
