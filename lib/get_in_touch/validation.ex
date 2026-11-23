defmodule GetInTouch.Validation do
  @moduledoc """
  Checks for text from forms.

  Single-line values (names, emails) may end up in mail headers, so control
  characters, line breaks included, are rejected there. Multi-line values may
  contain line breaks and tabs. Format characters (`\\p{Cf}`) are fine: emoji
  and some scripts need zero-width joiners.
  """

  # Something@something.tld, no whitespace. The mail server decides the rest.
  @email ~r/\A[^\s@]+@[^\s@]+\.[^\s@]+\z/u
  @control ~r/\p{Cc}/u
  @control_except_breaks ~r/[^\P{Cc}\n\r\t]/u

  @doc "A trimmed string, or `nil` for anything that is not valid UTF-8 text."
  @spec text(term()) :: String.t() | nil
  def text(value) when is_binary(value), do: if(String.valid?(value), do: String.trim(value))
  def text(_not_a_string), do: nil

  @doc "Present, at most `max` characters, no control characters."
  @spec single_line?(String.t() | nil, pos_integer()) :: boolean()
  def single_line?(value, max), do: present?(value, max) and not Regex.match?(@control, value)

  @doc "Present, at most `max` characters, no control characters but line breaks and tabs."
  @spec multi_line?(String.t() | nil, pos_integer()) :: boolean()
  def multi_line?(value, max), do: present?(value, max) and not Regex.match?(@control_except_breaks, value)

  @doc "A plausible email address of at most 254 characters."
  @spec email?(String.t() | nil) :: boolean()
  def email?(value), do: single_line?(value, 254) and Regex.match?(@email, value)

  @doc "The fields whose check failed, in order."
  @spec failed([{atom(), boolean()}]) :: [atom()]
  def failed(checks), do: for({field, false} <- checks, do: field)

  defp present?(value, max), do: is_binary(value) and value != "" and String.length(value) <= max
end
