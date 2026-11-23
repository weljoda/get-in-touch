defmodule GetInTouch.Contact.Message do
  @moduledoc """
  A validated message from the contact form. Name and email end up in mail
  headers (`Reply-To`), see `GetInTouch.Validation`.
  """
  alias GetInTouch.Validation

  @enforce_keys [:name, :email, :message, :locale]
  defstruct [:name, :email, :message, :locale]

  @type t :: %__MODULE__{name: String.t(), email: String.t(), message: String.t(), locale: String.t()}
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
      [] -> {:ok, %__MODULE__{name: name, email: email, message: message, locale: locale}}
      fields -> {:error, fields}
    end
  end
end
