defmodule GetInTouch.CalDAV do
  @moduledoc """
  The CalDAV requests the service needs, over `Req` with Basic Auth.

    * `events/4`: `REPORT calendar-query` with `expand`, so the server returns
      recurring events as single instances.
    * `create/3`: `PUT` with `If-None-Match: *`: the server rejects a second
      write to the same resource with `412`.
    * `fetch/2` and `delete/3`: read and remove one booking.

  Tested against Horde DAV (SabreDAV 1.8, Hetzner webmail). Extra `Req`
  options (tests use a `Req.Test` stub) come from
  `config :get_in_touch, GetInTouch.CalDAV, req_options: [...]`.
  """
  alias GetInTouch.CalDAV.Multistatus

  @type auth :: {username :: String.t(), password :: String.t()}
  @type error :: {:error, {:http_status, pos_integer()} | :invalid_xml | Exception.t()}

  @doc "The calendar resources with events between `from` and `to`, recurring ones expanded."
  @spec events(String.t(), DateTime.t(), DateTime.t(), auth()) :: {:ok, [Multistatus.resource()]} | error()
  def events(collection_url, from, to, auth) do
    body = calendar_query(format(from), format(to))

    # A string: Finch only takes standard methods as atoms.
    case request(auth, method: "REPORT", url: collection_url, headers: [depth: "1"], body: body, xml?: true) do
      {:ok, %Req.Response{status: 207, body: body}} -> Multistatus.parse(body)
      {:ok, %Req.Response{status: status}} -> {:error, {:http_status, status}}
      {:error, exception} -> {:error, exception}
    end
  end

  @doc "Reads one resource: its iCalendar text and ETag."
  @spec fetch(String.t(), auth()) :: {:ok, %{data: String.t(), etag: String.t() | nil}} | {:error, :not_found} | error()
  def fetch(url, auth) do
    case request(auth, method: :get, url: url) do
      {:ok, %Req.Response{status: 200, body: body} = response} -> {:ok, %{data: body, etag: etag(response)}}
      {:ok, %Req.Response{status: status}} when status in [404, 410] -> {:error, :not_found}
      {:ok, %Req.Response{status: status}} -> {:error, {:http_status, status}}
      {:error, exception} -> {:error, exception}
    end
  end

  @doc "Creates a resource. `{:error, :exists}` when it is already there."
  @spec create(String.t(), String.t(), auth()) :: :ok | {:error, :exists} | error()
  def create(url, ics, auth) do
    headers = ["if-none-match": "*", "content-type": "text/calendar; charset=utf-8"]

    case request(auth, method: :put, url: url, headers: headers, body: ics) do
      {:ok, %Req.Response{status: status}} when status in [200, 201, 204] -> :ok
      {:ok, %Req.Response{status: 412}} -> {:error, :exists}
      {:ok, %Req.Response{status: status}} -> {:error, {:http_status, status}}
      {:error, exception} -> {:error, exception}
    end
  end

  @doc """
  Deletes a resource. With an ETag, only if it is unchanged
  (`{:error, :changed}` otherwise). `{:error, :not_found}` when it is gone.
  """
  @spec delete(String.t(), String.t() | nil, auth()) :: :ok | {:error, :not_found | :changed} | error()
  def delete(url, etag, auth) do
    headers = if etag, do: ["if-match": etag], else: []

    case request(auth, method: :delete, url: url, headers: headers) do
      {:ok, %Req.Response{status: status}} when status in [200, 204] -> :ok
      {:ok, %Req.Response{status: status}} when status in [404, 410] -> {:error, :not_found}
      {:ok, %Req.Response{status: 412}} -> {:error, :changed}
      {:ok, %Req.Response{status: status}} -> {:error, {:http_status, status}}
      {:error, exception} -> {:error, exception}
    end
  end

  @doc """
  The absolute URL of an href from a multistatus answer (decoded, as
  `GetInTouch.CalDAV.Multistatus` returns it).

      iex> GetInTouch.CalDAV.resolve("https://dav.example/cal/main/", "/cal/user@example.com/a b.ics")
      "https://dav.example/cal/user@example.com/a%20b.ics"
  """
  @spec resolve(String.t(), String.t()) :: String.t()
  def resolve(base_url, href), do: base_url |> URI.merge(URI.encode(href)) |> URI.to_string()

  defp request(auth, options) do
    {xml?, options} = Keyword.pop(options, :xml?, false)
    {username, password} = auth

    options =
      if xml?,
        do: Keyword.update(options, :headers, [], &[{:"content-type", "application/xml; charset=utf-8"} | &1]),
        else: options

    [
      auth: {:basic, "#{username}:#{password}"},
      # PUT with If-None-Match must not be retried: a retry after a lost
      # answer would see its own event and report the slot as taken.
      retry: false,
      receive_timeout: 15_000,
      redirect: false,
      decode_body: false
    ]
    |> Keyword.merge(Application.get_env(:get_in_touch, __MODULE__, [])[:req_options] || [])
    |> Req.request(options)
  end

  defp etag(response) do
    case Req.Response.get_header(response, "etag") do
      [etag | _rest] -> etag
      [] -> nil
    end
  end

  defp format(datetime), do: datetime |> DateTime.shift_zone!("Etc/UTC") |> Calendar.strftime("%Y%m%dT%H%M%SZ")

  defp calendar_query(from, to) do
    """
    <?xml version="1.0" encoding="utf-8"?>
    <C:calendar-query xmlns:D="DAV:" xmlns:C="urn:ietf:params:xml:ns:caldav">
      <D:prop>
        <D:getetag/>
        <C:calendar-data>
          <C:expand start="#{from}" end="#{to}"/>
        </C:calendar-data>
      </D:prop>
      <C:filter>
        <C:comp-filter name="VCALENDAR">
          <C:comp-filter name="VEVENT">
            <C:time-range start="#{from}" end="#{to}"/>
          </C:comp-filter>
        </C:comp-filter>
      </C:filter>
    </C:calendar-query>
    """
  end
end
