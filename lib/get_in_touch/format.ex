defmodule GetInTouch.Format do
  @moduledoc "Dates and times for people, per locale and time zone (Localize)."

  @doc """
  The day, e.g. `Donnerstag, 3. Dezember 2026` or `Thursday, December 3, 2026`.
  """
  @spec day(DateTime.t() | Date.t(), String.t(), String.t()) :: String.t()
  def day(%DateTime{} = datetime, time_zone, locale), do: datetime |> local_date(time_zone) |> day(time_zone, locale)
  def day(%Date{} = date, _time_zone, locale), do: Localize.Date.to_string!(date, locale: locale, format: :full)

  @doc "The day, short: `Do., 3. Dez.` or `Thu, Dec 3`."
  @spec short_day(Date.t(), String.t()) :: String.t()
  def short_day(%Date{} = date, locale), do: Localize.Date.to_string!(date, locale: locale, format: :MMMEd)

  @doc "The time of day: `10:00` or `10:00 AM`."
  @spec time(DateTime.t(), String.t(), String.t()) :: String.t()
  def time(datetime, time_zone, locale) do
    datetime
    |> DateTime.shift_zone!(time_zone)
    |> DateTime.to_time()
    |> Localize.Time.to_string!(locale: locale, format: :short)
  end

  @doc "Day, time and zone: `Donnerstag, 3. Dezember 2026, 10:00 (Europe/Vienna)`."
  @spec datetime(DateTime.t(), String.t(), String.t()) :: String.t()
  def datetime(datetime, time_zone, locale) do
    "#{day(datetime, time_zone, locale)}, #{time(datetime, time_zone, locale)} (#{time_zone})"
  end

  @doc "The date of `datetime` in `time_zone`."
  @spec local_date(DateTime.t(), String.t()) :: Date.t()
  def local_date(datetime, time_zone), do: datetime |> DateTime.shift_zone!(time_zone) |> DateTime.to_date()
end
