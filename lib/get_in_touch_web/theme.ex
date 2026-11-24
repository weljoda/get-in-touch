defmodule GetInTouchWeb.Theme do
  @moduledoc """
  An optional theme stylesheet for the pages (`THEME_CSS_URL`), loaded after
  `app.css`. It sets the `--gi-*` variables and restyles the `gi-*` classes
  (see `assets/css/app.css` and README, "Page design").

  The URL goes into the HTML and its origin into the Content-Security-Policy
  (`style-src`, `font-src`, `img-src`), so a theme can load its own fonts and
  images. It is checked strictly: `https://` only, no characters that could
  end the attribute or add a CSP directive.

  Read on each request; the application calls `css_url!/0` at boot, so an
  invalid value stops the start.
  """
  alias GetInTouch.Origin

  @doc "The configured stylesheet URL, or `nil`. Raises on an invalid value."
  @spec css_url!() :: String.t() | nil
  def css_url!, do: :get_in_touch |> Application.get_env(__MODULE__, []) |> Keyword.get(:css_url) |> parse!()

  @doc "The origin the CSP must allow for the stylesheet, or `nil`."
  @spec css_origin!() :: String.t() | nil
  def css_origin! do
    if url = css_url!(), do: Origin.from_url!(url)
  end

  @doc """
  Parses the `THEME_CSS_URL` value.

      iex> GetInTouchWeb.Theme.parse!("https://example.com/css/get-in-touch.css")
      "https://example.com/css/get-in-touch.css"

      iex> GetInTouchWeb.Theme.parse!(nil)
      nil
  """
  @spec parse!(String.t() | nil) :: String.t() | nil
  def parse!(value) when value in [nil, ""], do: nil

  def parse!(value) do
    with true <- Regex.match?(~r/\Ahttps:\/\/[^\s;,'"<>\\]+\z/, value),
         %URI{host: host} when host not in [nil, ""] <- URI.parse(value) do
      value
    else
      _invalid -> raise ArgumentError, "THEME_CSS_URL must be an https:// URL, got: #{inspect(value)}"
    end
  end
end
