defmodule GetInTouchWeb.BookingFlowTest do
  # The booking writer is one shared process: not async.
  use GetInTouchWeb.ConnCase, async: false

  import PhoenixTest

  alias GetInTouch.FakeCalDAV
  alias GetInTouch.Format

  @zone "Europe/Vienna"

  setup do
    # A window three days ahead, 09:00–11:00 UTC: slots at 09:00, 09:45 and 10:30.
    date = Date.add(Date.utc_today(), 3)
    stamp = Calendar.strftime(date, "%Y%m%d")
    window = FakeCalDAV.event(["DTSTART:#{stamp}T090000Z", "DTEND:#{stamp}T110000Z"])
    fake = {FakeCalDAV, windows: [window]} |> start_supervised!() |> FakeCalDAV.stub(writer: true)
    first = DateTime.new!(date, ~T[09:00:00], "Etc/UTC")

    %{fake: fake, first: first, local_date: Format.local_date(first, @zone)}
  end

  defp book(conn, first, local_date, name, entry \\ "/en") do
    conn
    |> visit(entry)
    |> click_link("#day-#{Date.to_iso8601(local_date)}", Format.short_day(local_date, "en"))
    |> click_link("#slot-#{DateTime.to_unix(first)}", Format.time(first, @zone, "en"))
    |> fill_in("Name", with: name)
    |> fill_in("Email", with: "ada@example.com")
    |> fill_in("What would you like to talk about? (optional)", with: "A new website")
    |> click_button("Continue")
    |> assert_has("#booking-confirm dd", text: name)
    |> click_button("Book now")
    |> assert_has("#booking-done")
  end

  defp received_mails do
    receive do
      {:email, email} -> [email | received_mails()]
    after
      0 -> []
    end
  end

  test "book a call and cancel it", %{conn: conn, fake: fake, first: first, local_date: local_date} do
    session = book(conn, first, local_date, "Ada Lovelace")

    # The event in the calendar: named after the slot, visitor details in X- properties, no ATTENDEE.
    assert [{path, {ics, _etag}}] = Map.to_list(FakeCalDAV.resources(fake))
    assert path == "/cal/main/get-in-touch-#{Calendar.strftime(first, "%Y%m%dT%H%M%SZ")}.ics"
    assert ics =~ "X-GET-IN-TOUCH-EMAIL:ada@example.com"
    assert ics =~ "SUMMARY:Erstgespräch: Ada Lovelace"
    refute ics =~ "ATTENDEE"

    # Owner notification in German with the topic; visitor confirmation in English with the invite, without the topic.
    assert [owner, visitor] = received_mails()
    assert owner.subject =~ "Erstgespräch gebucht: Ada Lovelace"
    assert owner.text_body =~ "A new website"
    assert owner.reply_to == {"Ada Lovelace", "ada@example.com"}
    assert visitor.to == [{"Ada Lovelace", "ada@example.com"}]
    assert visitor.subject =~ "Your intro call: "
    assert visitor.text_body =~ "https://meet.example/intro"
    assert visitor.text_body =~ "/cancel/"
    refute visitor.text_body =~ "A new website"
    assert visitor.html_body =~ ~s(href="https://meet.example/intro")
    assert visitor.html_body =~ "/cancel/"
    refute visitor.html_body =~ "A new website"
    assert owner.html_body == nil
    assert [%Swoosh.Attachment{filename: "invite.ics", data: invite}] = visitor.attachments
    assert invite =~ "METHOD:REQUEST"
    assert invite =~ "ATTENDEE;CN=Ada Lovelace"

    session
    |> click_link("#cancel-link", "Cancel the call")
    |> assert_has("#cancel-confirm")
    |> click_button("Cancel the call")
    |> assert_has("#cancel-done")

    assert FakeCalDAV.resources(fake) == %{}
    assert [_owner, cancellation] = received_mails()
    assert [%Swoosh.Attachment{data: cancel_ics}] = cancellation.attachments
    assert cancel_ics =~ "METHOD:CANCEL"
    assert cancellation.html_body =~ "your intro call on"
  end

  test "the source travels from the entry page to the owner, never to the visitor", ctx do
    %{conn: conn, fake: fake, first: first, local_date: local_date} = ctx
    source = "utm_source=google; utm_campaign=a,b; ref=google.com"

    session = book(conn, first, local_date, "Ada Lovelace", "/en?" <> URI.encode_query(%{source: source <> "\r\nX"}))
    refute_has(session, "#booking-done", text: "utm_source")

    # Stored once in the description, once as property; escaped and on one line.
    assert [{_path, {ics, _etag}}] = Map.to_list(FakeCalDAV.resources(fake))
    escaped = "utm_source=google\\; utm_campaign=a\\,b\\; ref=google.com X"
    assert ics |> String.replace("\r\n ", "") |> String.contains?("Herkunft: #{escaped}")
    assert ics |> String.replace("\r\n ", "") |> String.contains?("X-GET-IN-TOUCH-SOURCE:#{escaped}")

    assert [owner, visitor] = received_mails()
    assert owner.text_body =~ "Herkunft: #{source} X\n"
    refute owner.subject =~ "utm_source"
    refute visitor.text_body =~ "utm_source"
    refute visitor.html_body =~ "utm_source"
    assert [%Swoosh.Attachment{data: invite}] = visitor.attachments
    refute invite =~ "utm_source"

    # Read back from the calendar for the owner's cancellation mail.
    session |> click_link("#cancel-link", "Cancel the call") |> click_button("Cancel the call")
    assert [owner_cancelled, cancellation] = received_mails()
    assert owner_cancelled.text_body =~ "Herkunft: #{source} X\n"
    refute cancellation.text_body =~ "utm_source"
    refute cancellation.html_body =~ "utm_source"
    assert [%Swoosh.Attachment{data: cancel_ics}] = cancellation.attachments
    refute cancel_ics =~ "utm_source"
  end

  test "the source survives the time zone picker, the back links and invalid details", ctx do
    %{conn: conn, first: first, local_date: local_date} = ctx
    day_path = "/en/days/#{Date.to_iso8601(local_date)}"

    for path <- ["/en?source=ad", day_path <> "?source=ad"] do
      html = conn |> get(path) |> html_response(200)
      assert html =~ ~s(<input type="hidden" name="source" value="ad")
    end

    html = conn |> get(day_path <> "?source=ad&tz=#{@zone}") |> html_response(200)
    assert html =~ "source=ad"
    refute html =~ ~r/>[^<]*\bad\b[^<]*</

    params = %{
      "start" => DateTime.to_iso8601(first),
      "tz" => @zone,
      "name" => "",
      "source" => "ad",
      "referral" => "Friend"
    }

    html = conn |> post(~p"/en/book", %{"booking" => params}) |> html_response(422)
    assert html =~ ~r/name="booking\[referral\]"[^>]* value="Friend"/
    assert html =~ ~s(<input type="hidden" name="booking[source]" value="ad")
    assert html =~ "source=ad"
  end

  test "the referral is shown to the visitor before booking and reaches the owner", ctx do
    %{conn: conn, fake: fake, first: first, local_date: local_date} = ctx

    session =
      conn
      |> visit("/en")
      |> click_link("#day-#{Date.to_iso8601(local_date)}", Format.short_day(local_date, "en"))
      |> click_link("#slot-#{DateTime.to_unix(first)}", Format.time(first, @zone, "en"))
      |> fill_in("Name", with: "Ada Lovelace")
      |> fill_in("Email", with: "ada@example.com")
      |> fill_in("How did you hear about us? (optional)", with: "A friend; at work")
      |> click_button("Continue")
      |> assert_has("#booking-confirm .gi-details-referral", text: "A friend; at work")
      |> click_button("Book now")
      |> assert_has("#booking-done")

    assert [{_path, {ics, _etag}}] = Map.to_list(FakeCalDAV.resources(fake))
    unfolded = String.replace(ics, "\r\n ", "")
    assert unfolded =~ "Aufmerksam geworden über: A friend\\; at work"
    assert unfolded =~ "X-GET-IN-TOUCH-REFERRAL:A friend\\; at work\r\n"

    assert [owner, visitor] = received_mails()
    assert owner.text_body =~ "Aufmerksam geworden über: A friend; at work\n"
    refute visitor.text_body =~ "A friend"

    session |> click_link("#cancel-link", "Cancel the call") |> click_button("Cancel the call")
    assert [owner_cancelled, _cancellation] = received_mails()
    assert owner_cancelled.text_body =~ "Aufmerksam geworden über: A friend; at work\n"
  end

  test "without a source the event and the owner mail have no source line", ctx do
    %{conn: conn, fake: fake, first: first, local_date: local_date} = ctx

    book(conn, first, local_date, "Ada Lovelace")

    assert [{_path, {ics, _etag}}] = Map.to_list(FakeCalDAV.resources(fake))
    refute ics =~ "Herkunft"
    refute ics =~ "X-GET-IN-TOUCH-SOURCE"
    refute ics =~ "X-GET-IN-TOUCH-REFERRAL"
    assert [owner, _visitor] = received_mails()
    refute owner.text_body =~ "Herkunft"
    refute owner.text_body =~ "Aufmerksam"
  end

  test "an old cancel link doesn't cancel a later booking of the same slot", ctx do
    %{conn: conn, fake: fake, first: first, local_date: local_date} = ctx

    first_booking = book(conn, first, local_date, "Ada Lovelace")
    [_owner, visitor] = received_mails()
    [cancel_path] = Regex.run(~r{/cancel/[\w.-]+}, visitor.text_body)

    first_booking |> click_link("#cancel-link", "Cancel the call") |> click_button("Cancel the call")
    book(build_conn(), first, local_date, "Grace Hopper")

    conn |> visit(cancel_path) |> assert_has("#cancel-already")
    assert [{_path, {ics, _etag}}] = Map.to_list(FakeCalDAV.resources(fake))
    assert ics =~ "Grace Hopper"
  end

  test "a slot taken between the steps", %{conn: conn, fake: fake, first: first} do
    params = %{"start" => DateTime.to_iso8601(first), "tz" => @zone, "name" => "Ada", "email" => "ada@example.com"}

    FakeCalDAV.put_resource(
      fake,
      "/cal/main/other.ics",
      FakeCalDAV.event(["DTSTART:#{Calendar.strftime(first, "%Y%m%dT%H%M%SZ")}", "DURATION:PT1H"])
    )

    conn = post(conn, ~p"/en/bookings", %{"booking" => params})

    assert html_response(conn, 409) =~ "This time is no longer available"
  end

  test "invalid details show the form again", %{conn: conn, first: first} do
    params = %{"start" => DateTime.to_iso8601(first), "tz" => @zone, "name" => "", "email" => "nope"}

    html = conn |> post(~p"/en/book", %{"booking" => params}) |> html_response(422)

    assert html =~ "Please enter your name"
    assert html =~ "Please enter a valid email address."
  end

  test "if no time fits, the pages point to the contact page", %{conn: conn, local_date: local_date} do
    conn
    |> visit("/en")
    |> assert_has("#other-time a[href='https://example.com/en/contact']", text: "Send a message")
    |> click_link("#day-#{Date.to_iso8601(local_date)}", Format.short_day(local_date, "en"))
    |> assert_has("#other-time", text: "None of these times work for you?")
  end

  test "times follow the tz parameter", %{conn: conn, first: first, local_date: local_date} do
    html = conn |> get(~p"/en/days/#{Date.to_iso8601(local_date)}?tz=America/New_York") |> html_response(200)

    assert html =~ Format.time(first, "America/New_York", "en")
    assert html =~ ~s(<option value="America/New_York" selected)
  end

  test "an unknown tz falls back to the booking time zone", %{conn: conn} do
    assert conn |> get(~p"/en?tz=Mars/Olympus") |> html_response(200) =~ ~s(<option value="Europe/Vienna" selected)
  end

  @tag :capture_log
  test "a calendar outage is a 503 page with the contact link", %{conn: conn, fake: fake} do
    FakeCalDAV.fail(fake)

    html = conn |> get(~p"/de") |> html_response(503)
    assert html =~ "Der Kalender ist gerade nicht erreichbar"
    assert html =~ ~s(href="https://example.com/kontakt")
  end

  test "a broken or unknown cancel link is a 404", %{conn: conn} do
    assert conn |> get(~p"/cancel/nonsense") |> html_response(404)
  end
end
