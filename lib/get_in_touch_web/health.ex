defmodule GetInTouchWeb.Health do
  @moduledoc """
  Answers `GET /health` with `200 ok`, early in the endpoint: no session,
  router or log line.

  The container healthcheck (Coolify) calls it. The service has no database,
  so an answer means the app is up. `force_ssl` lets the path through
  (`config/prod.exs`), so the check works over plain HTTP inside the container.
  """
  @behaviour Plug

  import Plug.Conn

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(%Plug.Conn{method: method, path_info: ["health"]} = conn, _opts) when method in ["GET", "HEAD"] do
    conn
    |> put_resp_content_type("text/plain")
    |> put_resp_header("cache-control", "no-store")
    |> send_resp(200, "ok")
    |> halt()
  end

  def call(conn, _opts), do: conn
end
