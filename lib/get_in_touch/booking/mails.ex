defmodule GetInTouch.Booking.Mails do
  @moduledoc """
  The mails of a booking. To the visitor in their locale and time zone, with
  the invite or its cancellation attached; to the owner in the default locale
  and the booking time zone, with the visitor in `Reply-To`.

  The visitor's mails don't repeat the topic: someone could book with another
  person's address and put spam in the topic. They carry an HTML part (MJML
  templates in `mail_templates/`, styled by `GetInTouch.MailTheme`) and the
  same content as plain text.
  """
  use Gettext, backend: GetInTouchWeb.Gettext

  import Swoosh.Email

  alias GetInTouch.Booking.Booking
  alias GetInTouch.Booking.Config
  alias GetInTouch.Booking.Invite
  alias GetInTouch.Booking.MailTemplates
  alias GetInTouch.Format
  alias GetInTouch.MailTheme

  @doc "To the visitor: the booking with the invite."
  @spec confirmation(Booking.t(), Config.t(), String.t()) :: Swoosh.Email.t()
  def confirmation(%Booking{} = booking, %Config{} = config, cancel_url) do
    in_locale(booking.locale, fn ->
      moment = Format.datetime(booking.start, booking.time_zone, booking.locale)

      body =
        gettext(
          """
          Hello %{name},

          your intro call is booked:

          %{moment}

          %{meeting}

          The invitation for your calendar is attached.

          Can't make it? Cancel here: %{cancel_url}
          """,
          name: booking.name,
          moment: moment,
          meeting: Invite.meeting_line(config),
          cancel_url: cancel_url
        )

      title = gettext("Your intro call: %{moment}", moment: moment)

      html =
        MailTemplates.Confirmation.render(
          html_assigns(booking, title, moment,
            meeting_url: config.meeting_url,
            cancel_url: cancel_url
          )
        )

      booking
      |> to_visitor()
      |> subject(title)
      |> text_body(body)
      |> html_body(html)
      |> attachment(calendar_attachment(Invite.request(booking, config, cancel_url), "REQUEST"))
    end)
  end

  @doc "To the visitor: the booking is cancelled."
  @spec cancellation(Booking.t(), Config.t()) :: Swoosh.Email.t()
  def cancellation(%Booking{} = booking, %Config{} = config) do
    in_locale(booking.locale, fn ->
      moment = Format.datetime(booking.start, booking.time_zone, booking.locale)

      body =
        gettext(
          """
          Hello %{name},

          your intro call on %{moment} is cancelled.
          """,
          name: booking.name,
          moment: moment
        )

      title = gettext("Cancelled: intro call %{moment}", moment: moment)

      booking
      |> to_visitor()
      |> subject(title)
      |> text_body(body)
      |> html_body(MailTemplates.Cancellation.render(html_assigns(booking, title, moment)))
      |> attachment(calendar_attachment(Invite.cancel(booking, config), "CANCEL"))
    end)
  end

  @doc "To the owner: a new booking."
  @spec booked(Booking.t(), Config.t()) :: Swoosh.Email.t()
  def booked(%Booking{} = booking, %Config{} = config) do
    in_locale(owner_locale(), fn ->
      moment = Format.datetime(booking.start, config.time_zone, owner_locale())

      booking
      |> to_owner()
      |> subject(gettext("Intro call booked: %{name}, %{moment}", name: booking.name, moment: moment))
      |> text_body(owner_body(booking, moment) <> link_reminder(config))
    end)
  end

  defp link_reminder(%Config{meeting_url: nil}),
    do: "\n" <> gettext("No MEETING_URL is set: send the visitor the link for the video call.") <> "\n"

  defp link_reminder(%Config{}), do: ""

  @doc "To the owner: a booking was cancelled by the visitor."
  @spec cancelled(Booking.t(), Config.t()) :: Swoosh.Email.t()
  def cancelled(%Booking{} = booking, %Config{} = config) do
    in_locale(owner_locale(), fn ->
      moment = Format.datetime(booking.start, config.time_zone, owner_locale())

      booking
      |> to_owner()
      |> subject(gettext("Intro call cancelled: %{name}, %{moment}", name: booking.name || "?", moment: moment))
      |> text_body(owner_body(booking, moment))
    end)
  end

  defp owner_body(booking, moment) do
    """
    #{moment}

    #{gettext("Name")}: #{booking.name}
    #{gettext("Email")}: #{booking.email}
    #{gettext("Language")}: #{booking.locale}
    #{gettext("Time zone")}: #{booking.time_zone}
    #{source_line(booking.source)}
    #{booking.topic}
    """
  end

  # The empty line before the topic stays either way.
  defp source_line(nil), do: ""
  defp source_line(source), do: "#{gettext("Source")}: #{source}\n"

  # Everything in the assigns is escaped by the templates (Phoenix.HTML).
  defp html_assigns(booking, title, moment, extra \\ []) do
    [
      lang: booking.locale,
      title: title,
      preview: moment,
      theme: MailTheme.fetch!(),
      brand: Application.fetch_env!(:get_in_touch, :email)[:from_name],
      name: booking.name || "",
      moment: moment
    ] ++ extra
  end

  defp to_visitor(booking) do
    email_config = Application.fetch_env!(:get_in_touch, :email)

    new()
    |> from({email_config[:from_name], email_config[:from_address]})
    |> to({booking.name, booking.email})
  end

  defp to_owner(booking) do
    email_config = Application.fetch_env!(:get_in_touch, :email)

    mail =
      new()
      |> from({email_config[:from_name], email_config[:from_address]})
      |> to(email_config[:notify_address] || email_config[:from_address])

    if booking.email, do: reply_to(mail, {booking.name || "", booking.email}), else: mail
  end

  defp calendar_attachment(ics, method) do
    Swoosh.Attachment.new({:data, ics},
      filename: "invite.ics",
      content_type: "text/calendar; method=#{method}; charset=utf-8"
    )
  end

  defp in_locale(locale, fun), do: Gettext.with_locale(GetInTouchWeb.Gettext, locale, fun)

  defp owner_locale, do: Application.fetch_env!(:get_in_touch, GetInTouchWeb.Gettext)[:default_locale]
end
