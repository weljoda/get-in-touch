defmodule GetInTouch.ICalTest do
  use ExUnit.Case, async: true

  alias GetInTouch.ICal
  alias GetInTouch.ICal.Event

  doctest ICal

  @zone "Europe/Vienna"

  defp calendar(event_lines) do
    Enum.join(
      ["BEGIN:VCALENDAR", "VERSION:2.0", "BEGIN:VEVENT" | event_lines] ++ ["END:VEVENT", "END:VCALENDAR", ""],
      "\r\n"
    )
  end

  defp utc(string), do: string |> DateTime.from_iso8601() |> elem(1)

  test "an expanded instance in UTC, ignoring a floating RECURRENCE-ID (Horde DAV quirk)" do
    ics = calendar(["UID:abc", "RECURRENCE-ID:20310114T040000", "DTSTART:20310114T030000Z", "DTEND:20310114T040000Z"])

    assert [%Event{uid: "abc", start: start, end: finish, all_day?: false}] = ICal.events(ics, @zone)
    assert start == utc("2031-01-14T03:00:00Z")
    assert finish == utc("2031-01-14T04:00:00Z")
  end

  test "local times with TZID, in winter and in summer" do
    winter = calendar(["DTSTART;TZID=Europe/Vienna:20261203T100000", "DTEND;TZID=Europe/Vienna:20261203T110000"])
    summer = calendar(["DTSTART;TZID=\"Europe/Vienna\":20270603T100000", "DURATION:PT1H"])

    assert [%Event{start: start}] = ICal.events(winter, @zone)
    assert start == utc("2026-12-03T09:00:00Z")
    assert [%Event{start: start, end: finish}] = ICal.events(summer, @zone)
    assert start == utc("2027-06-03T08:00:00Z")
    assert finish == utc("2027-06-03T09:00:00Z")
  end

  test "local times in the DST gap and in the repeated hour" do
    # 2027-03-28: 02:00 → 03:00 in Vienna. 02:30 does not exist: moves to 03:00 CEST.
    gap = calendar(["DTSTART;TZID=Europe/Vienna:20270328T023000", "DURATION:PT30M"])
    # 2026-10-25: 03:00 → 02:00. 02:30 happens twice: the first (CEST) counts.
    repeated = calendar(["DTSTART;TZID=Europe/Vienna:20261025T023000", "DURATION:PT30M"])

    assert [%Event{start: start}] = ICal.events(gap, @zone)
    assert start == utc("2027-03-28T01:00:00Z")
    assert [%Event{start: start}] = ICal.events(repeated, @zone)
    assert start == utc("2026-10-25T00:30:00Z")
  end

  test "unknown TZID and floating times count as the default zone" do
    windows = calendar(["DTSTART;TZID=W. Europe Standard Time:20261203T100000", "DURATION:PT1H"])
    floating = calendar(["DTSTART:20261203T100000", "DURATION:PT1H"])

    assert [%Event{start: start}] = ICal.events(windows, @zone)
    assert start == utc("2026-12-03T09:00:00Z")
    assert [%Event{start: ^start}] = ICal.events(floating, @zone)
  end

  test "all-day events cover whole days in the default zone" do
    one_day = calendar(["DTSTART;VALUE=DATE:20261224"])
    vacation = calendar(["DTSTART;VALUE=DATE:20261224", "DTEND;VALUE=DATE:20270107"])

    assert [%Event{all_day?: true, start: start, end: finish}] = ICal.events(one_day, @zone)
    assert start == utc("2026-12-23T23:00:00Z")
    assert finish == utc("2026-12-24T23:00:00Z")
    assert [%Event{end: finish}] = ICal.events(vacation, @zone)
    assert finish == utc("2027-01-06T23:00:00Z")
  end

  test "reads TRANSP, STATUS, RRULE and X-GET-IN-TOUCH properties, skips VALARM" do
    ics =
      calendar([
        "DTSTART:20261203T090000Z",
        "DTEND:20261203T100000Z",
        "TRANSP:TRANSPARENT",
        "STATUS:CANCELLED",
        "RRULE:FREQ=WEEKLY",
        "X-GET-IN-TOUCH-EMAIL:ada@example.com",
        "X-GET-IN-TOUCH-NAME:Lovelace\\, Ada",
        "BEGIN:VALARM",
        "TRIGGER:-PT15M",
        "DTSTART:19700101T000000Z",
        "END:VALARM"
      ])

    assert [event] = ICal.events(ics, @zone)
    assert event.transparent? and event.cancelled? and event.recurring?
    assert event.start == utc("2026-12-03T09:00:00Z")
    assert event.x_props == %{"email" => "ada@example.com", "name" => "Lovelace, Ada"}
  end

  test "unfolds folded lines and skips events without a valid start" do
    ics =
      calendar(["UID:very-long-", " uid@example.com", "DTSTART:20261203T09", "\t0000Z"]) <>
        calendar(["DTSTART:nonsense"])

    assert [%Event{uid: "very-long-uid@example.com"}] = ICal.events(ics, @zone)
  end

  describe "calendar/2" do
    test "writes UTC times, escaped text and folded lines that read back the same" do
      start = utc("2026-12-03T09:00:00Z")

      ics =
        ICal.calendar("REQUEST", [
          {"UID", "id@example.com"},
          {"DTSTART", start},
          {"DTEND", DateTime.shift(start, minute: 30)},
          {"SUMMARY", {:text, "Erstgespräch; mit Ada, Lovelace"}},
          {"DESCRIPTION", {:text, String.duplicate("Zeile mit Umlauten äöü 👋\n", 6)}},
          {"ORGANIZER", [{"CN", "get-in-touch: Johannes"}], "mailto:owner@example.com"},
          {ICal.x_name("email"), {:text, "ada@example.com"}},
          {ICal.x_name("source"), {:text, ~S(a\b; c,d\n)}}
        ])

      assert ics =~ "METHOD:REQUEST\r\n"
      assert ics =~ "DTSTART:20261203T090000Z\r\n"
      assert ics =~ "SUMMARY:Erstgespräch\\; mit Ada\\, Lovelace\r\n"
      assert ics =~ ~s(ORGANIZER;CN="get-in-touch: Johannes":mailto:owner@example.com)
      assert ics |> String.split("\r\n") |> Enum.all?(&(byte_size(&1) <= 75))
      assert String.valid?(ics)

      assert ics =~ ~S(X-GET-IN-TOUCH-SOURCE:a\\b\; c\,d\\n) <> "\r\n"

      assert [%Event{uid: "id@example.com", start: ^start, x_props: x_props}] = ICal.events(ics, @zone)
      assert x_props == %{"email" => "ada@example.com", "source" => ~S(a\b; c,d\n)}
    end

    test "raw values can't break out of their line" do
      ics = ICal.calendar(nil, [{"UID", "a\r\nBEGIN:VEVENT"}])

      refute ics =~ "METHOD"
      assert ics =~ "UID:aBEGIN:VEVENT\r\n"
    end
  end
end
