defmodule GetInTouch.CalDAV.Multistatus do
  @moduledoc """
  Reads the `207 Multi-Status` answer of a CalDAV `REPORT`: one entry per
  resource with its href, ETag and `calendar-data`.

  Parsed with `:xmerl`, which refuses entity declarations, so a hostile
  answer can't expand entities.
  """
  require Record

  Record.defrecordp(:xml_element, :xmlElement, Record.extract(:xmlElement, from_lib: "xmerl/include/xmerl.hrl"))
  Record.defrecordp(:xml_text, :xmlText, Record.extract(:xmlText, from_lib: "xmerl/include/xmerl.hrl"))

  @dav :"DAV:"
  @caldav :"urn:ietf:params:xml:ns:caldav"

  @type resource :: %{href: String.t(), etag: String.t() | nil, data: String.t()}

  @doc "The resources with calendar data in a multistatus body."
  @spec parse(binary()) :: {:ok, [resource()]} | {:error, :invalid_xml}
  def parse(body) do
    {document, _rest} =
      body |> :binary.bin_to_list() |> :xmerl_scan.string(namespace_conformant: true, quiet: true)

    {:ok, document |> children({@dav, :response}) |> Enum.flat_map(&resource/1)}
  catch
    :exit, _reason -> {:error, :invalid_xml}
  end

  defp resource(response) do
    href = response |> children({@dav, :href}) |> text()

    props =
      response
      |> children({@dav, :propstat})
      |> Enum.filter(&ok_propstat?/1)
      |> Enum.flat_map(&children(&1, {@dav, :prop}))

    data = props |> Enum.flat_map(&children(&1, {@caldav, :"calendar-data"})) |> text()
    etag = props |> Enum.flat_map(&children(&1, {@dav, :getetag})) |> text()

    if href && data, do: [%{href: URI.decode(href), etag: etag, data: data}], else: []
  end

  # A propstat without status counts as OK; some servers leave it out.
  defp ok_propstat?(propstat) do
    case propstat |> children({@dav, :status}) |> text() do
      nil -> true
      status -> String.contains?(status, " 200 ")
    end
  end

  defp children(element, name) do
    element
    |> xml_element(:content)
    |> Enum.filter(&(Record.is_record(&1, :xmlElement) and xml_element(&1, :expanded_name) == name))
  end

  defp text([]), do: nil

  defp text([element | _rest]) do
    element
    |> xml_element(:content)
    |> Enum.filter(&Record.is_record(&1, :xmlText))
    |> Enum.map_join(&(&1 |> xml_text(:value) |> List.to_string()))
    |> String.trim()
    |> case do
      "" -> nil
      text -> text
    end
  end
end
