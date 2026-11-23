defmodule GetInTouchWeb.PageControllerTest do
  use GetInTouchWeb.ConnCase, async: true

  describe "GET /" do
    test "redirects to the visitor's language", %{conn: conn} do
      conn = conn |> put_req_header("accept-language", "en-GB,en;q=0.9,de;q=0.5") |> get(~p"/")

      assert redirected_to(conn) == ~p"/en"
      assert get_resp_header(conn, "vary") == ["accept-language"]
    end

    test "redirects German and Austrian visitors to German", %{conn: conn} do
      conn = conn |> put_req_header("accept-language", "de-AT,de;q=0.9") |> get(~p"/")

      assert redirected_to(conn) == ~p"/de"
    end

    test "falls back to German for other languages or no header", %{conn: conn} do
      assert conn |> put_req_header("accept-language", "ja,fr;q=0.8") |> get(~p"/") |> redirected_to() == ~p"/de"
      assert conn |> get(~p"/") |> redirected_to() == ~p"/de"
    end
  end

  describe "GET /:locale" do
    setup do
      GetInTouch.FakeCalDAV |> start_supervised!() |> GetInTouch.FakeCalDAV.stub()
      :ok
    end

    test "renders German", %{conn: conn} do
      html = conn |> get(~p"/de") |> html_response(200)

      assert html =~ ~s(<html lang="de">)
      assert html =~ "Erstgespräch buchen"
    end

    test "renders English", %{conn: conn} do
      html = conn |> get(~p"/en") |> html_response(200)

      assert html =~ ~s(<html lang="en">)
      assert html =~ "Book an intro call"
    end

    test "an unsupported locale is a 404", %{conn: conn} do
      # Like any unknown route: Phoenix renders NoRouteError as 404 without re-raising.
      assert conn |> get("/fr") |> html_response(404) =~ "Page not found"
    end
  end
end
