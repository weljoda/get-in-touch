defmodule GetInTouch.EnvValue do
  @moduledoc """
  Parsing of raw values from environment variables. Errors name the variable,
  so a wrong setting is easy to find when the app refuses to start.
  """
  alias GetInTouch.Origin

  @doc "`true`/`1` or `false`/`0`; `default` when unset."
  @spec boolean!(term(), String.t(), boolean()) :: boolean()
  def boolean!(value, name, default) do
    case value do
      nil -> default
      "" -> default
      value when value in [true, "true", "1"] -> true
      value when value in [false, "false", "0"] -> false
      other -> raise ArgumentError, "#{name} must be true or false, got: #{inspect(other)}"
    end
  end

  @doc "A positive integer; `default` when unset."
  @spec positive_integer!(term(), String.t(), pos_integer()) :: pos_integer()
  def positive_integer!(value, _name, default) when value in [nil, ""], do: default
  def positive_integer!(value, _name, _default) when is_integer(value) and value > 0, do: value

  def positive_integer!(value, name, _default) do
    case Integer.parse(to_string(value)) do
      {integer, ""} when integer > 0 -> integer
      _invalid -> raise ArgumentError, "#{name} must be a positive integer, got: #{inspect(value)}"
    end
  end

  @doc "A non-negative integer; `default` when unset."
  @spec non_negative_integer!(term(), String.t(), non_neg_integer()) :: non_neg_integer()
  def non_negative_integer!(value, name, default) do
    if value in [0, "0"], do: 0, else: positive_integer!(value, name, default)
  end

  @doc "`count/seconds` as `{count, window_ms}`; `default` when unset."
  @spec rate_limit!(term(), String.t(), {pos_integer(), pos_integer()}) :: {pos_integer(), pos_integer()}
  def rate_limit!(value, _name, default) when value in [nil, ""], do: default

  def rate_limit!(value, name, _default) do
    with [count, seconds] <- String.split(value, "/"),
         {count, ""} when count > 0 <- Integer.parse(count),
         {seconds, ""} when seconds > 0 <- Integer.parse(seconds) do
      {count, seconds * 1000}
    else
      _invalid -> raise ArgumentError, "#{name} must look like 5/3600 (count/seconds), got: #{inspect(value)}"
    end
  end

  @doc "A value that must be set; `context` says why it is required."
  @spec required!(term(), String.t(), String.t()) :: String.t()
  def required!(value, name, context) do
    if is_binary(value) and value != "" do
      value
    else
      raise ArgumentError, "environment variable #{name} is missing (#{context})"
    end
  end

  @doc "A required absolute http(s) URL."
  @spec url!(term(), String.t(), String.t()) :: String.t()
  def url!(value, name, context) do
    url = required!(value, name, context)
    _origin = Origin.from_url!(url)
    url
  rescue
    error in ArgumentError -> reraise ArgumentError, "#{name}: #{Exception.message(error)}", __STACKTRACE__
  end

  @doc """
  An optional `https://` URL that goes into an HTML attribute and whose
  origin goes into the Content-Security-Policy: no whitespace, quotes,
  angle brackets, backslashes, `;` or `,`. `nil` when unset.
  """
  @spec optional_https_url!(term(), String.t()) :: String.t() | nil
  def optional_https_url!(value, _name) when value in [nil, ""], do: nil

  def optional_https_url!(value, name) do
    with true <- is_binary(value) and Regex.match?(~r/\Ahttps:\/\/[^\s;,'"<>\\]+\z/, value),
         %URI{host: host} when host not in [nil, ""] <- URI.parse(value) do
      value
    else
      _invalid -> raise ArgumentError, "#{name} must be an https:// URL, got: #{inspect(value)}"
    end
  end

  @doc "A list separated by spaces or commas; `[]` when unset."
  @spec list(term()) :: [String.t()]
  def list(value) when is_binary(value), do: String.split(value, [" ", ","], trim: true)
  def list(_unset), do: []
end
