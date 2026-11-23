defmodule GetInTouch.OriginTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Origin

  doctest Origin

  test "keeps a non-default port" do
    assert Origin.from_url!("https://example.com:8443/x") == "https://example.com:8443"
  end

  test "rejects what is not an absolute http(s) URL" do
    for bad <- ["/kontakt/danke", "example.com", "ftp://example.com", "mailto:a@example.com"] do
      assert_raise ArgumentError, fn -> Origin.from_url!(bad) end
    end
  end

  test "an origin in config must not have a path" do
    assert_raise ArgumentError, fn -> Origin.parse!("https://example.com/kontakt") end
  end
end
