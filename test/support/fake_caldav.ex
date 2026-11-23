defmodule GetInTouch.FakeCalDAV do
  @moduledoc """
  A tiny CalDAV server for tests, behind the `Req.Test` stub of
  `GetInTouch.CalDAV`: the "bookable" collection answers with fixed windows,
  every other collection stores resources (PUT with If-None-Match, GET,
  DELETE with If-Match) and answers REPORTs with them. No time-range
  filtering: the slot logic copes with extra events.
  """
  use Agent

  def start_link(opts) do
    Agent.start_link(fn -> %{windows: Keyword.get(opts, :windows, []), resources: %{}, fail?: false} end)
  end

  @doc """
  Installs the stub for the calling test. With `writer: true` also for the
  booking writer process, which only one test at a time can do (`async: false`).
  """
  def stub(agent, opts \\ []) do
    Req.Test.stub(GetInTouch.CalDAV, &handle(agent, &1))

    if opts[:writer] do
      Req.Test.allow(GetInTouch.CalDAV, self(), Process.whereis(GetInTouch.Booking.Writer))
    end

    agent
  end

  def put_resource(agent, path, ics), do: Agent.update(agent, &put_in(&1, [:resources, path], {ics, etag()}))
  def resources(agent), do: Agent.get(agent, & &1.resources)
  def fail(agent), do: Agent.update(agent, &%{&1 | fail?: true})

  @doc "One VEVENT as iCalendar text."
  def event(lines),
    do: Enum.join(["BEGIN:VCALENDAR", "BEGIN:VEVENT" | lines] ++ ["END:VEVENT", "END:VCALENDAR", ""], "\r\n")

  defp handle(agent, conn) do
    state = Agent.get(agent, & &1)

    cond do
      state.fail? -> Plug.Conn.send_resp(conn, 503, "")
      conn.method == "REPORT" -> report(conn, state)
      conn.method == "PUT" -> put(agent, conn, state)
      conn.method == "GET" -> get(conn, state)
      conn.method == "DELETE" -> delete(agent, conn, state)
    end
  end

  defp report(conn, state) do
    items =
      if conn.request_path =~ "bookable" do
        Enum.with_index(state.windows, fn ics, index -> {"#{conn.request_path}w#{index}.ics", ics, ~s("w")} end)
      else
        for {path, {ics, etag}} <- state.resources, String.starts_with?(path, conn.request_path), do: {path, ics, etag}
      end

    responses =
      Enum.map_join(items, fn {path, ics, etag} ->
        "<d:response><d:href>#{path}</d:href><d:propstat><d:prop><d:getetag>#{escape(etag)}</d:getetag>" <>
          "<cal:calendar-data>#{escape(ics)}</cal:calendar-data></d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
      end)

    Plug.Conn.send_resp(
      conn,
      207,
      ~s(<d:multistatus xmlns:d="DAV:" xmlns:cal="urn:ietf:params:xml:ns:caldav">#{responses}</d:multistatus>)
    )
  end

  defp put(agent, conn, state) do
    {:ok, body, conn} = Plug.Conn.read_body(conn)

    if Map.has_key?(state.resources, conn.request_path) and Plug.Conn.get_req_header(conn, "if-none-match") == ["*"] do
      Plug.Conn.send_resp(conn, 412, "")
    else
      put_resource(agent, conn.request_path, body)
      Plug.Conn.send_resp(conn, 201, "")
    end
  end

  defp get(conn, state) do
    case state.resources[conn.request_path] do
      {ics, etag} -> conn |> Plug.Conn.put_resp_header("etag", etag) |> Plug.Conn.send_resp(200, ics)
      nil -> Plug.Conn.send_resp(conn, 404, "")
    end
  end

  defp delete(agent, conn, state) do
    case {state.resources[conn.request_path], Plug.Conn.get_req_header(conn, "if-match")} do
      {nil, _if_match} ->
        Plug.Conn.send_resp(conn, 404, "")

      {{_ics, etag}, if_match} when if_match in [[], [etag]] ->
        Agent.update(agent, &update_in(&1, [:resources], fn resources -> Map.delete(resources, conn.request_path) end))
        Plug.Conn.send_resp(conn, 204, "")

      _changed ->
        Plug.Conn.send_resp(conn, 412, "")
    end
  end

  defp etag, do: ~s("#{System.unique_integer([:positive])}")

  defp escape(text),
    do: text |> String.replace("&", "&amp;") |> String.replace("<", "&lt;") |> String.replace(">", "&gt;")
end
