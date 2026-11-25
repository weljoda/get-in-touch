defmodule GetInTouch.Booking do
  @moduledoc """
  Intro call booking: free slots, booking, cancelling. The calendar is the
  only store (see `docs/design.md`).
  """
  alias GetInTouch.Booking.Availability
  alias GetInTouch.Booking.Booking
  alias GetInTouch.Booking.Config
  alias GetInTouch.Booking.Mails
  alias GetInTouch.Booking.Request
  alias GetInTouch.Booking.SlotCache
  alias GetInTouch.Booking.Writer
  alias GetInTouch.CalDAV
  alias GetInTouch.ICal
  alias GetInTouch.Mailer

  require Logger

  @doc "The current settings."
  @spec config() :: Config.t()
  def config, do: Config.fetch!()

  @doc "All free slots (cached for a short time, see `GetInTouch.Booking.SlotCache`)."
  @spec slots(DateTime.t()) :: {:ok, [DateTime.t()]} | {:error, term()}
  def slots(now \\ DateTime.utc_now()) do
    config = config()
    {earliest, _latest} = Availability.range(config, now)
    SlotCache.fetch(config, earliest, fn -> Availability.slots(config, now) end)
  end

  @doc """
  Books `start`. `opts`: `:locale` and `:time_zone` of the visitor (required),
  `:source` (see `GetInTouch.Validation.source/1`), `:now`.
  """
  @spec book(DateTime.t(), Request.t(), keyword()) :: {:ok, Booking.t()} | {:error, :unavailable | :taken | :calendar}
  def book(start, %Request{} = request, opts) do
    result = Writer.book(config(), start, request, opts)
    SlotCache.clear()
    result
  end

  @doc """
  Mails the confirmation to the visitor and the notification to the owner. The
  booking stands if a mail fails: the visitor sees the details on the page.
  """
  @spec send_confirmation(Booking.t(), String.t()) :: :ok | {:error, :delivery_failed}
  def send_confirmation(%Booking{} = booking, cancel_url) do
    config = config()
    deliver(Mails.booked(booking, config), "owner notification")
    deliver(Mails.confirmation(booking, config, cancel_url), "confirmation")
  end

  @doc """
  The booking behind a cancel link: the event at `href`, if it still carries
  `uid`. `{:error, :not_found}` when it is gone or was booked again by someone
  else since.
  """
  @spec lookup(String.t(), String.t()) :: {:ok, Booking.t()} | {:error, :not_found | :calendar}
  def lookup(href, uid) do
    config = config()

    with true <- String.starts_with?(href, config.booking_url) || {:error, :not_found},
         {:ok, %{data: data, etag: etag}} <- CalDAV.fetch(href, config.auth),
         %ICal.Event{} = event <-
           Enum.find(ICal.events(data, config.time_zone), &(&1.uid == uid)) || {:error, :not_found} do
      {:ok,
       %Booking{
         start: event.start,
         end: event.end,
         uid: uid,
         href: href,
         etag: etag,
         name: event.x_props["name"],
         email: event.x_props["email"],
         locale: event.x_props["locale"] || GetInTouchWeb.Locale.default(),
         time_zone: event.x_props["time-zone"] || config.time_zone,
         source: event.x_props["source"],
         referral: event.x_props["referral"]
       }}
    else
      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        Logger.error("booking: reading the booking failed: #{inspect(reason)}")
        {:error, :calendar}
    end
  end

  @doc "Deletes the booking from the calendar and mails the cancellation."
  @spec cancel(Booking.t()) :: :ok | {:error, :not_found | :calendar}
  def cancel(%Booking{} = booking) do
    config = config()

    case CalDAV.delete(booking.href, booking.etag, config.auth) do
      :ok ->
        SlotCache.clear()
        Logger.info("booking: cancelled #{DateTime.to_iso8601(booking.start)}")
        deliver(Mails.cancelled(booking, config), "owner cancellation")
        # Without the visitor's address (e.g. the event was edited and lost it), only the owner hears of it.
        if booking.email, do: deliver(Mails.cancellation(booking, config), "cancellation")
        :ok

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        Logger.error("booking: deleting the booking failed: #{inspect(reason)}")
        {:error, :calendar}
    end
  end

  defp deliver(mail, what) do
    case Mailer.deliver(mail) do
      {:ok, _metadata} ->
        :ok

      {:error, reason} ->
        Logger.error("booking: #{what} mail failed: #{inspect(reason)}")
        {:error, :delivery_failed}
    end
  end
end
