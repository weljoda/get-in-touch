defmodule GetInTouch.Contact.Notification do
  @moduledoc """
  The mail that delivers a contact message to the site owner.

  Sent from and to the owner's own addresses (`EMAIL_FROM_ADDRESS`,
  `NOTIFY_EMAIL`), so SPF, DKIM and DMARC stay clean, with the visitor in
  `Reply-To`, so a reply goes to them. In the app's default locale: the owner
  reads it, the visitor's locale is named in the body.
  """
  use Gettext, backend: GetInTouchWeb.Gettext

  import Swoosh.Email

  alias GetInTouch.Contact.Message

  @doc "Builds the mail for `message`."
  @spec build(Message.t()) :: Swoosh.Email.t()
  def build(%Message{} = message) do
    email_config = Application.fetch_env!(:get_in_touch, :email)

    Gettext.with_locale(GetInTouchWeb.Gettext, owner_locale(), fn ->
      new()
      |> from({email_config[:from_name], email_config[:from_address]})
      |> to(email_config[:notify_address] || email_config[:from_address])
      |> reply_to({message.name, message.email})
      |> subject(gettext("Contact form: %{name}", name: message.name))
      |> text_body(body(message))
    end)
  end

  defp body(message) do
    """
    #{gettext("New message from the contact form.")}

    #{gettext("Name")}: #{message.name}
    #{gettext("Email")}: #{message.email}
    #{gettext("Language")}: #{message.locale}
    #{optional_lines(message)}
    ----

    #{message.message}

    ----
    #{gettext("Replying to this mail answers %{name}.", name: message.name)}
    """
  end

  # Source and referral, if any. The empty line before the message stays either way.
  defp optional_lines(message) do
    for {label, value} <- [{gettext("Source"), message.source}, {gettext("Heard about us via"), message.referral}],
        value,
        into: "",
        do: "#{label}: #{value}\n"
  end

  defp owner_locale, do: Application.fetch_env!(:get_in_touch, GetInTouchWeb.Gettext)[:default_locale]
end
