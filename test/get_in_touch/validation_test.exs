defmodule GetInTouch.ValidationTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Validation

  describe "source/1" do
    test "keeps an ordinary value" do
      value = "utm_source=google; utm_medium=cpc; landing=/software-modernisierung; ref=google.com"
      assert Validation.source(value) == value
    end

    test "turns line breaks and control characters into single spaces" do
      assert Validation.source(" a\r\nBcc: x@example.com\t\u0000b  c ") == "a Bcc: x@example.com b c"
    end

    test "removes bidi controls" do
      assert Validation.source("ref=\u202Emoc.elgoog\u202C") == "ref=moc.elgoog"
    end

    test "cuts to 500 characters" do
      assert "ä" |> String.duplicate(600) |> Validation.source() |> String.length() == 500
      assert Validation.source(String.duplicate("a", 499) <> " b") == String.duplicate("a", 499)
    end

    test "is nil for missing, empty or unusable values" do
      for value <- [nil, "", " \n\t ", "\u202E", ["a"], %{"a" => "b"}, <<0xFF, 0xFE>>] do
        assert Validation.source(value) == nil
      end
    end
  end

  describe "referral/1" do
    test "cleans like source, but cuts to 100 characters" do
      assert Validation.referral(" A friend\r\nat  work ") == "A friend at work"
      assert "a" |> String.duplicate(150) |> Validation.referral() |> String.length() == 100
      assert Validation.referral("  ") == nil
      assert Validation.referral(nil) == nil
    end
  end
end
