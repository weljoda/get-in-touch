defmodule GetInTouch.Booking.Request do
  @moduledoc """
  The visitor's details for a booking, validated (see `GetInTouch.Validation`).
  Topic and referral ("How did you hear about us?") are optional; the referral
  is cleaned, never rejected.
  """
  alias GetInTouch.Validation

  @enforce_keys [:name, :email]
  defstruct [:name, :email, :referral, topic: ""]

  @type t :: %__MODULE__{name: String.t(), email: String.t(), topic: String.t(), referral: String.t() | nil}
  @type field :: :name | :email | :topic

  @doc "Validates the form fields. The topic is optional."
  @spec new(map()) :: {:ok, t()} | {:error, [field()]}
  def new(params) do
    name = Validation.text(params["name"])
    email = Validation.text(params["email"])
    topic = Validation.text(params["topic"] || "")

    case Validation.failed(
           name: Validation.single_line?(name, 100),
           email: Validation.email?(email),
           topic: topic == "" or Validation.multi_line?(topic, 1000)
         ) do
      [] ->
        {:ok, %__MODULE__{name: name, email: email, topic: topic, referral: Validation.referral(params["referral"])}}

      fields ->
        {:error, fields}
    end
  end
end
