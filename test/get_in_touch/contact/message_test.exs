defmodule GetInTouch.Contact.MessageTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Contact.Message

  @valid %{"name" => " Ada Lovelace ", "email" => "ada@example.com", "message" => "Hello,\r\n\tlet's talk.\n"}

  test "trims the fields" do
    assert {:ok,
            %Message{name: "Ada Lovelace", email: "ada@example.com", message: "Hello,\r\n\tlet's talk.", locale: "en"}} =
             Message.new(@valid, "en")
  end

  test "keeps emoji and zero-width joiners" do
    assert {:ok, _message} = Message.new(%{@valid | "message" => "Hi 👨‍👩‍👧", "name" => "می‌خواهم"}, "de")
  end

  test "names every invalid field" do
    assert Message.new(%{}, "de") == {:error, [:name, :email, :message]}
    assert Message.new(%{@valid | "email" => "not an email"}, "de") == {:error, [:email]}
    assert Message.new(%{@valid | "message" => "   "}, "de") == {:error, [:message]}
  end

  test "rejects line breaks in name and email, which go into mail headers" do
    assert Message.new(%{@valid | "name" => "Ada\r\nBcc: victim@example.com"}, "de") == {:error, [:name]}
    assert Message.new(%{@valid | "email" => "ada@example.com\nBcc: x@example.com"}, "de") == {:error, [:email]}
  end

  test "rejects other control characters in the message" do
    assert Message.new(%{@valid | "message" => "Hi\u0000"}, "de") == {:error, [:message]}
  end

  test "rejects values that are too long, not strings, or not UTF-8" do
    assert Message.new(%{@valid | "name" => String.duplicate("a", 101)}, "de") == {:error, [:name]}
    assert Message.new(%{@valid | "message" => String.duplicate("a", 5001)}, "de") == {:error, [:message]}
    assert Message.new(%{@valid | "name" => ["Ada"]}, "de") == {:error, [:name]}
    assert Message.new(%{@valid | "message" => <<0xFF, 0xFE>>}, "de") == {:error, [:message]}
  end

  test "source is optional, cleaned and never a reason to reject" do
    assert {:ok, %Message{source: nil}} = Message.new(@valid, "de")
    assert {:ok, %Message{source: "a b"}} = Message.new(Map.put(@valid, "source", "a\r\nb"), "de")
    assert {:ok, %Message{source: source}} = Message.new(Map.put(@valid, "source", String.duplicate("a", 600)), "de")
    assert String.length(source) == 500
    assert {:ok, %Message{source: nil}} = Message.new(Map.put(@valid, "source", ["x"]), "de")
  end

  test "referral is optional, cleaned and never a reason to reject" do
    assert {:ok, %Message{referral: nil}} = Message.new(@valid, "de")
    assert {:ok, %Message{referral: "A friend"}} = Message.new(Map.put(@valid, "referral", " A friend "), "de")

    assert {:ok, %Message{referral: referral}} =
             Message.new(Map.put(@valid, "referral", String.duplicate("a", 150)), "de")

    assert String.length(referral) == 100
  end
end
