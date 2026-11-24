defmodule GetInTouch.Booking.MailTemplates.Cancellation do
  @moduledoc "HTML body of the cancellation (see `GetInTouch.Booking.Mails.cancellation/2`)."
  use Gettext, backend: GetInTouchWeb.Gettext
  use MjmlEEx, mjml_template: "cancellation.mjml.eex", layout: GetInTouch.Booking.MailTemplates.Layout
end
