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
    ~H"""
    <header class="px-4 py-6 sm:px-6 lg:px-8">
      <nav :if={@locale && @language_switch} class="mx-auto flex max-w-2xl justify-end" aria-label={gettext("Language")}>
        <ul class="flex gap-3 text-sm">
          <li :for={{code, name} <- [{"de", "Deutsch"}, {"en", "English"}]}>
            <a
              id={"locale-#{code}"}
              href={~p"/#{code}"}
              lang={code}
              hreflang={code}
              aria-current={if(code == @locale, do: "page")}
              class={[
                "rounded px-1 transition-colors hover:text-zinc-900",
                if(code == @locale, do: "font-semibold text-zinc-900", else: "text-zinc-500")
              ]}
            >
              {name}
            </a>
          </li>
        </ul>
      </nav>
    </header>

    <main class="px-4 py-12 sm:px-6 lg:px-8">
      <div class="mx-auto max-w-2xl space-y-4">
        {render_slot(@inner_block)}
      </div>
    </main>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />
    </div>
    """
  end
end
