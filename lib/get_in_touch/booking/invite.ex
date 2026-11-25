defmodule GetInTouch.Booking.Invite do
  @moduledoc """
  The iCalendar texts of a booking:

    * `stored/2`: the event in the owner's calendar. In the owner's locale, with
      the visitor's details (and the `source`, if any) in the description and
      in `X-GET-IN-TOUCH-*` properties (read back when cancelling). No `ATTENDEE`, so a server with
      CalDAV scheduling doesn't send invites of its own.
    * `request/3` and `cancel/2`: the invite (`METHOD:REQUEST`) and its
      cancellation (`METHOD:CANCEL`) mailed to the visitor, in their locale.
  """
  use Gettext, backend: GetInTouchWeb.Gettext

  alias GetInTouch.Booking.Booking
  alias GetInTouch.Booking.Config
  alias GetInTouch.ICal

  @doc "The event written into the calendar."
  @spec stored(Booking.t(), Config.t()) :: String.t()
  def stored(%Booking{} = booking, %Config{} = config) do
    Gettext.with_locale(GetInTouchWeb.Gettext, owner_locale(), fn ->
      details =
        [
          "#{gettext("Name")}: #{booking.name}",
          "#{gettext("Email")}: #{booking.email}",
          "#{gettext("Language")}: #{booking.locale}",
          "#{gettext("Time zone")}: #{booking.time_zone}"
        ] ++ source_lines(booking.source)

      description = Enum.join(details ++ ["", booking.topic], "\n")

      ICal.calendar(
        nil,
        common(booking, config) ++
          [
            {"SUMMARY", {:text, gettext("Intro call: %{name}", name: booking.name)}},
            {"DESCRIPTION", {:text, String.trim(description)}},
            {"STATUS", "CONFIRMED"},
            {"TRANSP", "OPAQUE"},
            {ICal.x_name("name"), {:text, booking.name}},
            {ICal.x_name("email"), {:text, booking.email}},
            {ICal.x_name("locale"), {:text, booking.locale}},
            {ICal.x_name("time-zone"), {:text, booking.time_zone}}
          ] ++ source_props(booking.source)
      )
    end)
  end

  @doc "The invite for the visitor."
  @spec request(Booking.t(), Config.t(), String.t()) :: String.t()
  def request(%Booking{} = booking, %Config{} = config, cancel_url) do
    Gettext.with_locale(GetInTouchWeb.Gettext, booking.locale, fn ->
      description =
        gettext("%{meeting}\n\nTo cancel: %{cancel_url}",
          meeting: meeting_line(config),
          cancel_url: cancel_url
        )

      ICal.calendar(
        "REQUEST",
        common(booking, config) ++
          visitor_parts(booking) ++
          [
            {"SEQUENCE", "0"},
            {"STATUS", "CONFIRMED"},
            {"DESCRIPTION", {:text, description}}
          ]
      )
    end)
  end

  @doc """
  The video call line of the visitor's mail and invite: the link, or without
  `MEETING_URL` the promise to send it. Call it inside the visitor's locale.
  """
  @spec meeting_line(Config.t()) :: String.t()
  def meeting_line(%Config{meeting_url: nil}),
    do: gettext("You'll get the link for the video call by mail before the call.")

  def meeting_line(%Config{meeting_url: url}), do: gettext("Video call: %{meeting_url}", meeting_url: url)

  @doc "The cancellation of the visitor's invite (same UID, higher sequence)."
  @spec cancel(Booking.t(), Config.t()) :: String.t()
  def cancel(%Booking{} = booking, %Config{} = config) do
    Gettext.with_locale(GetInTouchWeb.Gettext, booking.locale, fn ->
      ICal.calendar(
        "CANCEL",
        common(booking, config) ++ visitor_parts(booking) ++ [{"SEQUENCE", "1"}, {"STATUS", "CANCELLED"}]
      )
    end)
  end

  defp common(booking, config) do
    [
      {"UID", booking.uid},
      {"DTSTAMP", DateTime.utc_now()},
      {"DTSTART", booking.start},
      {"DTEND", booking.end}
    ] ++ if(config.meeting_url, do: [{"LOCATION", {:text, config.meeting_url}}], else: [])
  end

  defp visitor_parts(booking) do
    email_config = Application.fetch_env!(:get_in_touch, :email)

    [
      {"SUMMARY", {:text, gettext("Intro call with %{name}", name: email_config[:from_name])}},
      {"ORGANIZER", [{"CN", email_config[:from_name]}], "mailto:" <> email_config[:from_address]},
      {"ATTENDEE", [{"CN", booking.name}, {"ROLE", "REQ-PARTICIPANT"}, {"PARTSTAT", "ACCEPTED"}, {"RSVP", "FALSE"}],
       "mailto:" <> booking.email}
    ]
  end

  defp source_lines(nil), do: []
  defp source_lines(source), do: ["#{gettext("Source")}: #{source}"]

  defp source_props(nil), do: []
  defp source_props(source), do: [{ICal.x_name("source"), {:text, source}}]

  defp owner_locale, do: Application.fetch_env!(:get_in_touch, GetInTouchWeb.Gettext)[:default_locale]
end
