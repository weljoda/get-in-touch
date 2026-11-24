defmodule GetInTouchWeb.ThemeTest do
  use ExUnit.Case, async: true

  alias GetInTouchWeb.Theme

  doctest Theme

  test "unset or empty means no theme" do
    assert Theme.parse!(nil) == nil
    assert Theme.parse!("") == nil
  end

  test "rejects anything but a plain https URL" do
    for bad <- [
          "http://example.com/theme.css",
          "example.com/theme.css",
          "https://",
          "https://example.com/a.css; script-src *",
          ~S{https://example.com/a.css" onload="x},
          "https://example.com/a b.css",
          "javascript:alert(1)"
        ] do
      assert_raise ArgumentError, ~r/THEME_CSS_URL/, fn -> Theme.parse!(bad) end
    end
  end
end
