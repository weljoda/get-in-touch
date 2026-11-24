defmodule GetInTouch.Booking.ConfigTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Booking.Config

  @raw [
    username: "user@example.com",
    password: "secret",
    bookable_url: "https://dav.example/cal/bookable",
    busy_urls: "https://dav.example/cal/main/ https://dav.example/cal/team/",
    meeting_url: "https://meet.example/intro"
  ]

  test "defaults, collection URLs with a trailing slash, bookings into the first busy calendar" do
    config = Config.parse!(@raw)

    assert config.enabled?
    assert config.auth == {"user@example.com", "secret"}
    assert config.bookable_url == "https://dav.example/cal/bookable/"
    assert config.busy_urls == ["https://dav.example/cal/main/", "https://dav.example/cal/team/"]
    assert config.booking_url == "https://dav.example/cal/main/"

    assert {config.slot_minutes, config.buffer_minutes, config.min_notice_hours, config.horizon_days} ==
             {30, 15, 24, 28}

    assert config.time_zone == "Europe/Vienna"
    assert config.rate_limit == {3, 3_600_000}
  end

  test "takes the optional settings" do
    config =
      Config.parse!(
        @raw ++
          [
            booking_url: "https://dav.example/cal/bookings",
            time_zone: "America/New_York",
            slot_minutes: "45",
            buffer_minutes: "0",
            min_notice_hours: "0",
            horizon_days: "14"
          ]
      )

    assert config.booking_url == "https://dav.example/cal/bookings/"
    assert config.time_zone == "America/New_York"
    assert {config.slot_minutes, config.buffer_minutes, config.min_notice_hours, config.horizon_days} == {45, 0, 0, 14}
  end

  test "switched off, nothing else is required" do
    assert %Config{enabled?: false} = Config.parse!(enabled: "false")
  end

  test "MEETING_URL is optional" do
    assert Config.parse!(Keyword.delete(@raw, :meeting_url)).meeting_url == nil
    assert Config.parse!(Keyword.put(@raw, :meeting_url, "")).meeting_url == nil
  end

  test "missing and invalid values name the variable" do
    assert_raise ArgumentError, ~r/CALDAV_PASSWORD/, fn -> Config.parse!(Keyword.delete(@raw, :password)) end
    assert_raise ArgumentError, ~r/CALDAV_BUSY_URLS/, fn -> Config.parse!(Keyword.delete(@raw, :busy_urls)) end

    assert_raise ArgumentError, ~r/MEETING_URL/, fn ->
      Config.parse!(Keyword.put(@raw, :meeting_url, "meet.example"))
    end

    assert_raise ArgumentError, ~r/BOOKING_TIME_ZONE/, fn -> Config.parse!(@raw ++ [time_zone: "Mars/Olympus"]) end
    assert_raise ArgumentError, ~r/SLOT_MINUTES/, fn -> Config.parse!(@raw ++ [slot_minutes: "0"]) end
  end
end
