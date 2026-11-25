defmodule GetInTouch.Contact.Message do
  @moduledoc """
  A validated message from the contact form. Name and email end up in mail
  headers (`Reply-To`), see `GetInTouch.Validation`.

  `source` is optional and opaque: whatever the site sends about where the
  visit came from (campaign, landing page, …). Only the owner sees it. The
  visitor can't see or fix it, so it is cleaned, never rejected.

  `referral` is the optional answer to "How did you hear about us?". The
  visitor types it, but it is optional too: cleaned, never rejected.
  """
  alias GetInTouch.Validation

  @enforce_keys [:name, :email, :message, :locale]
  defstruct [:name, :email, :message, :locale, :source, :referral]

  @type t :: %__MODULE__{
          name: String.t(),
          email: String.t(),
          message: String.t(),
          locale: String.t(),
          source: String.t() | nil,
          referral: String.t() | nil
        }
  @type field :: :name | :email | :message

  @doc "Validates the form fields. `locale` must already be a supported locale."
  @spec new(map(), String.t()) :: {:ok, t()} | {:error, [field()]}
  def new(params, locale) do
    name = Validation.text(params["name"])
    email = Validation.text(params["email"])
    message = Validation.text(params["message"])

    case Validation.failed(
           name: Validation.single_line?(name, 100),
           email: Validation.email?(email),
           message: Validation.multi_line?(message, 5000)
         ) do
      [] ->
        {:ok,
         %__MODULE__{
           name: name,
           email: email,
           message: message,
           locale: locale,
           source: Validation.source(params["source"]),
           referral: Validation.referral(params["referral"])
         }}

      fields ->
        {:error, fields}
    end
  end
end
