defmodule GetInTouch.Booking.Writer do
  @moduledoc """
  Writes bookings one at a time: asks the calendars whether the slot is still
  free, then creates the event. Serializing both steps closes the gap between
  checking and writing (one instance, little traffic); the `If-None-Match: *`
  of the write catches the same slot booked twice in any case.
  """
  use GenServer

  alias GetInTouch.Booking.Availability
  alias GetInTouch.Booking.Booking
  alias GetInTouch.Booking.Config
  alias GetInTouch.Booking.Invite
  alias GetInTouch.Booking.Request
  alias GetInTouch.CalDAV

  require Logger

  @doc false
  def start_link(opts), do: GenServer.start_link(__MODULE__, :ok, name: Keyword.get(opts, :name, __MODULE__))

  @doc "Books `start` for `request`."
  @spec book(Config.t(), DateTime.t(), Request.t(), keyword()) ::
          {:ok, Booking.t()} | {:error, :unavailable | :taken | :calendar}
  def book(%Config{} = config, start, %Request{} = request, opts) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:book, config, start, request, opts}, 60_000)
  end

  @impl GenServer
  def init(:ok), do: {:ok, nil}

  @impl GenServer
  def handle_call({:book, config, start, request, opts}, _from, state) do
    {:reply, do_book(config, start, request, opts), state}
  end

  defp do_book(config, start, request, opts) do
    now = Keyword.get(opts, :now, DateTime.utc_now())

    booking = %Booking{
      start: start,
      end: DateTime.shift(start, minute: config.slot_minutes),
      uid: "#{random_id()}@#{config.uid_domain}",
      href: config.booking_url <> resource_name(start),
      name: request.name,
      email: request.email,
      topic: request.topic,
      referral: request.referral,
      locale: Keyword.fetch!(opts, :locale),
      time_zone: Keyword.fetch!(opts, :time_zone),
      source: Keyword.get(opts, :source)
    }

    with {:ok, true} <- Availability.available?(config, start, now),
         :ok <- CalDAV.create(booking.href, Invite.stored(booking, config), config.auth) do
      Logger.info("booking: booked #{DateTime.to_iso8601(start)}")
      {:ok, booking}
    else
      {:ok, false} ->
        {:error, :unavailable}

      {:error, :exists} ->
        Logger.info("booking: #{DateTime.to_iso8601(start)} was taken in the meantime")
        {:error, :taken}

      {:error, reason} ->
        Logger.error("booking: writing the booking failed: #{inspect(reason)}")
        {:error, :calendar}
    end
  end

  @doc """
  The resource name of a slot: the same for every booking of that slot, so the
  server rejects a second one.

      iex> GetInTouch.Booking.Writer.resource_name(~U[2026-12-04 09:00:00Z])
      "get-in-touch-20261204T090000Z.ics"
  """
  @spec resource_name(DateTime.t()) :: String.t()
  def resource_name(start), do: "get-in-touch-#{Calendar.strftime(start, "%Y%m%dT%H%M%SZ")}.ics"

  defp random_id, do: 16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
end
