defmodule GetInTouchWeb.CoreComponents do
  @moduledoc """
  The basic UI components: flash notices, buttons, inputs and icons.

  Styling is plain CSS in `assets/css/app.css`. Components only set the stable
  `gi-*` class names documented there, so a theme stylesheet (`THEME_CSS_URL`)
  can restyle them. `<.link>` and `<.form>` come from `Phoenix.Component`.
  """
  use Phoenix.Component
  use Gettext, backend: GetInTouchWeb.Gettext

  alias Phoenix.HTML.Form
  alias Phoenix.HTML.FormField

  @doc """
  Renders a flash notice.

  ## Examples

      <.flash kind={:info} flash={@flash} />
  """
  attr :id, :string, doc: "the optional id of flash container"
  attr :flash, :map, default: %{}, doc: "the map of flash messages to display"
  attr :title, :string, default: nil
  attr :kind, :atom, values: [:info, :error], doc: "used for styling and flash lookup"
  attr :rest, :global, doc: "the arbitrary HTML attributes to add to the flash container"

  slot :inner_block, doc: "the optional inner block that renders the flash message"

  def flash(assigns) do
    assigns = assign_new(assigns, :id, fn -> "flash-#{assigns.kind}" end)

    ~H"""
    <div
      :if={msg = render_slot(@inner_block) || Phoenix.Flash.get(@flash, @kind)}
      id={@id}
      data-flash
      role="alert"
      class={["gi-flash", "gi-flash-#{@kind}"]}
      {@rest}
    >
      <.icon :if={@kind == :info} name="hero-information-circle-mini" class="gi-icon-md" />
      <.icon :if={@kind == :error} name="hero-exclamation-circle-mini" class="gi-icon-md" />
      <div>
        <p :if={@title} class="gi-flash-title">{@title}</p>
        <p>{msg}</p>
      </div>
    </div>
    """
  end

  @doc """
  Renders a button, or a link styled as one when `href` is given.

  ## Examples

      <.button variant="primary">Send</.button>
      <.button href={~p"/"}>Home</.button>
  """
  attr :rest, :global, include: ~w(href method download name value disabled)
  attr :variant, :string, values: [nil, "primary"], default: nil
  slot :inner_block, required: true

  def button(%{rest: rest} = assigns) do
    assigns = assign(assigns, :class, ["gi-button", assigns.variant && "gi-button-#{assigns.variant}"])

    if rest[:href] do
      ~H"""
      <.link class={@class} {@rest}>{render_slot(@inner_block)}</.link>
      """
    else
      ~H"""
      <button class={@class} {@rest}>{render_slot(@inner_block)}</button>
      """
    end
  end

  @doc """
  Renders an input with label and error messages: text-like types and
  `textarea`. A `Phoenix.HTML.FormField` may be passed as `field`, which gives
  the name, id, value and errors.

  ## Examples

      <.input field={@form[:email]} type="email" label="Email" />
      <.input field={@form[:topic]} type="textarea" rows="4" />
  """
  attr :id, :any, default: nil
  attr :name, :any
  attr :label, :string, default: nil
  attr :value, :any
  attr :type, :string, default: "text", values: ~w(email hidden password search tel text textarea url)
  attr :field, FormField, doc: "a form field struct retrieved from the form, for example: @form[:email]"
  attr :errors, :list, default: []

  attr :rest, :global,
    include: ~w(autocomplete disabled form maxlength minlength pattern placeholder readonly required rows)

  def input(%{field: %FormField{} = field} = assigns) do
    errors = if Phoenix.Component.used_input?(field), do: field.errors, else: []

    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, Enum.map(errors, &translate_error(&1)))
    |> assign_new(:name, fn -> field.name end)
    |> assign_new(:value, fn -> field.value end)
    |> input()
  end

  def input(%{type: "hidden"} = assigns) do
    ~H"""
    <input type="hidden" id={@id} name={@name} value={@value} {@rest} />
    """
  end

  def input(%{type: "textarea"} = assigns) do
    ~H"""
    <div class="gi-field">
      <label :if={@label} for={@id} class="gi-label">{@label}</label>
      <textarea
        id={@id}
        name={@name}
        class={["gi-input", @errors != [] && "gi-input-invalid"]}
        aria-invalid={@errors != [] && "true"}
        {@rest}
      >{Form.normalize_value("textarea", @value)}</textarea>
      <.field_error :for={msg <- @errors}>{msg}</.field_error>
    </div>
    """
  end

  def input(assigns) do
    ~H"""
    <div class="gi-field">
      <label :if={@label} for={@id} class="gi-label">{@label}</label>
      <input
        type={@type}
        name={@name}
        id={@id}
        value={Form.normalize_value(@type, @value)}
        class={["gi-input", @errors != [] && "gi-input-invalid"]}
        aria-invalid={@errors != [] && "true"}
        {@rest}
      />
      <.field_error :for={msg <- @errors}>{msg}</.field_error>
    </div>
    """
  end

  slot :inner_block, required: true

  defp field_error(assigns) do
    ~H"""
    <p class="gi-field-error">
      <.icon name="hero-exclamation-circle-mini" class="gi-icon-md" />
      {render_slot(@inner_block)}
    </p>
    """
  end

  # Icons: the SVGs of the heroicons dependency, read at compile time and
  # rendered inline (no icon font, no CSS mask). Only the icons listed here
  # exist; add a name to use another one. Suffixes as on heroicons.com:
  # none = 24px outline, -solid = 24px solid, -mini = 20px, -micro = 16px.
  @icon_names ~w(
    hero-arrow-left-micro
    hero-arrow-right-micro
    hero-check
    hero-exclamation-circle-mini
    hero-information-circle-mini
  )

  @heroicons Path.join(Mix.Project.deps_path(), "heroicons/optimized")

  @icons Map.new(@icon_names, fn "hero-" <> name = icon ->
           {dir, file} =
             cond do
               String.ends_with?(name, "-micro") -> {"16/solid", String.trim_trailing(name, "-micro")}
               String.ends_with?(name, "-mini") -> {"20/solid", String.trim_trailing(name, "-mini")}
               String.ends_with?(name, "-solid") -> {"24/solid", String.trim_trailing(name, "-solid")}
               true -> {"24/outline", name}
             end

           path = Path.join([@heroicons, dir, file <> ".svg"])
           @external_resource path
           svg = File.read!(path)
           [_all, root, body] = Regex.run(~r/<svg([^>]*)>(.*)<\/svg>/s, svg)
           attrs = fn text -> for [_all, key, value] <- Regex.scan(~r/([\w:-]+)="([^"]*)"/, text), do: {key, value} end
           root_attrs = for {key, _value} = attr <- attrs.(root), key in ~w(viewBox fill stroke stroke-width), do: attr
           paths = for [element] <- Regex.scan(~r/<path[^>]*\/>/, body), do: attrs.(element)

           {icon, {root_attrs, paths}}
         end)

  @doc """
  Renders a [Heroicon](https://heroicons.com) as inline SVG, hidden from
  assistive technology (put the meaning in the text next to it).

  ## Examples

      <.icon name="hero-check" class="gi-icon-lg" />
  """
  attr :name, :string, required: true, values: @icon_names
  attr :class, :any, default: nil

  def icon(assigns) do
    {root_attrs, paths} = Map.fetch!(@icons, assigns.name)
    assigns = assign(assigns, root_attrs: root_attrs, paths: paths)

    ~H"""
    <svg class={["gi-icon", @class]} aria-hidden="true" focusable="false" {@root_attrs}>
      <path :for={path <- @paths} {path} />
    </svg>
    """
  end

  @doc """
  Translates an error message using gettext (the "errors" domain).
  """
  def translate_error({msg, opts}) do
    if count = opts[:count] do
      Gettext.dngettext(GetInTouchWeb.Gettext, "errors", msg, msg, count, opts)
    else
      Gettext.dgettext(GetInTouchWeb.Gettext, "errors", msg, opts)
    end
  end

  @doc """
  Translates the errors for a field from a keyword list of errors.
  """
  def translate_errors(errors, field) when is_list(errors) do
    for {^field, {msg, opts}} <- errors, do: translate_error({msg, opts})
  end
end
