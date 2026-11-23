defmodule GetInTouchWeb.Locale do
  @moduledoc """
  The locales the app serves, and picking one for a visitor.

  Keep in step with `supported_locales` of `:localize` and the Gettext
  backend's `locales` in `config/config.exs`.
  """

  @supported ~w(de en)
  @default "de"

  @doc "The supported locales, as used in paths and form fields."
  @spec supported() :: [String.t()]
  def supported, do: @supported

  @doc "The locale used when nothing else decides."
  @spec default() :: String.t()
  def default, do: @default

  @doc "Whether `locale` is a supported locale."
  @spec supported?(term()) :: boolean()
  def supported?(locale), do: locale in @supported

  @doc """
  The best supported locale for an `Accept-Language` header, or the default.

      iex> GetInTouchWeb.Locale.from_accept_language("en-GB,en;q=0.9")
      "en"

      iex> GetInTouchWeb.Locale.from_accept_language("de-AT")
      "de"

      iex> GetInTouchWeb.Locale.from_accept_language("ja")
      "de"
  """
  @spec from_accept_language(String.t() | nil) :: String.t()
  def from_accept_language(nil), do: @default

  def from_accept_language(header) do
    with {:ok, %{language: language}} <- Localize.AcceptLanguage.best_match(header),
         language = Atom.to_string(language),
         true <- supported?(language) do
      language
    else
      _no_match -> @default
    end
  end
end
