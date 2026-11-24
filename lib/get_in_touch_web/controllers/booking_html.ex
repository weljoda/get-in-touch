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
    <form id="time-zone-form" method="get" action={@action} class="flex flex-wrap items-center gap-2 text-sm text-zinc-600">
      <input :for={{name, value} <- @params} type="hidden" name={name} value={value} />
      <label for="time-zone-select">{gettext("Times in")}</label>
      <select
        id="time-zone-select"
        name="tz"
        data-auto-submit
        class="rounded-md border border-zinc-300 bg-white px-2 py-1 text-zinc-900"
      >
        <option :for={zone <- @options} value={zone} selected={zone == @time_zone}>{zone}</option>
      </select>
      <button
        type="submit"
        class="rounded-md px-2 py-1 font-medium text-zinc-900 underline-offset-4 hover:underline"
        data-auto-submit-hide
      >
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
    <div id="slot-summary" class="rounded-xl bg-zinc-50 px-5 py-4 ring-1 ring-zinc-200">
      <p class="font-semibold text-zinc-900">{Format.day(@start, @time_zone, @locale)}</p>
      <p class="text-zinc-700">
        {Format.time(@start, @time_zone, @locale)} – {Format.time(
          DateTime.add(@start, @minutes, :minute),
          @time_zone,
          @locale
        )}
        <span class="text-zinc-500">({@time_zone})</span>
      </p>
    </div>
    """
  end

  @doc "A link styled as a quiet back link."
  attr :href, :string, required: true
  slot :inner_block, required: true

  def back_link(assigns) do
    ~H"""
    <a href={@href} class="inline-flex items-center gap-1 text-sm text-zinc-600 transition-colors hover:text-zinc-900">
      <.icon name="hero-arrow-left-micro" class="size-4" />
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
      class="inline-flex items-center gap-1 font-medium text-zinc-900 underline underline-offset-4"
    >
      {gettext("Write me")} <.icon name="hero-arrow-right-micro" class="size-4" />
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
    <p :if={@url} id="other-time" class="text-sm text-zinc-600">
      {gettext("None of these times work for you?")}
      <a href={@url} class="font-medium text-zinc-900 underline underline-offset-4">
        {gettext("Write me and we'll find another one.")}
      </a>
    </p>
    """
  end

  defp slot_params(start, time_zone), do: %{start: DateTime.to_iso8601(start), tz: time_zone}
end
