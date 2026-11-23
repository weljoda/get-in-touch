defmodule GetInTouch.Booking.SlotCacheTest do
  # Uses the app's cache process and changes app env: not async.
  use ExUnit.Case, async: false

  alias GetInTouch.Booking.SlotCache

  @slots [~U[2026-12-04 09:00:00Z], ~U[2026-12-04 10:00:00Z]]

  setup do
    Application.put_env(:get_in_touch, SlotCache, ttl_ms: 60_000)
    SlotCache.clear()

    on_exit(fn ->
      Application.put_env(:get_in_touch, SlotCache, ttl_ms: 0)
      SlotCache.clear()
    end)
  end

  test "serves cached slots, dropping those below the minimum notice" do
    assert SlotCache.fetch(:key, ~U[2026-12-01 00:00:00Z], fn -> {:ok, @slots} end) == {:ok, @slots}

    assert SlotCache.fetch(:key, ~U[2026-12-04 09:30:00Z], fn -> flunk("not cached") end) ==
             {:ok, [~U[2026-12-04 10:00:00Z]]}
  end

  test "another key, a clear, or an error are not served from the cache" do
    {:ok, _slots} = SlotCache.fetch(:key, ~U[2026-12-01 00:00:00Z], fn -> {:ok, @slots} end)

    assert SlotCache.fetch(:other, ~U[2026-12-01 00:00:00Z], fn -> {:ok, []} end) == {:ok, []}
    SlotCache.clear()
    assert SlotCache.fetch(:other, ~U[2026-12-01 00:00:00Z], fn -> {:error, :down} end) == {:error, :down}
    assert SlotCache.fetch(:other, ~U[2026-12-01 00:00:00Z], fn -> {:ok, @slots} end) == {:ok, @slots}
  end
end
