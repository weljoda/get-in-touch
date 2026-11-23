defmodule GetInTouchWeb.PageController do
  use GetInTouchWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
