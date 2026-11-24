defmodule GetInTouch.Booking.MailTemplates.Confirmation do
  @moduledoc "HTML body of the booking confirmation (see `GetInTouch.Booking.Mails.confirmation/3`)."
  use Gettext, backend: GetInTouchWeb.Gettext
  use MjmlEEx, mjml_template: "confirmation.mjml.eex", layout: GetInTouch.Booking.MailTemplates.Layout
end
