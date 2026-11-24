defmodule GetInTouchWeb.ContentSecurityPolicyTest do
  # Changes application env: not async.
  use GetInTouchWeb.ConnCase, async: false

  alias GetInTouchWeb.ContentSecurityPolicy

  defp directives(conn) do
    [csp] = get_resp_header(conn, "content-security-policy")
    csp |> String.split(";") |> Enum.map(&String.trim/1)
  end

  defp put_frame_ancestors(value) do
    previous = Application.get_env(:get_in_touch, ContentSecurityPolicy)
    Application.put_env(:get_in_touch, ContentSecurityPolicy, frame_ancestors: value)
    on_exit(fn -> Application.put_env(:get_in_touch, ContentSecurityPolicy, previous || []) end)
  end

  test "browser pages send a strict policy", %{conn: conn} do
    conn = get(conn, ~p"/")
    directives = directives(conn)

    assert "default-src 'self'" in directives
    assert "script-src 'self'" in directives
    assert "object-src 'none'" in directives
    assert "frame-ancestors 'self'" in directives
    refute Enum.any?(directives, &(&1 =~ "unsafe-inline"))
    assert get_resp_header(conn, "x-frame-options") == []
  end

  test "configured origins may frame the pages", %{conn: conn} do
    put_frame_ancestors("https://example.com, https://www.example.com")

    conn = get(conn, ~p"/")

    assert "frame-ancestors 'self' https://example.com https://www.example.com" in directives(conn)
  end

  # The booking page reads the calendar: an empty fake one.
  defp fake_calendar, do: {GetInTouch.FakeCalDAV, windows: []} |> start_supervised!() |> GetInTouch.FakeCalDAV.stub()

  test "a theme stylesheet is linked, and its origin may serve styles, fonts and images", %{conn: conn} do
    fake_calendar()
    previous = Application.get_env(:get_in_touch, GetInTouchWeb.Theme)
    Application.put_env(:get_in_touch, GetInTouchWeb.Theme, css_url: "https://example.com/css/theme.css?v=2")
    on_exit(fn -> Application.put_env(:get_in_touch, GetInTouchWeb.Theme, previous || []) end)

    conn = get(conn, ~p"/en")
    directives = directives(conn)

    assert "style-src 'self' https://example.com" in directives
    assert "font-src 'self' https://example.com" in directives
    assert "img-src 'self' data: https://example.com" in directives
    assert "script-src 'self'" in directives
    assert html_response(conn, 200) =~ ~s(<link rel="stylesheet" href="https://example.com/css/theme.css?v=2">)
  end

  test "without a theme only own styles are allowed", %{conn: conn} do
    fake_calendar()
    conn = get(conn, ~p"/en")

    assert "style-src 'self'" in directives(conn)
    refute html_response(conn, 200) =~ "theme.css"
  end

  describe "parse_frame_ancestors/1" do
    test "unset means none" do
      assert ContentSecurityPolicy.parse_frame_ancestors(nil) == []
      assert ContentSecurityPolicy.parse_frame_ancestors("  ") == []
    end

    test "accepts https origins with an optional port" do
      assert ContentSecurityPolicy.parse_frame_ancestors("https://a.example https://b.example:8443") ==
               ["https://a.example", "https://b.example:8443"]
    end

    test "rejects anything that is not an https origin" do
      for bad <- ["http://example.com", "example.com", "https://example.com/path", "https://x.com;script-src *", "*"] do
        assert_raise ArgumentError, fn -> ContentSecurityPolicy.parse_frame_ancestors(bad) end
      end
    end
  end
end
