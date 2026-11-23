defmodule GetInTouch.LocaleDataTest do
  # Only `en` ships with Localize; `de` comes from `mix localize.download_locales`.
  # A missing locale falls back to `en` without an error, so check it here.
  use ExUnit.Case, async: true

  @start DateTime.new!(~D[2026-12-03], ~T[10:00:00], "Europe/Vienna")

  test "German locale data is installed" do
    assert Localize.DateTime.to_string!(@start, locale: :de) == "03.12.2026, 10:00:00"
  end

  test "English formatting" do
    # CLDR puts a narrow no-break space (U+202F) before AM/PM.
    assert Localize.DateTime.to_string!(@start, locale: :en) == "Dec 3, 2026, 10:00:00\u202FAM"
  end
end
