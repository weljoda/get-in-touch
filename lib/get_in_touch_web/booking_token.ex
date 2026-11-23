defmodule GetInTouchWeb.BookingToken do
  @moduledoc """
  The signed token in the confirmation and cancel links. It holds the event's
  href and UID, the slot start, the visitor's locale and time zone: no name or
  email. Signed with `secret_key_base`, which must stay the same across
  deploys, or old links stop working.

  Valid until the slot starts.
  """
  alias GetInTouch.Booking.Booking

  @salt "booking"
  # Slots are at most the horizon ahead; the real limit is the slot start.
  @max_age 366 * 24 * 60 * 60

  @type data :: %{href: String.t(), uid: String.t(), start: DateTime.t(), locale: String.t(), time_zone: String.t()}

  @doc "The token for `booking`."
  @spec sign(Booking.t()) :: String.t()
  def sign(%Booking{} = booking) do
    Phoenix.Token.sign(GetInTouchWeb.Endpoint, @salt, %{
      "h" => booking.href,
      "u" => booking.uid,
      "s" => DateTime.to_unix(booking.start),
      "l" => booking.locale,
      "z" => booking.time_zone
    })
  end

  @doc "The data of a token; `{:error, :past}` once the slot has started."
  @spec verify(String.t(), DateTime.t()) :: {:ok, data()} | {:error, :invalid | :past}
  def verify(token, now \\ DateTime.utc_now()) do
    case Phoenix.Token.verify(GetInTouchWeb.Endpoint, @salt, token, max_age: @max_age) do
      {:ok, %{"h" => href, "u" => uid, "s" => start, "l" => locale, "z" => time_zone}} ->
        start = DateTime.from_unix!(start)

        if DateTime.after?(start, now),
          do: {:ok, %{href: href, uid: uid, start: start, locale: locale, time_zone: time_zone}},
          else: {:error, :past}

      _invalid ->
        {:error, :invalid}
    end
  end
end
