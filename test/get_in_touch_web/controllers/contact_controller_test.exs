defmodule GetInTouchWeb.ContactControllerTest do
  use GetInTouchWeb.ConnCase, async: true

  import Swoosh.TestAssertions

  @origin "https://example.com"
  @form %{
    "name" => "Ada Lovelace",
    "email" => "ada@example.com",
    "message" => "Hello, let's talk.",
    "locale" => "en",
    "website" => ""
  }

  defp post_form(conn, params, origin \\ @origin) do
    conn
    |> then(&if(origin, do: put_req_header(&1, "origin", origin), else: &1))
    |> post(~p"/contact", params)
  end

  test "mails the message to the owner and redirects to the success URL", %{conn: conn} do
    conn = post_form(conn, @form)

    assert conn.status == 303
    assert redirected_to(conn, 303) == "https://example.com/en/contact/thanks"

    assert_email_sent(fn email ->
      assert email.from == {"get-in-touch (dev)", "get-in-touch@localhost"}
      assert email.to == [{"", "owner@localhost"}]
      assert email.reply_to == {"Ada Lovelace", "ada@example.com"}
      # Owner mails are in the default locale.
      assert email.subject == "Kontaktformular: Ada Lovelace"
      assert email.text_body =~ "Hello, let's talk."
      assert email.text_body =~ "Sprache: en"
    end)
  end

  test "uses the redirect URLs of the form's locale", %{conn: conn} do
    conn = post_form(conn, %{@form | "locale" => "de"})

    assert redirected_to(conn, 303) == "https://example.com/kontakt/danke"
  end

  test "an unknown locale falls back to the default", %{conn: conn} do
    conn = post_form(conn, %{@form | "locale" => "https://evil.example"})

    assert redirected_to(conn, 303) == "https://example.com/kontakt/danke"
  end

  test "invalid input redirects to the error URL and sends nothing", %{conn: conn} do
    conn = post_form(conn, %{@form | "email" => "nope"})

    assert redirected_to(conn, 303) == "https://example.com/en/contact/error"
    assert_no_email_sent()
  end

  test "a filled honeypot is dropped, but looks like success", %{conn: conn} do
    conn = post_form(conn, %{@form | "website" => "https://spam.example"})

    assert redirected_to(conn, 303) == "https://example.com/en/contact/thanks"
    assert_no_email_sent()
  end

  test "rejects posts from other origins or without an origin", %{conn: conn} do
    assert conn |> post_form(@form, "https://evil.example") |> response(403)
    assert conn |> post_form(@form, nil) |> response(403)
    assert_no_email_sent()
  end

  test "puts the source into the owner's mail as one line", %{conn: conn} do
    source = "utm_source=google; landing=/kontakt\r\nBcc: victim@example.com"
    conn = post_form(conn, Map.put(@form, "source", source))

    assert redirected_to(conn, 303) == "https://example.com/en/contact/thanks"

    assert_email_sent(fn email ->
      assert email.text_body =~ "Sprache: en\nHerkunft: utm_source=google; landing=/kontakt Bcc: victim@example.com\n"
      refute email.subject =~ "utm_source"
      assert email.headers == %{}
    end)
  end

  test "without a source there is no source line", %{conn: conn} do
    post_form(conn, Map.put(@form, "source", " "))

    assert_email_sent(fn email -> not String.contains?(email.text_body, "Herkunft") end)
  end

  test "a too long source is cut, the message still sent", %{conn: conn} do
    conn = post_form(conn, Map.put(@form, "source", String.duplicate("a", 600)))

    assert redirected_to(conn, 303) == "https://example.com/en/contact/thanks"

    assert_email_sent(fn email ->
      assert email.text_body =~ "Herkunft: #{String.duplicate("a", 500)}\n"
    end)
  end

  test "puts the referral into the owner's mail as one line, below the source", %{conn: conn} do
    params = Map.merge(@form, %{"source" => "ref=google.com", "referral" => "LinkedIn\r\nBcc: victim@example.com"})
    post_form(conn, params)

    assert_email_sent(fn email ->
      assert email.text_body =~
               "Herkunft: ref=google.com\nAufmerksam geworden über: LinkedIn Bcc: victim@example.com\n\n----"

      assert email.headers == %{}
    end)
  end

  test "without a referral there is no referral line", %{conn: conn} do
    post_form(conn, Map.put(@form, "referral", ""))

    assert_email_sent(fn email -> not String.contains?(email.text_body, "Aufmerksam") end)
  end

  test "a too long referral is cut, the message still sent", %{conn: conn} do
    conn = post_form(conn, Map.put(@form, "referral", String.duplicate("b", 150)))

    assert redirected_to(conn, 303) == "https://example.com/en/contact/thanks"

    assert_email_sent(fn email ->
      assert email.text_body =~ "Aufmerksam geworden über: #{String.duplicate("b", 100)}\n"
    end)
  end
end
