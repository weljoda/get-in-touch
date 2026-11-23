defmodule GetInTouch.Booking.Availability do
  @moduledoc """
  Free slots from the calendars: the windows from the "bookable" calendar,
  minus the busy time of the busy calendars, cut by `GetInTouch.Booking.Slots`.

  Busy time is every event that is not marked free (`TRANSP:TRANSPARENT`) or
  cancelled. Windows ignore cancelled events.
  """
  alias GetInTouch.Booking.Config
  alias GetInTouch.Booking.Slots
  alias GetInTouch.CalDAV
  alias GetInTouch.ICal

  require Logger

  @doc "All free slots from `now` to the end of the horizon."
  @spec slots(Config.t(), DateTime.t()) :: {:ok, [DateTime.t()]} | {:error, term()}
  def slots(%Config{} = config, now) do
    {earliest, latest} = range(config, now)
    slots_between(config, earliest, latest, earliest, latest)
  end

  @doc "Whether `start` is a free slot right now (asks the calendars again)."
  @spec available?(Config.t(), DateTime.t(), DateTime.t()) :: {:ok, boolean()} | {:error, term()}
  def available?(%Config{} = config, start, now) do
    {earliest, latest} = range(config, now)
    slot_end = DateTime.shift(start, minute: config.slot_minutes)

    with {:ok, slots} <- slots_between(config, start, slot_end, earliest, latest) do
      {:ok, Enum.any?(slots, &(DateTime.compare(&1, start) == :eq))}
    end
  end

  @doc """
  The earliest and latest bookable time: now plus the minimum notice, and the
  end of the last day of the horizon in the booking time zone.
  """
  @spec range(Config.t(), DateTime.t()) :: {DateTime.t(), DateTime.t()}
  def range(%Config{} = config, now) do
    earliest = DateTime.shift(now, hour: config.min_notice_hours)

    last_day = now |> DateTime.shift_zone!(config.time_zone) |> DateTime.to_date() |> Date.add(config.horizon_days)

    latest =
      last_day
      |> Date.add(1)
      |> DateTime.new(~T[00:00:00], config.time_zone)
      |> case do
        {:ok, midnight} -> midnight
        {:ambiguous, first, _second} -> first
        {:gap, _before, just_after} -> just_after
      end
      |> DateTime.shift_zone!("Etc/UTC")

    {earliest, latest}
  end

  # Windows overlapping [from, to], busy time around it (plus buffer), slots
  # limited to [earliest, latest].
  defp slots_between(config, from, to, earliest, latest) do
    buffer = config.buffer_minutes * 60

    with {:ok, windows} <- intervals(config, config.bookable_url, from, to, :windows),
         {:ok, busy} <- busy(config, DateTime.shift(from, second: -buffer), DateTime.shift(to, second: buffer)) do
      {:ok,
       Slots.compute(windows, busy,
         slot_minutes: config.slot_minutes,
         buffer_minutes: config.buffer_minutes,
         earliest: earliest,
         latest: latest
       )}
    end
  end

  defp busy(config, from, to) do
    config.busy_urls
    |> Task.async_stream(&intervals(config, &1, from, to, :busy), timeout: 30_000, on_timeout: :kill_task)
    |> Enum.reduce_while({:ok, []}, fn
      {:ok, {:ok, intervals}}, {:ok, acc} -> {:cont, {:ok, intervals ++ acc}}
      {:ok, {:error, reason}}, _acc -> {:halt, {:error, reason}}
      {:exit, reason}, _acc -> {:halt, {:error, {:timeout, reason}}}
    end)
  end

  defp intervals(config, url, from, to, kind) do
    case CalDAV.events(url, from, to, config.auth) do
      {:ok, resources} ->
        events = Enum.flat_map(resources, &ICal.events(&1.data, config.time_zone))
        warn_unexpanded(events, url)
        {:ok, for(event <- events, counts?(event, kind), do: {event.start, event.end})}

      {:error, reason} ->
        Logger.error("booking: calendar request failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp counts?(event, :windows), do: not event.cancelled?
  defp counts?(event, :busy), do: not event.cancelled? and not event.transparent?

  # After `expand` the server should return single instances. A leftover RRULE
  # means only the first occurrence is seen.
  defp warn_unexpanded(events, url) do
    if Enum.any?(events, & &1.recurring?) do
      Logger.warning("booking: #{url} returned recurring events unexpanded; only their first occurrence counts")
    end
  end
end
