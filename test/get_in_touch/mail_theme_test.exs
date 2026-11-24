defmodule GetInTouch.MailThemeTest do
  use ExUnit.Case, async: true

  alias GetInTouch.MailTheme

  test "defaults: light and dark palettes, accent = text colour, no logo, no footer link" do
    theme = MailTheme.parse!([])

    assert theme.light.background == "#f4f4f5"
    assert theme.dark.background == "#0a0b0f"
    assert theme.light.accent == theme.light.text
    assert theme.dark.accent == theme.dark.text
    assert theme.light.on_accent == "#ffffff"
    assert theme.dark.on_accent == "#0a0b0f"
    assert {theme.logo_url, theme.footer_url, theme.footer_label} == {nil, nil, nil}
  end

  test "takes the optional settings" do
    theme =
      MailTheme.parse!(
        accent_color: "#7AA2D4",
        logo_url: "https://example.com/logo.png",
        footer_url: "https://www.example.com/"
      )

    assert theme.light.accent == "#7aa2d4"
    assert theme.dark.accent == "#7aa2d4"
    assert theme.logo_url == "https://example.com/logo.png"
    assert theme.footer_label == "www.example.com"
  end

  test "keeps text on the accent and labels readable" do
    light_accent = MailTheme.parse!(accent_color: "#7aa2d4")
    # Dark text on a light accent; the label is too light for a white card, fine on the dark one.
    assert light_accent.light.on_accent == "#0a0b0f"
    assert light_accent.light.label == light_accent.light.text
    assert light_accent.dark.label == "#7aa2d4"

    dark_accent = MailTheme.parse!(accent_color: "#1e3a8a")
    assert dark_accent.light.on_accent == "#ffffff"
    assert dark_accent.light.label == "#1e3a8a"
    assert dark_accent.dark.label == dark_accent.dark.text
  end

  test "rejects values that could break out of an HTML attribute" do
    for raw <- [
          [accent_color: "red"],
          [accent_color: ~S{#7aa2d4" onload="x}],
          [logo_url: "http://example.com/logo.png"],
          [logo_url: "javascript:alert(1)"],
          [footer_url: "not a url"]
        ] do
      assert_raise ArgumentError, fn -> MailTheme.parse!(raw) end
    end
  end
end
