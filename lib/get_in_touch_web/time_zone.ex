defmodule GetInTouchWeb.TimeZone do
  @moduledoc """
  The visitor's time zone for the booking pages. `app.js` adds the browser's
  zone as `tz` parameter; without it, or for an unknown zone, the booking time
  zone counts. The select on the pages offers a short list of common zones.
  """

  @common ~w(
    Europe/Vienna Europe/Berlin Europe/Zurich Europe/London Europe/Dublin Europe/Lisbon Europe/Paris
    Europe/Amsterdam Europe/Rome Europe/Madrid Europe/Stockholm Europe/Warsaw Europe/Athens Europe/Istanbul
    Etc/UTC America/New_York America/Chicago America/Denver America/Los_Angeles America/Sao_Paulo
    Asia/Dubai Asia/Kolkata Asia/Singapore Asia/Tokyo Australia/Sydney
  )

  @doc "`param` when it is a known zone, otherwise `default`."
  @spec from_param(term(), String.t()) :: String.t()
  def from_param(param, default), do: if(valid?(param), do: param, else: default)

  @doc "Whether `zone` is a known time zone."
  @spec valid?(term()) :: boolean()
  def valid?(zone) when is_binary(zone) and byte_size(zone) < 64,
    do: match?({:ok, _}, DateTime.shift_zone(DateTime.utc_now(), zone))

  def valid?(_zone), do: false

  @doc "The zones for the select: the common ones, plus the current and the default."
  @spec options(String.t(), String.t()) :: [String.t()]
  def options(current, default), do: Enum.sort(Enum.uniq([current, default | @common]))
end
