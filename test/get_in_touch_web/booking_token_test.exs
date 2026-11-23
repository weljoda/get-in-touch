defmodule GetInTouchWeb.BookingTokenTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Booking.Booking
  alias GetInTouchWeb.BookingToken

  @booking %Booking{
    start: ~U[2026-12-04 09:00:00Z],
    end: ~U[2026-12-04 09:30:00Z],
    uid: "abc@call.example.com",
    href: "https://dav.example/cal/main/x.ics",
    name: "Ada",
    email: "ada@example.com",
    locale: "en",
    time_zone: "America/New_York"
  }

  test "holds no name or email, and is valid until the slot starts" do
    token = BookingToken.sign(@booking)

    assert {:ok, data} = BookingToken.verify(token, ~U[2026-12-04 08:59:59Z])

    assert data == %{
             href: @booking.href,
             uid: @booking.uid,
             start: @booking.start,
             locale: "en",
             time_zone: "America/New_York"
           }

    refute inspect(Phoenix.Token.verify(GetInTouchWeb.Endpoint, "booking", token)) =~ "ada@example.com"

    assert BookingToken.verify(token, ~U[2026-12-04 09:00:00Z]) == {:error, :past}
  end

  test "rejects tampered tokens" do
    assert BookingToken.verify(BookingToken.sign(@booking) <> "x", ~U[2026-12-01 00:00:00Z]) == {:error, :invalid}
  end
end
