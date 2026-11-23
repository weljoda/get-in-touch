defmodule GetInTouch.Booking.SlotCache do
  @moduledoc """
  Keeps the free slots for a short time (default 30 s), so page views and
  reloads don't each send requests to the CalDAV server.

  It can't cause double bookings: the booking writer always asks the calendars
  again before it writes. Bookings and cancellations clear the cache, so the
  pages show them at once. Slots that fall below the minimum notice while
  cached are dropped on read.

  `config :get_in_touch, GetInTouch.Booking.SlotCache, ttl_ms: 0` turns it off
  (tests).
  """
  use Agent

  @default_ttl_ms 30_000

  def start_link(opts), do: Agent.start_link(fn -> nil end, name: Keyword.get(opts, :name, __MODULE__))

  @doc """
  The cached slots for `key` not before `earliest`, or the result of `fetch`
  (cached when it is `{:ok, slots}`).
  """
  @spec fetch(term(), DateTime.t(), (-> {:ok, [DateTime.t()]} | {:error, term()})) ::
          {:ok, [DateTime.t()]} | {:error, term()}
  def fetch(key, earliest, fetch) do
    now = System.monotonic_time(:millisecond)

    case Agent.get(__MODULE__, & &1) do
      {^key, expires_at, slots} when expires_at > now ->
        {:ok, Enum.reject(slots, &DateTime.before?(&1, earliest))}

      _miss ->
        with {:ok, slots} <- fetch.(), do: store(key, now, slots)
    end
  end

  defp store(key, now, slots) do
    if ttl_ms() > 0, do: Agent.update(__MODULE__, fn _old -> {key, now + ttl_ms(), slots} end)
    {:ok, slots}
  end

  @doc "Forgets the cached slots."
  @spec clear() :: :ok
  def clear, do: Agent.update(__MODULE__, fn _old -> nil end)

  defp ttl_ms, do: :get_in_touch |> Application.get_env(__MODULE__, []) |> Keyword.get(:ttl_ms, @default_ttl_ms)
end
