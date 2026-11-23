defmodule GetInTouch.Booking.AvailabilityTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Booking.Availability
  alias GetInTouch.Booking.Config

  # Thursday 2026-12-03, 08:00 in Vienna.
  @now ~U[2026-12-03 07:00:00Z]

  defp config(overrides \\ []),
    do: :get_in_touch |> Application.get_env(Config) |> Keyword.merge(overrides) |> Config.parse!()

  defp multistatus(calendars) do
    responses =
      for {ics, index} <- Enum.with_index(calendars) do
        "<d:response><d:href>/cal/#{index}.ics</d:href><d:propstat><d:prop><cal:calendar-data>#{ics}</cal:calendar-data></d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
      end

    ~s(<d:multistatus xmlns:d="DAV:" xmlns:cal="urn:ietf:params:xml:ns:caldav">#{responses}</d:multistatus>)
  end

  defp event(lines), do: Enum.join(["BEGIN:VCALENDAR", "BEGIN:VEVENT" | lines] ++ ["END:VEVENT", "END:VCALENDAR"], "\n")

  defp stub_calendars(bookable, main) do
    Req.Test.stub(GetInTouch.CalDAV, fn conn ->
      body = if conn.request_path =~ "bookable", do: bookable, else: main
      Plug.Conn.send_resp(conn, 207, multistatus(body))
    end)
  end

  test "windows minus busy, free and cancelled events don't block" do
    stub_calendars(
      [event(["DTSTART;TZID=Europe/Vienna:20261204T100000", "DTEND;TZID=Europe/Vienna:20261204T120000"])],
      [
        event(["DTSTART:20261204T094500Z", "DTEND:20261204T100000Z"]),
        event(["DTSTART:20261204T100000Z", "DTEND:20261204T110000Z", "TRANSP:TRANSPARENT"]),
        event(["DTSTART:20261204T100000Z", "DTEND:20261204T110000Z", "STATUS:CANCELLED"])
      ]
    )

    # Window 09:00–11:00 UTC. Busy 09:45–10:00 blocks 09:45; it only touches the
    # buffer of 09:00 (08:45–09:45). The free and the cancelled event block nothing.
    assert Availability.slots(config(), @now) == {:ok, [~U[2026-12-04 09:00:00Z], ~U[2026-12-04 10:30:00Z]]}
  end

  test "minimum notice: nothing before now + 24 h" do
    stub_calendars([event(["DTSTART:20261203T090000Z", "DTEND:20261204T080000Z"])], [])

    assert {:ok, [first | _rest]} = Availability.slots(config(), @now)
    assert first == ~U[2026-12-04 07:30:00Z]
  end

  test "range ends with the last day of the horizon in the booking time zone" do
    assert Availability.range(config(horizon_days: "2"), @now) ==
             {~U[2026-12-04 07:00:00Z], ~U[2026-12-05 23:00:00Z]}
  end

  test "available?/3 asks the calendars for the one slot" do
    stub_calendars([event(["DTSTART:20261204T090000Z", "DTEND:20261204T100000Z"])], [])

    assert Availability.available?(config(), ~U[2026-12-04 09:00:00Z], @now) == {:ok, true}
    # Not on the grid of the window.
    assert Availability.available?(config(), ~U[2026-12-04 09:10:00Z], @now) == {:ok, false}
  end

  @tag :capture_log
  test "a failing calendar is an error, not an empty calendar" do
    Req.Test.stub(GetInTouch.CalDAV, &Plug.Conn.send_resp(&1, 503, ""))

    assert Availability.slots(config(), @now) == {:error, {:http_status, 503}}
  end
end
