defmodule GetInTouchWeb.SiteTest do
  # Changes application env: not async.
  use GetInTouchWeb.ConnCase, async: false

  alias GetInTouch.FakeCalDAV
  alias GetInTouchWeb.Site

  @raw [
    url: "https://example.com/",
    logo_url: "https://cdn.example.net/logo.svg",
    imprint: %{"de" => "https://example.com/impressum", "en" => "https://example.com/en/imprint"},
    privacy: %{"de" => "https://example.com/datenschutz", "en" => ""},
    terms: %{"de" => "https://example.com/agb"}
  ]

  defp put_site(raw) do
    previous = Application.get_env(:get_in_touch, Site)
    Application.put_env(:get_in_touch, Site, raw)
    on_exit(fn -> Application.put_env(:get_in_touch, Site, previous || []) end)
  end

  # The booking page reads the calendar: an empty fake one.
  setup do
    {FakeCalDAV, windows: []} |> start_supervised!() |> FakeCalDAV.stub()
    :ok
  end

  test "parses the settings; legal links only where set, in a fixed order" do
    site = Site.parse!(@raw)

    assert Site.host(site) == "example.com"

    assert [
             {"footer-imprint", _imprint, "https://example.com/impressum"},
             {"footer-privacy", _privacy, _url},
             {"footer-terms", _terms, "https://example.com/agb"}
           ] =
             Site.legal_links(site, "de")

    assert [{"footer-imprint", _label, "https://example.com/en/imprint"}] = Site.legal_links(site, "en")
    assert Site.legal_links(Site.parse!([]), "de") == []
  end

  test "rejects invalid URLs, naming the variable" do
    assert_raise ArgumentError, ~r/SITE_URL/, fn -> Site.parse!(url: "example.com") end
    assert_raise ArgumentError, ~r/IMPRINT_URL_EN/, fn -> Site.parse!(imprint: %{"en" => "javascript:alert(1)"}) end
    assert_raise ArgumentError, ~r/SITE_LOGO_URL/, fn -> Site.parse!(logo_url: "http://example.com/logo.svg") end

    assert_raise ArgumentError, ~r/SITE_LOGO_URL/, fn ->
      Site.parse!(logo_url: ~S{https://example.com/l.svg" onerror="x})
    end
  end

  test "pages link the logo to the homepage and the legal pages in the page's language", %{conn: conn} do
    put_site(@raw)

    conn = get(conn, ~p"/en")
    html = html_response(conn, 200)

    assert html =~ ~s(<a id="site-link" href="https://example.com/" class="gi-brand" aria-label="Back to example.com">)
    assert html =~ ~s(<img src="https://cdn.example.net/logo.svg" alt="" class="gi-brand-logo">)
    assert html =~ ~s(<a id="footer-imprint" href="https://example.com/en/imprint" class="gi-footer-link">Imprint</a>)
    refute html =~ "footer-privacy"
    refute html =~ "footer-terms"

    [csp] = get_resp_header(conn, "content-security-policy")
    assert csp =~ "img-src 'self' data: https://cdn.example.net;"

    html = conn |> recycle() |> get(~p"/de") |> html_response(200)
    assert html =~ ~s(id="footer-terms" href="https://example.com/agb" class="gi-footer-link">AGB</a>)
    assert html =~ ">Datenschutz</a>"
  end

  test "without settings: no brand link, no footer, the host as text without a logo", %{conn: conn} do
    put_site([])
    html = conn |> get(~p"/en") |> html_response(200)
    refute html =~ "gi-brand"
    refute html =~ "gi-footer"

    put_site(url: "https://example.com")
    html = build_conn() |> get(~p"/en") |> html_response(200)
    assert html =~ ~s(<span class="gi-brand-name">example.com</span>)
  end
end
