defmodule GetInTouch.Booking.Slots do
  @moduledoc """
  Cuts bookable windows into slots. Pure: no calendar access, no clock.

  Within each window, slots start at the window start and follow each other
  every `slot + buffer`, so the times stay predictable (10:00, 10:45, 11:30).
  A slot is offered when

    * it ends within its window,
    * it starts at or after `earliest` (now plus the minimum notice) and ends
      by `latest` (end of the booking horizon),
    * no busy time overlaps it, including the buffer before and after it,
    * it doesn't overlap a slot already offered (from an overlapping window).
  """

  @type interval :: {DateTime.t(), DateTime.t()}

  @doc """
  The slot starts, in order. `options`: `:slot_minutes`, `:buffer_minutes`,
  `:earliest`, `:latest`.
  """
  @spec compute([interval()], [interval()], keyword()) :: [DateTime.t()]
  def compute(windows, busy, options) do
    slot = Keyword.fetch!(options, :slot_minutes) * 60
    buffer = Keyword.fetch!(options, :buffer_minutes) * 60
    earliest = Keyword.fetch!(options, :earliest)
    latest = Keyword.fetch!(options, :latest)

    windows
    |> Enum.sort_by(&elem(&1, 0), DateTime)
    |> Enum.flat_map(&candidates(&1, slot, buffer))
    |> Enum.filter(fn start ->
      DateTime.compare(start, earliest) != :lt and DateTime.compare(DateTime.shift(start, second: slot), latest) != :gt and
        free?(start, slot, buffer, busy)
    end)
    |> Enum.sort(DateTime)
    |> drop_overlapping(slot + buffer)
  end

  defp candidates({window_start, window_end}, slot, buffer) do
    window_start
    |> Stream.iterate(&DateTime.shift(&1, second: slot + buffer))
    |> Enum.take_while(&(DateTime.compare(DateTime.shift(&1, second: slot), window_end) != :gt))
  end

  defp free?(start, slot, buffer, busy) do
    from = DateTime.shift(start, second: -buffer)
    to = DateTime.shift(start, second: slot + buffer)

    not Enum.any?(busy, fn {busy_start, busy_end} ->
      DateTime.before?(busy_start, to) and DateTime.before?(from, busy_end)
    end)
  end

  defp drop_overlapping(starts, distance) do
    starts
    |> Enum.reduce([], fn
      start, [previous | _rest] = kept ->
        if DateTime.diff(start, previous) >= distance, do: [start | kept], else: kept

      start, [] ->
        [start]
    end)
    |> Enum.reverse()
  end
end
