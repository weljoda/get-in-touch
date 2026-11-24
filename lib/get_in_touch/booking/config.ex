defmodule GetInTouch.Booking.Config do
  @moduledoc """
  The booking settings, parsed from the raw values `config/runtime.exs` takes
  from the environment (`CALDAV_*`, `BOOKING_*`, …, see `docs/design.md`).

  Parsed on each use, so tests can change the app env. The application calls
  `fetch!/0` at boot, so invalid settings stop the start.
  """
  alias GetInTouch.EnvValue

  @context "booking is enabled"

  @enforce_keys [:enabled?]
  defstruct [
    :enabled?,
    :auth,
    :bookable_url,
    :busy_urls,
    :booking_url,
    :meeting_url,
    contact_urls: %{},
    time_zone: "Europe/Vienna",
    slot_minutes: 30,
    buffer_minutes: 15,
    min_notice_hours: 24,
    horizon_days: 28,
    rate_limit: {3, 3_600_000},
    uid_domain: "localhost"
  ]

  @type t :: %__MODULE__{
          enabled?: boolean(),
          auth: GetInTouch.CalDAV.auth() | nil,
          bookable_url: String.t() | nil,
          busy_urls: [String.t()] | nil,
          booking_url: String.t() | nil,
          meeting_url: String.t() | nil,
          contact_urls: %{String.t() => String.t()},
          time_zone: String.t(),
          slot_minutes: pos_integer(),
          buffer_minutes: non_neg_integer(),
          min_notice_hours: non_neg_integer(),
          horizon_days: pos_integer(),
          rate_limit: GetInTouch.RateLimiter.limit(),
          uid_domain: String.t()
        }

  @doc "The current settings. Raises on invalid or missing values."
  @spec fetch!() :: t()
  def fetch!, do: :get_in_touch |> Application.get_env(__MODULE__, []) |> parse!()

  @doc "Parses the raw settings (keys as in `t:t/0`, all values strings or unset)."
  @spec parse!(keyword()) :: t()
  def parse!(raw) do
    if EnvValue.boolean!(raw[:enabled], "BOOKING_ENABLED", true) do
      busy_urls = raw[:busy_urls] |> EnvValue.list() |> Enum.map(&collection_url!(&1, "CALDAV_BUSY_URLS"))
      if busy_urls == [], do: raise(ArgumentError, "environment variable CALDAV_BUSY_URLS is missing (#{@context})")

      %__MODULE__{
        enabled?: true,
        auth:
          {EnvValue.required!(raw[:username], "CALDAV_USERNAME", @context),
           EnvValue.required!(raw[:password], "CALDAV_PASSWORD", @context)},
        bookable_url: collection_url!(raw[:bookable_url], "CALDAV_BOOKABLE_URL"),
        busy_urls: busy_urls,
        booking_url:
          if(raw[:booking_url] in [nil, ""],
            do: hd(busy_urls),
            else: collection_url!(raw[:booking_url], "CALDAV_BOOKING_URL")
          ),
        meeting_url: optional_url(raw[:meeting_url], "MEETING_URL"),
        contact_urls: contact_urls!(raw[:contact_urls] || %{}),
        time_zone: time_zone!(raw[:time_zone]),
        slot_minutes: EnvValue.positive_integer!(raw[:slot_minutes], "SLOT_MINUTES", 30),
        buffer_minutes: EnvValue.non_negative_integer!(raw[:buffer_minutes], "BUFFER_MINUTES", 15),
        min_notice_hours: EnvValue.non_negative_integer!(raw[:min_notice_hours], "MIN_NOTICE_HOURS", 24),
        horizon_days: EnvValue.positive_integer!(raw[:horizon_days], "HORIZON_DAYS", 28),
        rate_limit: EnvValue.rate_limit!(raw[:rate_limit], "BOOKING_RATE_LIMIT", {3, 3_600_000}),
        uid_domain: if(raw[:uid_domain] in [nil, ""], do: "localhost", else: raw[:uid_domain])
      }
    else
      %__MODULE__{enabled?: false}
    end
  end

  # Unset: mails and pages say the link follows by mail.
  defp optional_url(value, _name) when value in [nil, ""], do: nil
  defp optional_url(value, name), do: EnvValue.url!(value, name, @context)

  # Collection URLs end with a slash, so resource names can be appended.
  defp collection_url!(value, name) do
    url = EnvValue.url!(value, name, @context)
    if String.ends_with?(url, "/"), do: url, else: url <> "/"
  end

  # Optional: where the pages send visitors when no time fits (the contact page
  # of the static site). Locales without a URL get no link.
  defp contact_urls!(urls) do
    for {locale, url} <- urls, url not in [nil, ""], into: %{} do
      {locale, EnvValue.url!(url, "BOOKING_CONTACT_URL_#{String.upcase(locale)}", @context)}
    end
  end

  defp time_zone!(value) when value in [nil, ""], do: "Europe/Vienna"

  defp time_zone!(zone) do
    case DateTime.shift_zone(DateTime.utc_now(), zone) do
      {:ok, _datetime} -> zone
      {:error, _reason} -> raise ArgumentError, "BOOKING_TIME_ZONE: unknown time zone #{inspect(zone)}"
    end
  end
end
