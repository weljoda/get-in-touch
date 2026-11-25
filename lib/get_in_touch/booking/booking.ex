defmodule GetInTouch.Booking.Booking do
  @moduledoc """
  A booked call: written into the calendar, mailed to the visitor.

  `href` is the calendar resource, named after the slot, so a second booking
  of the same slot is rejected by the server. `uid` is random per booking, so
  a cancel link only ever cancels its own booking, even if the slot was
  cancelled and booked again by someone else.

  `source` is the optional, opaque note from the site about where the visit
  came from. Only the owner sees it. `referral` is the visitor's optional
  answer to "How did you hear about us?".
  """

  @enforce_keys [:start, :end, :uid, :href, :name, :email, :locale, :time_zone]
  defstruct [:start, :end, :uid, :href, :etag, :name, :email, :locale, :time_zone, :source, :referral, topic: ""]

  @type t :: %__MODULE__{
          start: DateTime.t(),
          end: DateTime.t(),
          uid: String.t(),
          href: String.t(),
          etag: String.t() | nil,
          name: String.t(),
          email: String.t(),
          locale: String.t(),
          time_zone: String.t(),
          topic: String.t(),
          source: String.t() | nil,
          referral: String.t() | nil
        }
end
