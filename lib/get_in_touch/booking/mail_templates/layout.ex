defmodule GetInTouch.Booking.MailTemplates.Layout do
  @moduledoc """
  The frame of the HTML mails to visitors: header with logo or name, the
  content, footer. Colours, logo and footer link come from `GetInTouch.MailTheme`.
  """
  use MjmlEEx.Layout, mjml_layout: "layout.mjml.eex"
end
