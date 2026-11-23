defmodule GetInTouchWeb.ContactLimitsTest do
  # Changes application env: not async.
  use GetInTouchWeb.ConnCase, async: false

  import Swoosh.TestAssertions

  alias GetInTouch.Contact.Config

  @form %{"name" => "Ada", "email" => "ada@example.com", "message" => "Hi", "locale" => "en"}

  defp put_app_env(key, value) do
    previous = Application.get_env(:get_in_touch, key)
    Application.put_env(:get_in_touch, key, value)
    on_exit(fn -> Application.put_env(:get_in_touch, key, previous) end)
  end

  defp post_form(conn, ip) do
    %{conn | remote_ip: ip} |> put_req_header("origin", "https://example.com") |> post(~p"/contact", @form)
  end

  test "over the per-IP limit, posts redirect to the error URL", %{conn: conn} do
    put_app_env(GetInTouch.RateLimiter, enabled?: true)
    put_app_env(Config, Keyword.put(Application.get_env(:get_in_touch, Config), :rate_limit, "2/3600"))
    ip = {192, 0, 2, Enum.random(1..254)}

    assert conn |> post_form(ip) |> redirected_to(303) =~ "/thanks"
    assert conn |> post_form(ip) |> redirected_to(303) =~ "/thanks"
    assert conn |> post_form(ip) |> redirected_to(303) == "https://example.com/en/contact/error"

    # Another client is not affected.
    assert conn |> post_form({198, 51, 100, 1}) |> redirected_to(303) =~ "/thanks"
  end

  test "IPv6 clients are limited per /64", %{conn: conn} do
    put_app_env(GetInTouch.RateLimiter, enabled?: true)
    put_app_env(Config, Keyword.put(Application.get_env(:get_in_touch, Config), :rate_limit, "1/3600"))
    prefix = Enum.random(1..0xFFFF)

    assert conn |> post_form({0x2001, 0xDB8, prefix, 1, 0, 0, 0, 1}) |> redirected_to(303) =~ "/thanks"
    assert conn |> post_form({0x2001, 0xDB8, prefix, 1, 0, 0, 0, 2}) |> redirected_to(303) =~ "/error"
  end

  test "booking switched off: its pages are 404", %{conn: conn} do
    put_app_env(GetInTouch.Booking.Config, enabled: "false")

    assert conn |> get(~p"/en") |> response(404)
    assert conn |> get(~p"/") |> response(404)
  end

  test "switched off, /contact is a 404", %{conn: conn} do
    put_app_env(Config, enabled: "false")

    assert conn |> put_req_header("origin", "https://example.com") |> post(~p"/contact", @form) |> response(404)
    assert_no_email_sent()
  end
end
