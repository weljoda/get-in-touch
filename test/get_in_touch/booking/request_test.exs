defmodule GetInTouch.Booking.RequestTest do
  use ExUnit.Case, async: true

  alias GetInTouch.Booking.Request

  test "the topic is optional" do
    assert Request.new(%{"name" => " Ada ", "email" => "ada@example.com"}) ==
             {:ok, %Request{name: "Ada", email: "ada@example.com", topic: ""}}
  end

  test "names every invalid field" do
    assert Request.new(%{"name" => "A\nB", "email" => "x", "topic" => String.duplicate("a", 1001)}) ==
             {:error, [:name, :email, :topic]}
  end

  test "the referral is optional, cleaned and never a reason to reject" do
    params = %{"name" => "Ada", "email" => "ada@example.com"}

    assert {:ok, %Request{referral: nil}} = Request.new(params)
    assert {:ok, %Request{referral: "A friend"}} = Request.new(Map.put(params, "referral", " A\r\nfriend\n"))
    assert {:ok, %Request{referral: referral}} = Request.new(Map.put(params, "referral", String.duplicate("a", 150)))
    assert String.length(referral) == 100
  end
end
