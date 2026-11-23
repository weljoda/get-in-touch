defmodule GetInTouch.CalDAVTest do
  use ExUnit.Case, async: true

  alias GetInTouch.CalDAV

  doctest CalDAV

  @auth {"user@example.com", "secret"}
  @collection "https://dav.example/rpc/calendars/user@example.com/calendar~abc/"
  @from ~U[2026-12-01 00:00:00Z]
  @to ~U[2026-12-29 00:00:00Z]

  @multistatus """
  <?xml version="1.0" encoding="utf-8"?>
  <d:multistatus xmlns:d="DAV:" xmlns:s="http://sabredav.org/ns" xmlns:cal="urn:ietf:params:xml:ns:caldav">
   <d:response>
    <d:href>/rpc/calendars/user%40example.com/calendar~abc/one.ics</d:href>
    <d:propstat>
     <d:prop>
      <d:getetag>&quot;e1&quot;</d:getetag>
      <cal:calendar-data>BEGIN:VCALENDAR&#13;
  BEGIN:VEVENT&#13;
  SUMMARY:Gespräch 👋&#13;
  DTSTART:20261203T090000Z&#13;
  END:VEVENT&#13;
  END:VCALENDAR&#13;
  </cal:calendar-data>
     </d:prop>
     <d:status>HTTP/1.1 200 OK</d:status>
    </d:propstat>
   </d:response>
   <d:response>
    <d:href>/rpc/calendars/user%40example.com/calendar~abc/gone.ics</d:href>
    <d:propstat>
     <d:prop><cal:calendar-data/></d:prop>
     <d:status>HTTP/1.1 404 Not Found</d:status>
    </d:propstat>
   </d:response>
  </d:multistatus>
  """

  defp stub(fun), do: Req.Test.stub(CalDAV, fun)

  test "events/4 sends an expanding calendar-query and reads the multistatus" do
    stub(fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)

      assert conn.method == "REPORT"
      assert Plug.Conn.get_req_header(conn, "depth") == ["1"]
      assert Plug.Conn.get_req_header(conn, "authorization") == ["Basic " <> Base.encode64("user@example.com:secret")]
      assert body =~ ~s(<C:expand start="20261201T000000Z" end="20261229T000000Z"/>)
      assert body =~ ~s(<C:time-range start="20261201T000000Z" end="20261229T000000Z"/>)

      Plug.Conn.send_resp(conn, 207, @multistatus)
    end)

    assert {:ok, [resource]} = CalDAV.events(@collection, @from, @to, @auth)
    assert resource.href == "/rpc/calendars/user@example.com/calendar~abc/one.ics"
    assert resource.etag == ~s("e1")
    assert resource.data =~ "SUMMARY:Gespräch 👋"
  end

  test "events/4 reports other statuses and broken XML" do
    stub(&Plug.Conn.send_resp(&1, 401, "no"))
    assert CalDAV.events(@collection, @from, @to, @auth) == {:error, {:http_status, 401}}

    stub(&Plug.Conn.send_resp(&1, 207, "<d:multistatus"))
    assert CalDAV.events(@collection, @from, @to, @auth) == {:error, :invalid_xml}
  end

  test "an XML entity declaration is refused" do
    bomb =
      ~s(<?xml version="1.0"?><!DOCTYPE d [<!ENTITY a "aaaaaaaa">]><d:multistatus xmlns:d="DAV:">&a;</d:multistatus>)

    stub(&Plug.Conn.send_resp(&1, 207, bomb))

    assert CalDAV.events(@collection, @from, @to, @auth) == {:error, :invalid_xml}
  end

  test "create/3 puts with If-None-Match and sees an existing resource" do
    stub(fn conn ->
      assert conn.method == "PUT"
      assert Plug.Conn.get_req_header(conn, "if-none-match") == ["*"]
      assert Plug.Conn.get_req_header(conn, "content-type") == ["text/calendar; charset=utf-8"]
      Plug.Conn.send_resp(conn, 201, "")
    end)

    assert CalDAV.create(@collection <> "slot.ics", "BEGIN:VCALENDAR", @auth) == :ok

    stub(&Plug.Conn.send_resp(&1, 412, ""))
    assert CalDAV.create(@collection <> "slot.ics", "BEGIN:VCALENDAR", @auth) == {:error, :exists}
  end

  test "fetch/2 and delete/3" do
    stub(fn conn ->
      case conn.method do
        "GET" ->
          conn |> Plug.Conn.put_resp_header("etag", ~s("e2")) |> Plug.Conn.send_resp(200, "BEGIN:VCALENDAR")

        "DELETE" ->
          assert Plug.Conn.get_req_header(conn, "if-match") == [~s("e2")]
          Plug.Conn.send_resp(conn, 204, "")
      end
    end)

    assert CalDAV.fetch(@collection <> "slot.ics", @auth) == {:ok, %{data: "BEGIN:VCALENDAR", etag: ~s("e2")}}
    assert CalDAV.delete(@collection <> "slot.ics", ~s("e2"), @auth) == :ok

    stub(&Plug.Conn.send_resp(&1, 404, ""))
    assert CalDAV.fetch(@collection <> "slot.ics", @auth) == {:error, :not_found}
    assert CalDAV.delete(@collection <> "slot.ics", nil, @auth) == {:error, :not_found}

    stub(&Plug.Conn.send_resp(&1, 412, ""))
    assert CalDAV.delete(@collection <> "slot.ics", ~s("old"), @auth) == {:error, :changed}
  end
end
