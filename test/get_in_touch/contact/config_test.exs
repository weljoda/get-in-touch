defmodule GetInTouch.Contact.ConfigTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Contact.Config

  @urls [
    success_urls: %{"de" => "https://example.com/kontakt/danke", "en" => "https://www.example.com/en/thanks"},
    error_urls: %{"de" => "https://example.com/kontakt/fehler", "en" => "https://www.example.com/en/error"}
  ]

  test "allowed origins default to the origins of the redirect URLs" do
    config = Config.parse!(@urls)

    assert config.enabled?
    assert config.allowed_origins == ["https://example.com", "https://www.example.com"]
    assert config.rate_limit == {5, 3_600_000}
  end

  test "takes allowed origins and rate limit from the settings" do
    config = Config.parse!(@urls ++ [allowed_origins: "https://a.example, https://b.example", rate_limit: "10/60"])

    assert config.allowed_origins == ["https://a.example", "https://b.example"]
    assert config.rate_limit == {10, 60_000}
  end

  test "switched off, nothing else is required" do
    assert %Config{enabled?: false} = Config.parse!(enabled: "false")
  end

  test "a missing URL names the environment variable" do
    raw = put_in(@urls, [:error_urls, "en"], nil)

    assert_raise ArgumentError, ~r/CONTACT_ERROR_URL_EN/, fn -> Config.parse!(raw) end
  end

  test "rejects invalid values" do
    assert_raise ArgumentError, ~r/CONTACT_ENABLED/, fn -> Config.parse!(enabled: "yes") end
    assert_raise ArgumentError, ~r/CONTACT_RATE_LIMIT/, fn -> Config.parse!(@urls ++ [rate_limit: "5 per hour"]) end
    assert_raise ArgumentError, ~r/CONTACT_RATE_LIMIT/, fn -> Config.parse!(@urls ++ [rate_limit: "0/60"]) end
    assert_raise ArgumentError, fn -> Config.parse!(put_in(@urls, [:success_urls, "de"], "/kontakt/danke")) end
  end
end
