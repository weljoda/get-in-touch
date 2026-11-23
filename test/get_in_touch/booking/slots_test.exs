defmodule GetInTouch.Booking.SlotsTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Booking.Slots

  @options [
    slot_minutes: 30,
    buffer_minutes: 15,
    earliest: ~U[2026-12-01 00:00:00Z],
    latest: ~U[2026-12-31 00:00:00Z]
  ]

  defp times(slots), do: Enum.map(slots, &Calendar.strftime(&1, "%H:%M"))

  test "cuts a window into slots of slot + buffer" do
    window = {~U[2026-12-03 09:00:00Z], ~U[2026-12-03 11:00:00Z]}

    assert [window] |> Slots.compute([], @options) |> times() == ["09:00", "09:45", "10:30"]
  end

  test "a slot must end within its window, its buffer may reach past it" do
    window = {~U[2026-12-03 09:00:00Z], ~U[2026-12-03 10:15:00Z]}

    assert [window] |> Slots.compute([], @options) |> times() == ["09:00", "09:45"]
  end

  test "busy time blocks overlapping slots, including the buffer on both sides" do
    window = {~U[2026-12-03 09:00:00Z], ~U[2026-12-03 12:00:00Z]}
    # 09:45 needs 09:30–10:30 free; 10:30 needs 10:15–11:15 free.
    busy = [{~U[2026-12-03 10:00:00Z], ~U[2026-12-03 10:15:00Z]}]

    assert [window] |> Slots.compute(busy, @options) |> times() == ["09:00", "10:30", "11:15"]
  end

  test "busy time that just touches the buffer does not block" do
    window = {~U[2026-12-03 09:00:00Z], ~U[2026-12-03 10:00:00Z]}
    busy = [{~U[2026-12-03 08:00:00Z], ~U[2026-12-03 08:45:00Z]}, {~U[2026-12-03 09:45:00Z], ~U[2026-12-03 10:00:00Z]}]

    assert [window] |> Slots.compute(busy, @options) |> times() == ["09:00"]
  end

  test "an all-day busy event blocks the whole day" do
    windows = [
      {~U[2026-12-24 09:00:00Z], ~U[2026-12-24 11:00:00Z]},
      {~U[2026-12-28 09:00:00Z], ~U[2026-12-28 09:30:00Z]}
    ]

    busy = [{~U[2026-12-23 23:00:00Z], ~U[2026-12-24 23:00:00Z]}]

    assert Slots.compute(windows, busy, @options) == [~U[2026-12-28 09:00:00Z]]
  end

  test "respects earliest and latest" do
    window = {~U[2026-12-03 09:00:00Z], ~U[2026-12-03 12:00:00Z]}
    options = Keyword.merge(@options, earliest: ~U[2026-12-03 09:30:00Z], latest: ~U[2026-12-03 11:00:00Z])

    # 10:30 ends exactly at `latest`.
    assert [window] |> Slots.compute([], options) |> times() == ["09:45", "10:30"]

    assert [window] |> Slots.compute([], Keyword.put(options, :latest, ~U[2026-12-03 10:59:00Z])) |> times() == [
             "09:45"
           ]
  end

  test "overlapping windows don't offer overlapping slots" do
    # Grids: 09:00 from the first window, 09:30 and 10:15 from the second.
    windows = [
      {~U[2026-12-03 09:00:00Z], ~U[2026-12-03 10:00:00Z]},
      {~U[2026-12-03 09:30:00Z], ~U[2026-12-03 11:00:00Z]}
    ]

    assert windows |> Slots.compute([], @options) |> times() == ["09:00", "10:15"]
  end

  test "zero buffer packs slots back to back" do
    window = {~U[2026-12-03 09:00:00Z], ~U[2026-12-03 10:00:00Z]}

    assert [window] |> Slots.compute([], Keyword.put(@options, :buffer_minutes, 0)) |> times() == ["09:00", "09:30"]
  end
end
