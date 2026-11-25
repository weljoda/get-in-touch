defmodule GetInTouchWeb.BookingHTML do
  @moduledoc "The booking pages and their parts."
  use GetInTouchWeb, :html

  alias GetInTouch.Format

  embed_templates "booking_html/*"

  @doc """
  The time zone the times are shown in, with a select to change it. `app.js`
  preselects the browser's zone; the select is for everyone else.
  """
  attr :time_zone, :string, required: true
  attr :options, :list, required: true
  attr :action, :string, required: true
  attr :params, :map, default: %{}, doc: "query parameters to keep"

  def time_zone_picker(assigns) do
    ~H"""
    <form id="time-zone-form" method="get" action={@action} class="gi-time-zone">
      <input :for={{name, value} <- @params} type="hidden" name={name} value={value} />
      <label for="time-zone-select">{gettext("Times in")}</label>
      <select id="time-zone-select" name="tz" data-auto-submit class="gi-select">
        <option :for={zone <- @options} value={zone} selected={zone == @time_zone}>{zone}</option>
      </select>
      <button type="submit" class="gi-time-zone-button" data-auto-submit-hide>
        {gettext("Show")}
      </button>
    </form>
    """
  end

  @doc "Day, time and zone of a slot, as a highlighted block."
  attr :start, DateTime, required: true
  attr :time_zone, :string, required: true
  attr :locale, :string, required: true
  attr :minutes, :integer, required: true

  def slot_summary(assigns) do
    ~H"""
    <div id="slot-summary" class="gi-box gi-summary">
      <p class="gi-summary-day">{Format.day(@start, @time_zone, @locale)}</p>
      <p class="gi-summary-time">
        {Format.time(@start, @time_zone, @locale)} – {Format.time(
          DateTime.add(@start, @minutes, :minute),
          @time_zone,
          @locale
        )}
        <span class="gi-summary-zone">({@time_zone})</span>
      </p>
    </div>
    """
  end

  @doc "A link styled as a quiet back link."
  attr :href, :string, required: true
  slot :inner_block, required: true

  def back_link(assigns) do
    ~H"""
    <a href={@href} class="gi-back-link">
      <.icon name="hero-arrow-left-micro" />
      {render_slot(@inner_block)}
    </a>
    """
  end

  @doc "A link to the static site's contact page, when `BOOKING_CONTACT_URL_*` is set."
  attr :locale, :string, required: true

  def contact_link(assigns) do
    assigns = assign(assigns, :url, GetInTouch.Booking.config().contact_urls[assigns.locale])

    ~H"""
    <a
      :if={@url}
      id="contact-link"
      href={@url}
      class="gi-link gi-link-arrow"
    >
      {gettext("Send a message")} <.icon name="hero-arrow-right-micro" />
    </a>
    """
  end

  @doc """
  Below the times: if none of them fits, write instead. Shown when
  `BOOKING_CONTACT_URL_*` is set for the locale.
  """
  attr :locale, :string, required: true

  def other_time_hint(assigns) do
    assigns = assign(assigns, :url, GetInTouch.Booking.config().contact_urls[assigns.locale])

    ~H"""
    <p :if={@url} id="other-time" class="gi-hint">
      {gettext("None of these times work for you?")}
      <a href={@url} class="gi-link">
        {gettext("Send a message and we'll find another one.")}
      </a>
    </p>
    """
  end

  # The query of the links between the steps: time zone and source travel along.
  defp flow_params(time_zone, source), do: Map.put(source_params(source), :tz, time_zone)

  defp slot_params(start, time_zone, source),
    do: time_zone |> flow_params(source) |> Map.put(:start, DateTime.to_iso8601(start))

  defp source_params(nil), do: %{}
  defp source_params(source), do: %{source: source}
end
