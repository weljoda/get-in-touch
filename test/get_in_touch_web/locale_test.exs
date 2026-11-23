defmodule GetInTouchWeb.LocaleTest do
  use ExUnit.Case, async: true

  doctest GetInTouchWeb.Locale

  test "every locale has a translation for every message" do
    for locale <- GetInTouchWeb.Locale.supported(),
        locale != "en",
        po <- Path.wildcard("priv/gettext/#{locale}/LC_MESSAGES/*.po"),
        %Expo.Message.Singular{} = message <- Expo.PO.parse_file!(po).messages do
      assert Enum.join(message.msgstr) != "",
             "#{po}: no translation for #{inspect(Enum.join(message.msgid))}"
    end
  end
end
