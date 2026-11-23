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
end
