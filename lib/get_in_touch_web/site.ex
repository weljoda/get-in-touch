defmodule GetInTouchWeb.Site do
  @moduledoc """
  Links to the site the service belongs to, from the raw values
  `config/runtime.exs` takes from the environment:

    * `SITE_URL`: the homepage. The header shows a link to it (`gi-brand`).
    * `SITE_LOGO_URL`: an `https://` image shown in that link instead of the
      site's host name. Its origin is allowed in the CSP for images.
    * `IMPRINT_URL_DE/EN`, `PRIVACY_URL_DE/EN`, `TERMS_URL_DE/EN`: the legal
      pages, linked in the footer. Each link only shows when its URL is set
      for the page's language.

  Read on each request; the application calls `fetch!/0` at boot, so an
  invalid value stops the start.
  """
  use Gettext, backend: GetInTouchWeb.Gettext

  alias GetInTouch.EnvValue

  @context "site links"
  @legal [imprint: "IMPRINT_URL", privacy: "PRIVACY_URL", terms: "TERMS_URL"]

  defstruct url: nil, logo_url: nil, imprint: %{}, privacy: %{}, terms: %{}

  @type t :: %__MODULE__{
          url: String.t() | nil,
          logo_url: String.t() | nil,
          imprint: %{String.t() => String.t()},
          privacy: %{String.t() => String.t()},
          terms: %{String.t() => String.t()}
        }

  @doc "The current settings. Raises on invalid values."
  @spec fetch!() :: t()
  def fetch!, do: :get_in_touch |> Application.get_env(__MODULE__, []) |> parse!()

  @doc "Parses the raw settings (`:url`, `:logo_url`, and `:imprint`, `:privacy`, `:terms` as maps locale => URL)."
  @spec parse!(keyword()) :: t()
  def parse!(raw) do
    legal =
      for {key, name} <- @legal do
        urls =
          for {locale, url} <- raw[key] || %{},
              url not in [nil, ""],
              into: %{},
              do: {locale, url!(url, "#{name}_#{String.upcase(locale)}")}

        {key, urls}
      end

    struct!(
      __MODULE__,
      [
        url: if(raw[:url] in [nil, ""], do: nil, else: url!(raw[:url], "SITE_URL")),
        logo_url: EnvValue.optional_https_url!(raw[:logo_url], "SITE_LOGO_URL")
      ] ++ legal
    )
  end

  @doc "The origin the CSP must allow for the logo, or `nil`."
  @spec logo_origin!() :: String.t() | nil
  def logo_origin! do
    if url = fetch!().logo_url, do: GetInTouch.Origin.from_url!(url)
  end

  @doc "The host of the homepage, shown as its name, e.g. `example.com`."
  @spec host(t()) :: String.t() | nil
  def host(%__MODULE__{url: nil}), do: nil
  def host(%__MODULE__{url: url}), do: URI.parse(url).host

  @doc "The footer links for a locale, as `{id, label, url}`, in a fixed order."
  @spec legal_links(t(), String.t()) :: [{String.t(), String.t(), String.t()}]
  def legal_links(%__MODULE__{} = site, locale) do
    for {key, _name} <- @legal, url = Map.get(Map.fetch!(site, key), locale), do: {"footer-#{key}", label(key), url}
  end

  defp label(:imprint), do: gettext("Imprint")
  defp label(:privacy), do: gettext("Privacy policy")
  defp label(:terms), do: gettext("Terms")

  defp url!(value, name), do: EnvValue.url!(value, name, @context)
end
