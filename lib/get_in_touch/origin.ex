defmodule GetInTouch.Origin do
  @moduledoc """
  Web origins (`scheme://host[:port]`) in the form browsers send them in the
  `Origin` header: lowercase, without path, without the default port.
  """

  @doc """
  The origin of an absolute `http(s)` URL.

      iex> GetInTouch.Origin.from_url!("https://Example.com/kontakt/danke")
      "https://example.com"

      iex> GetInTouch.Origin.from_url!("http://localhost:4000/dev/contact?result=sent")
      "http://localhost:4000"
  """
  @spec from_url!(String.t()) :: String.t()
  def from_url!(url) do
    case URI.parse(url) do
      %URI{scheme: scheme, host: host, port: port} when scheme in ["http", "https"] and host not in [nil, ""] ->
        default_port = if scheme == "https", do: 443, else: 80
        port = if port == default_port, do: "", else: ":#{port}"
        "#{scheme}://#{String.downcase(host)}#{port}"

      _other ->
        raise ArgumentError, "#{inspect(url)} is not an absolute http(s) URL"
    end
  end

  @doc """
  Parses an origin given in config. Unlike `from_url!/1`, a path is an error,
  so a URL pasted by mistake is noticed.

      iex> GetInTouch.Origin.parse!("https://www.example.com")
      "https://www.example.com"
  """
  @spec parse!(String.t()) :: String.t()
  def parse!(origin) do
    case URI.parse(origin) do
      %URI{path: path, query: nil, fragment: nil} when path in [nil, "", "/"] -> from_url!(origin)
      _other -> raise ArgumentError, "#{inspect(origin)} is not an origin like https://example.com"
    end
  end
end
