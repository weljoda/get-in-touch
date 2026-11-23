defmodule GetInTouch.Booking.WriterTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Booking.Config
  alias GetInTouch.Booking.Request
  alias GetInTouch.Booking.Writer

  @now ~U[2026-12-01 07:00:00Z]
  @start ~U[2026-12-04 09:00:00Z]
  @request %Request{name: "Ada", email: "ada@example.com"}

  setup do
    # An own writer, so the test can run async with its own stub.
    writer = start_supervised!({Writer, name: nil})
    %{writer: writer, config: Config.fetch!()}
  end

  # Allowing the writer only works once the stub is installed.
  defp stub(ctx, put_status) do
    window = GetInTouch.FakeCalDAV.event(["DTSTART:20261204T090000Z", "DTEND:20261204T100000Z"])

    Req.Test.stub(GetInTouch.CalDAV, fn conn ->
      case {conn.method, conn.request_path =~ "bookable"} do
        {"REPORT", true} ->
          body =
            ~s(<d:multistatus xmlns:d="DAV:" xmlns:cal="urn:ietf:params:xml:ns:caldav"><d:response><d:href>/w.ics</d:href>) <>
              ~s(<d:propstat><d:prop><cal:calendar-data>#{window}</cal:calendar-data></d:prop></d:propstat></d:response></d:multistatus>)

          Plug.Conn.send_resp(conn, 207, body)

        {"REPORT", false} ->
          Plug.Conn.send_resp(conn, 207, ~s(<d:multistatus xmlns:d="DAV:"/>))

        {"PUT", _bookable?} ->
          Plug.Conn.send_resp(conn, put_status, "")
      end
    end)

    Req.Test.allow(GetInTouch.CalDAV, self(), ctx.writer)
  end

  defp book(ctx, start \\ @start) do
    Writer.book(ctx.config, start, @request, server: ctx.writer, now: @now, locale: "en", time_zone: "Europe/Vienna")
  end

  test "writes a free slot, with a random UID per booking", ctx do
    stub(ctx, 201)

    assert {:ok, first} = book(ctx)
    assert {:ok, second} = book(ctx)
    assert first.href == "https://dav.example/cal/main/get-in-touch-20261204T090000Z.ics"
    assert first.uid =~ ~r/\A[0-9a-f]{32}@call\.example\.com\z/
    assert first.uid != second.uid
  end

  @tag :capture_log
  test "the server's 412 means the slot was taken in the meantime", ctx do
    stub(ctx, 412)
    assert book(ctx) == {:error, :taken}
  end

  test "a slot that isn't free is not written", ctx do
    stub(ctx, 201)
    assert book(ctx, ~U[2026-12-04 09:15:00Z]) == {:error, :unavailable}
  end
end
