defmodule GetInTouchWeb.CancelHTML do
  @moduledoc "The pages of the cancel link."
  use GetInTouchWeb, :html

  import GetInTouchWeb.BookingHTML, only: [slot_summary: 1]

  embed_templates "cancel_html/*"
end
