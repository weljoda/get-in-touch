defmodule GetInTouch.Contact.Config do
  @moduledoc """
  The contact form settings, parsed from the raw values `config/runtime.exs`
  takes from the environment (`CONTACT_*`, see `docs/design.md`).

  Parsed on each use rather than once, so tests can change the app env. The
  application calls `fetch!/0` at boot, so invalid settings stop the start.
  """
  alias GetInTouch.EnvValue
  alias GetInTouch.Origin

  @locales ~w(de en)

  @enforce_keys [:enabled?]
  defstruct enabled?: false, success_urls: %{}, error_urls: %{}, allowed_origins: [], rate_limit: {5, 3_600_000}

  @type t :: %__MODULE__{
          enabled?: boolean(),
          success_urls: %{String.t() => String.t()},
          error_urls: %{String.t() => String.t()},
          allowed_origins: [String.t()],
          rate_limit: GetInTouch.RateLimiter.limit()
        }

  @doc "The current settings. Raises on invalid or missing values."
  @spec fetch!() :: t()
  def fetch!, do: :get_in_touch |> Application.get_env(__MODULE__, []) |> parse!()

  @doc """
  Parses the raw settings: `:enabled`, `:success_urls` and `:error_urls` (maps
  from locale to URL), `:allowed_origins` and `:rate_limit` (`"count/seconds"`).
  """
  @spec parse!(keyword()) :: t()
  def parse!(raw) do
    if EnvValue.boolean!(raw[:enabled], "CONTACT_ENABLED", true) do
      success_urls = urls!(raw[:success_urls], "CONTACT_SUCCESS_URL")
      error_urls = urls!(raw[:error_urls], "CONTACT_ERROR_URL")

      %__MODULE__{
        enabled?: true,
        success_urls: success_urls,
        error_urls: error_urls,
        allowed_origins: origins!(raw[:allowed_origins], Map.values(success_urls) ++ Map.values(error_urls)),
        rate_limit: EnvValue.rate_limit!(raw[:rate_limit], "CONTACT_RATE_LIMIT", {5, 3_600_000})
      }
    else
      %__MODULE__{enabled?: false}
    end
  end

  defp urls!(urls, name) do
    Map.new(@locales, fn locale ->
      key = "#{name}_#{String.upcase(locale)}"
      {locale, EnvValue.url!(urls[locale], key, "the contact form is enabled")}
    end)
  end

  defp origins!(value, _urls) when is_binary(value) and value != "" do
    value |> EnvValue.list() |> Enum.map(&Origin.parse!/1)
  end

  defp origins!(_unset, urls), do: urls |> Enum.map(&Origin.from_url!/1) |> Enum.uniq()
end
