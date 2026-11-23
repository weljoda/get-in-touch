defmodule GetInTouchWeb.DevContactController do
  @moduledoc """
  `GET /dev/contact`, in development only: a stand-in for the contact form on
  the static site, to try `POST /contact` locally. The dev config redirects
  back here, and the mail shows up in `/dev/mailbox`.
  """
  use GetInTouchWeb, :controller

  def form(conn, params) do
    render(conn, :form, result: params["result"], page_title: "Contact form (dev)")
  end
end
