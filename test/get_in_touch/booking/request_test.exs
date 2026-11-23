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
end
