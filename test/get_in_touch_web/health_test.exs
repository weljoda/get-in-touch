defmodule GetInTouchWeb.HealthTest do
  use GetInTouchWeb.ConnCase, async: true

  test "GET /health answers 200 ok without a session", %{conn: conn} do
    conn = get(conn, "/health")

    assert response(conn, 200) == "ok"
    assert get_resp_header(conn, "cache-control") == ["no-store"]
    assert get_resp_header(conn, "set-cookie") == []
  end

  test "HEAD /health answers 200", %{conn: conn} do
    conn = head(conn, "/health")

    assert conn.status == 200
  end
end
