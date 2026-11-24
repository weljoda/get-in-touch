defmodule GetInTouchWeb.ContentSecurityPolicy do
  @moduledoc """
  Sets the `content-security-policy` header of the browser pages.

  Only own scripts, styles, images and fonts, nothing inline. A theme
  stylesheet (`GetInTouchWeb.Theme`) adds its origin for styles, fonts and
  images. `form-action`
  covers the booking forms, which post to this app.

  Framing is configurable, so the booking pages can be embedded in a homepage
  later (`CSP_FRAME_ANCESTORS` in `config/runtime.exs`):

    * not set: only this app may frame the pages (`frame-ancestors 'self'`,
      Phoenix's default).
    * set: those origins may frame them too.

  Replaces the CSP that `put_secure_browser_headers` sets (Phoenix 1.8 sends
  no `x-frame-options`, so `frame-ancestors` alone decides about framing).

  The config is read on each request, not in `init/1`: in prod, plugs are
  initialized at compile time, before `config/runtime.exs` runs. The
  application calls `frame_ancestors!/0` at boot, so a bad value stops the
  start instead of failing requests.
  """
  @behaviour Plug

  import Plug.Conn

  @base_directives [
    "default-src 'self'",
    "script-src 'self'",
    "connect-src 'self'",
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'"
  ]

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    put_resp_header(
      conn,
      "content-security-policy",
      policy(["'self'" | frame_ancestors!()], GetInTouchWeb.Theme.css_origin!(), GetInTouchWeb.Site.logo_origin!())
    )
  end

  @doc "The configured frame ancestors, parsed. Raises on an invalid value."
  @spec frame_ancestors!() :: [String.t()]
  def frame_ancestors! do
    :get_in_touch |> Application.get_env(__MODULE__, []) |> Keyword.get(:frame_ancestors) |> parse_frame_ancestors()
  end

  @doc """
  Parses the `CSP_FRAME_ANCESTORS` value: origins separated by spaces or commas,
  each `https://host` or `https://host:port`. Raises on anything else, so a typo
  (or a `;` that would add a directive) stops the app at boot.
  """
  @spec parse_frame_ancestors(String.t() | nil) :: [String.t()]
  def parse_frame_ancestors(nil), do: []

  def parse_frame_ancestors(value) do
    value
    |> String.split([" ", ","], trim: true)
    |> Enum.map(&validate_origin!/1)
  end

  defp validate_origin!(origin) do
    if Regex.match?(~r/\Ahttps:\/\/[a-z0-9]([a-z0-9.-]*[a-z0-9])?(:\d{1,5})?\z/, origin) do
      origin
    else
      raise ArgumentError,
            "CSP_FRAME_ANCESTORS: #{inspect(origin)} is not an origin like https://example.com"
    end
  end

  # A theme stylesheet (THEME_CSS_URL) may load styles, fonts and images from
  # its own origin.
  # The logo (SITE_LOGO_URL) may come from its own origin too.
  defp policy(ancestors, theme_origin, logo_origin) do
    theme = if theme_origin, do: " " <> theme_origin, else: ""
    images = [theme_origin, logo_origin] |> Enum.reject(&is_nil/1) |> Enum.uniq() |> Enum.map_join(&(" " <> &1))

    Enum.join(
      @base_directives ++
        [
          "style-src 'self'" <> theme,
          "font-src 'self'" <> theme,
          "img-src 'self' data:" <> images,
          "frame-ancestors " <> Enum.join(ancestors, " ")
        ],
      "; "
    )
  end
end
