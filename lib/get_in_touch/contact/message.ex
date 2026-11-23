defmodule GetInTouch.Contact.Message do
  @moduledoc """
  A validated message from the contact form.

  Name and email end up in mail headers (`Reply-To`), so control characters
  (line breaks included) are rejected there. The message keeps its line breaks.
  """

  @enforce_keys [:name, :email, :message, :locale]
  defstruct [:name, :email, :message, :locale]

  @type t :: %__MODULE__{name: String.t(), email: String.t(), message: String.t(), locale: String.t()}
  @type field :: :name | :email | :message

  @max_name 100
  @max_email 254
  @max_message 5000

  # Something@something.tld, no whitespace. The mail server decides the rest.
  @email ~r/\A[^\s@]+@[^\s@]+\.[^\s@]+\z/u
  # Control characters (CR/LF included). Format characters (\p{Cf}) are fine:
  # emoji and some scripts need zero-width joiners.
  @control ~r/\p{Cc}/u
  # Control characters other than line breaks and tabs, which a message may contain.
  @message_control ~r/[^\P{Cc}\n\r\t]/u

  @doc "Validates the form fields. `locale` must already be a supported locale."
  @spec new(map(), String.t()) :: {:ok, t()} | {:error, [field()]}
  def new(params, locale) do
    name = text(params["name"])
    email = text(params["email"])
    message = text(params["message"])

    errors =
      Enum.reject(
        [
          valid_name?(name) || :name,
          valid_email?(email) || :email,
          valid_message?(message) || :message
        ],
        &(&1 == true)
      )

    if errors == [] do
      {:ok, %__MODULE__{name: name, email: email, message: message, locale: locale}}
    else
      {:error, errors}
    end
  end

  defp text(value) when is_binary(value), do: if(String.valid?(value), do: String.trim(value))
  defp text(_not_a_string), do: nil

  defp valid_name?(name), do: present?(name, @max_name) and not Regex.match?(@control, name)

  defp valid_email?(email),
    do: present?(email, @max_email) and Regex.match?(@email, email) and not Regex.match?(@control, email)

  defp valid_message?(message), do: present?(message, @max_message) and not Regex.match?(@message_control, message)

  defp present?(value, max), do: is_binary(value) and value != "" and String.length(value) <= max
end
