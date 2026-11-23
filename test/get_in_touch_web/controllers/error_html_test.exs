defmodule GetInTouchWeb.ErrorHTMLTest do
  use GetInTouchWeb.ConnCase, async: true

  import Phoenix.Template, only: [render_to_string: 4]

  test "404 in German and English" do
    html = render_to_string(GetInTouchWeb.ErrorHTML, "404", "html", [])

    assert html =~ "Seite nicht gefunden"
    assert html =~ "Page not found"
  end

  test "500 in German and English" do
    html = render_to_string(GetInTouchWeb.ErrorHTML, "500", "html", [])

    assert html =~ "Etwas ist schiefgelaufen"
    assert html =~ "Something went wrong"
  end

  test "other statuses fall back to the status message" do
    assert render_to_string(GetInTouchWeb.ErrorHTML, "418", "html", []) =~ "I&#39;m a teapot"
  end
end
