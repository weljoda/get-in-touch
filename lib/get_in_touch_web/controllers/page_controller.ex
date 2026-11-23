defmodule GetInTouchWeb.PageController do
  use GetInTouchWeb, :controller

  alias GetInTouchWeb.Locale

  @doc "`/`: redirects to the visitor's language."
  def redirect_to_locale(conn, _params) do
    locale = conn |> get_req_header("accept-language") |> List.first() |> Locale.from_accept_language()

    conn
    |> put_resp_header("vary", "accept-language")
    |> redirect(to: ~p"/#{locale}")
  end

  @doc "`/:locale`: start page. Becomes step 1 of the booking flow."
  def home(conn, _params) do
    render(conn, :home)
  end
end
