defmodule GetInTouch.CalDAVHTTPTest do
  # Sends real HTTP requests (no Req.Test stub) to a local server, to catch what
  # the stub can't: e.g. the HTTP client refusing a method. Changes app env.
  use ExUnit.Case, async: false

  alias GetInTouch.CalDAV

  defmodule Server do
    @moduledoc false
    @behaviour Plug

    @impl Plug
    def init(opts), do: opts

    @impl Plug
    def call(conn, _opts) do
      case conn.method do
        "REPORT" -> Plug.Conn.send_resp(conn, 207, ~s(<d:multistatus xmlns:d="DAV:"/>))
        "PUT" -> Plug.Conn.send_resp(conn, 201, "")
        "GET" -> Plug.Conn.send_resp(conn, 200, "BEGIN:VCALENDAR")
        "DELETE" -> Plug.Conn.send_resp(conn, 204, "")
      end
    end
  end

  setup do
    previous = Application.get_env(:get_in_touch, CalDAV)
    Application.put_env(:get_in_touch, CalDAV, req_options: [])
    on_exit(fn -> Application.put_env(:get_in_touch, CalDAV, previous) end)

    server = start_supervised!({Bandit, plug: Server, ip: {127, 0, 0, 1}, port: 0, startup_log: false})
    {:ok, {_ip, port}} = ThousandIsland.listener_info(server)
    %{url: "http://127.0.0.1:#{port}/cal/"}
  end

  test "all CalDAV requests go through the real HTTP client", %{url: url} do
    auth = {"user", "secret"}

    assert CalDAV.events(url, ~U[2026-12-01 00:00:00Z], ~U[2026-12-02 00:00:00Z], auth) == {:ok, []}
    assert CalDAV.create(url <> "a.ics", "BEGIN:VCALENDAR", auth) == :ok
    assert {:ok, %{data: "BEGIN:VCALENDAR"}} = CalDAV.fetch(url <> "a.ics", auth)
    assert CalDAV.delete(url <> "a.ics", nil, auth) == :ok
  end
end
