defmodule GetInTouch.ICal.Event do
  @moduledoc """
  The parts of a `VEVENT` the service reads, with times resolved to UTC.

  `x_props` holds the `X-GET-IN-TOUCH-*` properties the service writes into its
  own bookings (keys without the prefix, lowercase: `"email"`, `"name"`, …).
  """

  @enforce_keys [:start, :end]
  defstruct [
    :uid,
    :start,
    :end,
    all_day?: false,
    transparent?: false,
    cancelled?: false,
    recurring?: false,
    x_props: %{}
  ]

  @type t :: %__MODULE__{
          uid: String.t() | nil,
          start: DateTime.t(),
          end: DateTime.t(),
          all_day?: boolean(),
          transparent?: boolean(),
          cancelled?: boolean(),
          recurring?: boolean(),
          x_props: %{String.t() => String.t()}
        }
end
