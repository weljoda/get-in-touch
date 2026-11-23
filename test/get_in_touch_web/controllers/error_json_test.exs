defmodule GetInTouchWeb.ErrorJSONTest do
  use GetInTouchWeb.ConnCase, async: true

  test "renders 404" do
    assert GetInTouchWeb.ErrorJSON.render("404.json", %{}) == %{errors: %{detail: "Not Found"}}
  end

  test "renders 500" do
    assert GetInTouchWeb.ErrorJSON.render("500.json", %{}) ==
             %{errors: %{detail: "Internal Server Error"}}
  end
end
