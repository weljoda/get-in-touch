defmodule GetInTouch.MailTheme do
  @moduledoc """
  The look of the HTML mails to visitors, parsed from the raw values
  `config/runtime.exs` takes from the environment:

    * `EMAIL_ACCENT_COLOR`: `#rrggbb` for buttons and labels
    * `EMAIL_LOGO_URL`: an `https://` image shown instead of `EMAIL_FROM_NAME`
    * `EMAIL_FOOTER_URL`: a link to your website in the footer

  The mails are light, with a dark palette for clients in dark mode
  (`prefers-color-scheme`). Text on the accent colour and the label colour
  are picked per palette, so any accent stays readable.

  Parsed on each use, so tests can change the app env. The application calls
  `fetch!/0` at boot, so invalid settings stop the start. The values go into
  HTML attributes and CSS, so they are checked strictly.
  """
  alias GetInTouch.EnvValue

  @context "mail design"

  @light %{background: "#f4f4f5", surface: "#ffffff", text: "#18181b", muted: "#71717a", border: "#e4e4e7"}
  @dark %{background: "#0a0b0f", surface: "#11141d", text: "#f1f3f7", muted: "#8b94a6", border: "#2a3040"}

  @enforce_keys [:light, :dark]
  defstruct @enforce_keys ++ [:logo_url, :footer_url, :footer_label]

  @typedoc "Colours of one mode, all `#rrggbb`."
  @type palette :: %{
          background: String.t(),
          surface: String.t(),
          text: String.t(),
          muted: String.t(),
          border: String.t(),
          accent: String.t(),
          on_accent: String.t(),
          label: String.t()
        }

  @type t :: %__MODULE__{
          light: palette(),
          dark: palette(),
          logo_url: String.t() | nil,
          footer_url: String.t() | nil,
          footer_label: String.t() | nil
        }

  @doc "The current theme. Raises on invalid values."
  @spec fetch!() :: t()
  def fetch!, do: :get_in_touch |> Application.get_env(__MODULE__, []) |> parse!()

  @doc "Parses the raw settings (`:accent_color`, `:logo_url`, `:footer_url`; strings or unset)."
  @spec parse!(keyword()) :: t()
  def parse!(raw) do
    accent = accent!(raw[:accent_color])
    footer_url = optional_url(raw[:footer_url], "EMAIL_FOOTER_URL")

    %__MODULE__{
      light: palette(@light, accent),
      dark: palette(@dark, accent),
      logo_url: logo_url!(raw[:logo_url]),
      footer_url: footer_url,
      footer_label: footer_url && URI.parse(footer_url).host
    }
  end

  # Without an accent, buttons use the text colour of the mode. Labels are
  # small: they take the accent only where it contrasts enough (WCAG AA).
  defp palette(base, accent) do
    accent = accent || base.text
    label = if contrast(accent, base.surface) >= 4.5, do: accent, else: base.text

    Map.merge(base, %{accent: accent, on_accent: on(accent), label: label})
  end

  defp accent!(value) when value in [nil, ""], do: nil

  defp accent!(value) do
    if value =~ ~r/\A#[0-9a-fA-F]{6}\z/ do
      String.downcase(value)
    else
      raise ArgumentError, "EMAIL_ACCENT_COLOR must look like #7aa2d4, got: #{inspect(value)}"
    end
  end

  defp logo_url!(value) do
    case optional_url(value, "EMAIL_LOGO_URL") do
      "https://" <> _rest = url -> url
      nil -> nil
      _http -> raise ArgumentError, "EMAIL_LOGO_URL must start with https://"
    end
  end

  defp optional_url(value, _name) when value in [nil, ""], do: nil
  defp optional_url(value, name), do: EnvValue.url!(value, name, @context)

  # Text on a colour: whichever of near-black and white contrasts more.
  defp on(hex), do: if(contrast(hex, "#0a0b0f") >= contrast(hex, "#ffffff"), do: "#0a0b0f", else: "#ffffff")

  defp contrast(a, b) do
    [darker, lighter] = Enum.sort([luminance(a), luminance(b)])
    (lighter + 0.05) / (darker + 0.05)
  end

  # Relative luminance as in WCAG.
  defp luminance("#" <> hex) do
    [r, g, b] =
      for <<channel::binary-size(2) <- hex>> do
        value = String.to_integer(channel, 16) / 255
        if value <= 0.04045, do: value / 12.92, else: :math.pow((value + 0.055) / 1.055, 2.4)
      end

    0.2126 * r + 0.7152 * g + 0.0722 * b
  end
end
