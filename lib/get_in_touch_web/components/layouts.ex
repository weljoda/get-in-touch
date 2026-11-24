defmodule GetInTouchWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use GetInTouchWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :locale, :string, default: nil, doc: "the locale of the page; without one, no language switch"
  attr :language_switch, :boolean, default: true, doc: "false for pages that only exist in one language"

  slot :inner_block, required: true

  def app(assigns) do
    assigns = assign(assigns, :site, GetInTouchWeb.Site.fetch!())

    ~H"""
    <header class="gi-header">
      <div class="gi-header-inner">
        <.brand site={@site} />
        <nav :if={@locale && @language_switch} class="gi-lang-switch" aria-label={gettext("Language")}>
          <a
            :for={{code, name} <- [{"de", "Deutsch"}, {"en", "English"}]}
            id={"locale-#{code}"}
            href={~p"/#{code}"}
            lang={code}
            hreflang={code}
            aria-current={if(code == @locale, do: "page")}
            class="gi-lang-link"
          >
            {name}
          </a>
        </nav>
      </div>
    </header>

    <main class="gi-main">
      {render_slot(@inner_block)}
    </main>

    <.flash_group flash={@flash} />

    <.site_footer site={@site} locale={@locale || default_locale()} />
    """
  end

  @doc """
  The link back to the homepage (`SITE_URL`), at the top left: the logo
  (`SITE_LOGO_URL`, `gi-brand-logo`) or else the site's host as text
  (`gi-brand-name`). The link's accessible name says where it goes.
  """
  attr :site, GetInTouchWeb.Site, required: true

  def brand(assigns) do
    assigns = assign(assigns, :host, GetInTouchWeb.Site.host(assigns.site))

    ~H"""
    <a
      :if={@site.url}
      id="site-link"
      href={@site.url}
      class="gi-brand"
      aria-label={gettext("Back to %{site}", site: @host)}
    >
      <img :if={@site.logo_url} src={@site.logo_url} alt="" class="gi-brand-logo" />
      <span :if={!@site.logo_url} class="gi-brand-name">{@host}</span>
    </a>
    """
  end

  @doc "Links to the legal pages for the locale (`IMPRINT_URL_*`, …); nothing when none is set."
  attr :site, GetInTouchWeb.Site, required: true
  attr :locale, :string, required: true

  def site_footer(assigns) do
    assigns = assign(assigns, :links, GetInTouchWeb.Site.legal_links(assigns.site, assigns.locale))

    ~H"""
    <footer :if={@links != []} class="gi-footer">
      <nav class="gi-footer-links" aria-label={gettext("Legal")}>
        <a :for={{id, label, url} <- @links} id={id} href={url} class="gi-footer-link">{label}</a>
      </nav>
    </footer>
    """
  end

  defp default_locale, do: Application.fetch_env!(:get_in_touch, GetInTouchWeb.Gettext)[:default_locale]

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} class="gi-flash-group" aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />
    </div>
    """
  end
end
