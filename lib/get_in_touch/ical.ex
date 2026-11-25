defmodule GetInTouch.ICal do
  @moduledoc """
  Just enough iCalendar (RFC 5545) for the service: reading the events a
  CalDAV server returns, and writing the service's own events and invites.

  Reading resolves every time to UTC:

    * `20261203T090000Z`: UTC.
    * `TZID=Europe/Vienna:20261203T100000`: local time in that zone. An unknown
      `TZID` (e.g. a Windows zone name) counts as `default_zone`.
    * floating `20261203T100000`: local time in `default_zone`.
    * `VALUE=DATE:20261224` (all-day): midnight in `default_zone`.

  A local time in a DST gap moves to the first valid time after it, an
  ambiguous one (the repeated hour in autumn) takes the first of the two.
  """
  alias GetInTouch.ICal.Event

  @x_prefix "X-GET-IN-TOUCH-"

  @doc "The `VEVENT`s in an iCalendar text."
  @spec events(String.t(), String.t()) :: [Event.t()]
  def events(text, default_zone) do
    text
    |> content_lines()
    |> vevents()
    |> Enum.flat_map(&to_event(&1, default_zone))
  end

  # Unfolds continuation lines (CRLF or LF followed by a space or tab) and
  # parses each line into {name, params, value}.
  defp content_lines(text) do
    text
    |> String.replace(~r/\r?\n[ \t]/, "")
    |> String.split(~r/\r?\n/, trim: true)
    |> Enum.flat_map(fn line ->
      case parse_line(line) do
        {:ok, parsed} -> [parsed]
        :error -> []
      end
    end)
  end

  # Collects the properties of every VEVENT, skipping nested components (VALARM).
  defp vevents(lines) do
    {events, _state} =
      Enum.reduce(lines, {[], :outside}, fn
        {"BEGIN", _params, "VEVENT"}, {events, :outside} ->
          {events, {:event, [], 0}}

        {"END", _params, "VEVENT"}, {events, {:event, props, 0}} ->
          {[Enum.reverse(props) | events], :outside}

        {"BEGIN", _params, _other}, {events, {:event, props, depth}} ->
          {events, {:event, props, depth + 1}}

        {"END", _params, _other}, {events, {:event, props, depth}} when depth > 0 ->
          {events, {:event, props, depth - 1}}

        prop, {events, {:event, props, 0}} ->
          {events, {:event, [prop | props], 0}}

        _line, state ->
          state
      end)

    Enum.reverse(events)
  end

  defp to_event(props, default_zone) do
    with {params, value} <- prop(props, "DTSTART"),
         {:ok, start, all_day?} <- parse_time(value, params, default_zone),
         {:ok, finish} <- event_end(props, start, all_day?, default_zone) do
      [
        %Event{
          uid: text_value(props, "UID"),
          start: start,
          end: finish,
          all_day?: all_day?,
          transparent?: upcase_value(props, "TRANSP") == "TRANSPARENT",
          cancelled?: upcase_value(props, "STATUS") == "CANCELLED",
          recurring?: prop(props, "RRULE") != nil,
          x_props: x_props(props)
        }
      ]
    else
      _invalid -> []
    end
  end

  defp event_end(props, start, all_day?, default_zone) do
    cond do
      match?({_params, _value}, prop(props, "DTEND")) ->
        {params, value} = prop(props, "DTEND")

        case parse_time(value, params, default_zone) do
          {:ok, finish, _all_day?} -> {:ok, finish}
          :error -> :error
        end

      match?({_params, _value}, prop(props, "DURATION")) ->
        {_params, value} = prop(props, "DURATION")

        with {:ok, seconds} <- parse_duration(value), do: {:ok, DateTime.shift(start, second: seconds)}

      # RFC 5545: a DATE start without end lasts one day, a DATE-TIME start ends at once.
      all_day? ->
        {:ok, DateTime.shift(start, day: 1)}

      true ->
        {:ok, start}
    end
  end

  defp prop(props, name) do
    Enum.find_value(props, fn
      {^name, params, value} -> {params, value}
      _other -> nil
    end)
  end

  defp text_value(props, name) do
    case prop(props, name) do
      {_params, value} -> unescape(value)
      nil -> nil
    end
  end

  defp upcase_value(props, name) do
    case prop(props, name) do
      {_params, value} -> value |> String.trim() |> String.upcase()
      nil -> nil
    end
  end

  defp x_props(props) do
    for {@x_prefix <> key, _params, value} <- props, into: %{} do
      {String.downcase(key), unescape(value)}
    end
  end

  @doc false
  # Public for tests: parses a DATE or DATE-TIME value with its params.
  @spec parse_time(String.t(), %{String.t() => String.t()}, String.t()) :: {:ok, DateTime.t(), boolean()} | :error
  def parse_time(value, params, default_zone) do
    value = String.trim(value)

    cond do
      params["VALUE"] == "DATE" or Regex.match?(~r/\A\d{8}\z/, value) ->
        with {:ok, date} <- parse_date(value),
             {:ok, start} <- local_to_utc(NaiveDateTime.new!(date, ~T[00:00:00]), default_zone) do
          {:ok, start, true}
        end

      String.ends_with?(value, "Z") ->
        with {:ok, naive} <- parse_naive(String.trim_trailing(value, "Z")) do
          {:ok, DateTime.from_naive!(naive, "Etc/UTC"), false}
        end

      true ->
        with {:ok, naive} <- parse_naive(value),
             {:ok, utc} <- local_to_utc(naive, params["TZID"] || default_zone, default_zone) do
          {:ok, utc, false}
        end
    end
  end

  defp parse_date(<<y::binary-4, m::binary-2, d::binary-2>>) do
    with {y, ""} <- Integer.parse(y),
         {m, ""} <- Integer.parse(m),
         {d, ""} <- Integer.parse(d),
         {:ok, date} <- Date.new(y, m, d) do
      {:ok, date}
    else
      _invalid -> :error
    end
  end

  defp parse_date(_value), do: :error

  defp parse_naive(<<date::binary-8, "T", h::binary-2, mi::binary-2, s::binary-2>>) do
    with {:ok, date} <- parse_date(date),
         {h, ""} <- Integer.parse(h),
         {mi, ""} <- Integer.parse(mi),
         {s, ""} <- Integer.parse(s),
         {:ok, time} <- Time.new(h, mi, min(s, 59)) do
      {:ok, NaiveDateTime.new!(date, time)}
    else
      _invalid -> :error
    end
  end

  defp parse_naive(_value), do: :error

  defp local_to_utc(naive, zone, fallback_zone \\ nil) do
    case DateTime.from_naive(naive, zone) do
      {:ok, local} -> {:ok, DateTime.shift_zone!(local, "Etc/UTC")}
      {:ambiguous, first, _second} -> {:ok, DateTime.shift_zone!(first, "Etc/UTC")}
      {:gap, _before, just_after} -> {:ok, DateTime.shift_zone!(just_after, "Etc/UTC")}
      {:error, _reason} when fallback_zone not in [nil, zone] -> local_to_utc(naive, fallback_zone)
      {:error, _reason} -> :error
    end
  end

  @doc """
  Parses a `DURATION` value into seconds. Days count as 24 hours.

      iex> GetInTouch.ICal.parse_duration("PT1H30M")
      {:ok, 5400}

      iex> GetInTouch.ICal.parse_duration("P1W2D")
      {:ok, 777600}
  """
  @spec parse_duration(String.t()) :: {:ok, integer()} | :error
  def parse_duration(value) do
    case Regex.run(~r/\A([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?\z/, String.trim(value)) do
      [_match, sign | parts] ->
        [w, d, h, m, s] = parts |> Enum.concat(List.duplicate("", 5)) |> Enum.take(5) |> Enum.map(&to_int/1)
        seconds = (((w * 7 + d) * 24 + h) * 60 + m) * 60 + s
        {:ok, if(sign == "-", do: -seconds, else: seconds)}

      nil ->
        :error
    end
  end

  defp to_int(""), do: 0
  defp to_int(digits), do: String.to_integer(digits)

  # NAME;PARAM=a;PARAM="b;c":value. The value starts after the first colon
  # outside quotes.
  defp parse_line(line) do
    case split_unquoted(line, ?:) do
      [head, value] ->
        [name | params] = split_all_unquoted(head, ?;)
        {:ok, {String.upcase(name), parse_params(params), value}}

      _no_colon ->
        :error
    end
  end

  defp parse_params(params) do
    Map.new(params, fn param ->
      case String.split(param, "=", parts: 2) do
        [key, value] -> {String.upcase(key), String.trim(value, "\"")}
        [key] -> {String.upcase(key), ""}
      end
    end)
  end

  # Splits at the first `char` outside double quotes: [before, after], or
  # [string] when there is none.
  defp split_unquoted(string, char), do: split_unquoted(string, char, false, [])

  defp split_unquoted(<<?", rest::binary>>, char, quoted?, acc), do: split_unquoted(rest, char, not quoted?, [?" | acc])
  defp split_unquoted(<<char, rest::binary>>, char, false, acc), do: [reversed_binary(acc), rest]
  defp split_unquoted(<<byte, rest::binary>>, char, quoted?, acc), do: split_unquoted(rest, char, quoted?, [byte | acc])
  defp split_unquoted(<<>>, _char, _quoted?, acc), do: [reversed_binary(acc)]

  defp reversed_binary(bytes), do: bytes |> Enum.reverse() |> IO.iodata_to_binary()

  defp split_all_unquoted(string, char) do
    case split_unquoted(string, char) do
      [head, rest] -> [head | split_all_unquoted(rest, char)]
      [last] -> [last]
    end
  end

  defp unescape(value) do
    Regex.replace(~r/\\([\\;,nN])/, value, fn
      _match, "n" -> "\n"
      _match, "N" -> "\n"
      _match, char -> char
    end)
  end

  ## Writing

  @typedoc """
  A property to write: `{name, value}` or `{name, params, value}`. A value is a
  `DateTime` (written in UTC), `{:text, string}` (escaped) or a raw string.
  """
  @type property ::
          {String.t(), value()} | {String.t(), [{String.t(), String.t()}], value()}
  @type value :: DateTime.t() | {:text, String.t()} | String.t()

  @doc """
  A complete `VCALENDAR` with one `VEVENT`, CRLF line endings and lines folded
  at 75 octets. `method` is `"REQUEST"`, `"CANCEL"` or `nil` (stored events).
  """
  @spec calendar(String.t() | nil, [property()]) :: String.t()
  def calendar(method, event_properties) do
    method_line = if method, do: [{"METHOD", method}], else: []

    [
      [{"BEGIN", "VCALENDAR"}, {"VERSION", "2.0"}, {"PRODID", "-//get-in-touch//EN"}, {"CALSCALE", "GREGORIAN"}],
      method_line,
      [{"BEGIN", "VEVENT"}],
      event_properties,
      [{"END", "VEVENT"}, {"END", "VCALENDAR"}]
    ]
    |> Enum.concat()
    |> Enum.map_join(&(&1 |> encode_property() |> fold() |> Kernel.<>("\r\n")))
  end

  @doc "The name of an `X-GET-IN-TOUCH-*` property."
  @spec x_name(String.t()) :: String.t()
  def x_name(key), do: @x_prefix <> String.upcase(key)

  defp encode_property({name, value}), do: encode_property({name, [], value})

  defp encode_property({name, params, value}) do
    params = Enum.map_join(params, fn {key, param} -> ";#{key}=#{quote_param(param)}" end)
    "#{name}#{params}:#{encode_value(value)}"
  end

  defp encode_value(%DateTime{} = datetime) do
    datetime |> DateTime.shift_zone!("Etc/UTC") |> DateTime.truncate(:second) |> Calendar.strftime("%Y%m%dT%H%M%SZ")
  end

  defp encode_value({:text, text}) do
    text
    |> String.replace("\\", "\\\\")
    |> String.replace(";", "\\;")
    |> String.replace(",", "\\,")
    |> String.replace(~r/\r?\n/, "\\n")
  end

  defp encode_value(raw) when is_binary(raw), do: String.replace(raw, ~r/[\r\n]/, "")

  # Parameter values with : ; or , must be quoted; quotes themselves are not allowed.
  defp quote_param(value) do
    value = String.replace(value, ~r/["\r\n]/, "")
    if String.contains?(value, [":", ";", ","]), do: ~s("#{value}"), else: value
  end

  # Lines longer than 75 octets continue on the next line after a space,
  # without splitting a UTF-8 character.
  defp fold(line) when byte_size(line) <= 75, do: line

  defp fold(line) do
    {head, rest} = split_at_octets(line, 75)
    head <> "\r\n " <> fold_rest(rest)
  end

  defp fold_rest(rest) when byte_size(rest) <= 74, do: rest

  defp fold_rest(rest) do
    {head, rest} = split_at_octets(rest, 74)
    head <> "\r\n " <> fold_rest(rest)
  end

  defp split_at_octets(string, max) do
    string
    |> String.codepoints()
    |> Enum.reduce_while({"", 0}, fn char, {acc, size} ->
      if size + byte_size(char) > max, do: {:halt, {acc, size}}, else: {:cont, {acc <> char, size + byte_size(char)}}
    end)
    |> then(fn {head, size} -> {head, binary_part(string, size, byte_size(string) - size)} end)
  end
end
