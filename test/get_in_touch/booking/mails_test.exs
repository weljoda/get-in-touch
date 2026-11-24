defmodule GetInTouch.Booking.MailsTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Booking.Booking
  alias GetInTouch.Booking.Config
  alias GetInTouch.Booking.Mails

  @config Config.parse!(
            username: "user@example.com",
            password: "secret",
            bookable_url: "https://dav.example/cal/bookable/",
            busy_urls: "https://dav.example/cal/main/",
            meeting_url: "https://meet.example/intro?room=1&lang=de"
          )

  defp booking(name) do
    %Booking{
      start: ~U[2026-12-02 09:00:00Z],
      end: ~U[2026-12-02 09:30:00Z],
      uid: "uid@example.com",
      href: "/cal/main/x.ics",
      name: name,
      email: "ana@example.com",
      locale: "de",
      time_zone: "Europe/Vienna",
      topic: "Spam <b>topic</b>"
    }
  end

  test "the confirmation has an HTML part in the visitor's language with both links" do
    mail = Mails.confirmation(booking("Ana"), @config, "https://call.example/cancel/abc")

    assert mail.html_body =~ ~s(<html lang="de")
    assert mail.html_body =~ "Hallo Ana,"
    assert mail.html_body =~ ~s(href="https://meet.example/intro?room=1&amp;lang=de")
    assert mail.html_body =~ ~s(href="https://call.example/cancel/abc")
    assert mail.html_body =~ "Zum Videogespräch"
    assert mail.html_body =~ "prefers-color-scheme: dark"
    refute mail.html_body =~ "topic"
    # The plain-text part stays.
    assert mail.text_body =~ "https://meet.example/intro?room=1&lang=de"
  end

  test "visitor input is escaped in the HTML part" do
    name = ~S{Ana <script>alert("x")</script>}

    for mail <- [
          Mails.confirmation(booking(name), @config, "https://call.example/cancel/abc"),
          Mails.cancellation(booking(name), @config)
        ] do
      refute mail.html_body =~ "<script>"
      assert mail.html_body =~ "Ana &lt;script&gt;"
    end
  end

  test "without MEETING_URL the visitor is told the link follows, and the owner is reminded" do
    config = %{@config | meeting_url: nil}
    booking = booking("Ana")
    mail = Mails.confirmation(booking, config, "https://call.example/cancel/abc")
    note = "Den Link zum Videogespräch bekommst du vor dem Termin per Mail."

    assert mail.text_body =~ note
    assert mail.html_body =~ note
    refute mail.html_body =~ "Zum Videogespräch"
    assert [%Swoosh.Attachment{data: invite}] = mail.attachments
    refute invite =~ "LOCATION"
    assert invite =~ "Den Link zum Videogespr"

    assert Mails.booked(booking, config).text_body =~ "MEETING_URL"
    refute Mails.booked(booking, @config).text_body =~ "MEETING_URL"
  end

  test "the owner's notifications stay plain text" do
    assert Mails.booked(booking("Ana"), @config).html_body == nil
  end
end
