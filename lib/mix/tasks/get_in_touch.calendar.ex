defmodule Mix.Tasks.GetInTouch.Calendar do
  @shortdoc "Shows what the service reads from the CalDAV calendars"
  @moduledoc """
  Reads the calendars with the booking settings from the environment and
  prints the windows, the busy time and the resulting free slots, in the
  booking time zone. For checking a CalDAV server, e.g. recurring events
  across a DST change and all-day events.

      CALDAV_USERNAME=… CALDAV_PASSWORD=… CALDAV_BOOKABLE_URL=… \\
      CALDAV_BUSY_URLS=… MEETING_URL=… mix get_in_touch.calendar

  Nothing is written.
  """
  use Mix.Task

  alias GetInTouch.Booking.Availability
  alias GetInTouch.Booking.Config
  alias GetInTouch.CalDAV
  alias GetInTouch.ICal

  @requirements ["app.config"]

  @impl Mix.Task
  def run(_args) do
    {:ok, _apps} = Application.ensure_all_started([:req, :tz])
    config = Config.fetch!()

    if !config.enabled?, do: Mix.raise("Booking is not enabled: set CALDAV_USERNAME and the other CALDAV_* variables.")

    now = DateTime.utc_now()
    {earliest, latest} = Availability.range(config, now)
    Mix.shell().info("Range: #{local(earliest, config)} – #{local(latest, config)} (#{config.time_zone})\n")

    print_events("Windows (#{config.bookable_url})", config.bookable_url, earliest, latest, config)
    Enum.each(config.busy_urls, &print_events("Busy (#{&1})", &1, earliest, latest, config))

    case Availability.slots(config, now) do
      {:ok, slots} ->
        Mix.shell().info("Free slots: #{length(slots)}")

        slots
        |> Enum.group_by(&(&1 |> DateTime.shift_zone!(config.time_zone) |> DateTime.to_date()))
        |> Enum.sort_by(&elem(&1, 0), Date)
        |> Enum.each(fn {date, starts} ->
          times =
            Enum.map_join(starts, " ", &(&1 |> DateTime.shift_zone!(config.time_zone) |> Calendar.strftime("%H:%M")))

          Mix.shell().info("  #{date}  #{times}")
        end)

      {:error, reason} ->
        Mix.raise("Reading the calendars failed: #{inspect(reason)}")
    end
  end

  defp print_events(title, url, from, to, config) do
    Mix.shell().info(title)

    case CalDAV.events(url, from, to, config.auth) do
      {:ok, resources} ->
        events =
          resources
          |> Enum.flat_map(&ICal.events(&1.data, config.time_zone))
          |> Enum.sort_by(& &1.start, DateTime)

        for event <- events do
          flags =
            [
              event.all_day? && "all-day",
              event.transparent? && "free",
              event.cancelled? && "cancelled",
              event.recurring? && "NOT EXPANDED"
            ]
            |> Enum.filter(& &1)
            |> Enum.join(", ")

          Mix.shell().info("  #{local(event.start, config)} – #{local(event.end, config)}  #{flags}")
        end

        Mix.shell().info("  (#{length(events)} events)\n")

      {:error, reason} ->
        Mix.raise("#{url}: #{inspect(reason)}")
    end
  end

  defp local(datetime, config),
    do: datetime |> DateTime.shift_zone!(config.time_zone) |> Calendar.strftime("%a %Y-%m-%d %H:%M")
end
