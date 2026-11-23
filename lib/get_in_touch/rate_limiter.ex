defmodule GetInTouch.RateLimiter do
  @moduledoc """
  Per-IP rate limits (Hammer, fixed window, counters in ETS).

  The app runs as one instance, and a restart that starts the counters afresh
  does no harm. IPv6 addresses are counted per /64 network, since one client
  usually gets a whole /64.

  Off with `config :get_in_touch, GetInTouch.RateLimiter, enabled?: false`:
  the test suite, whose requests all come from one address, would run into the
  limits. A test of a limit switches it on for itself.
  """
  use Hammer, backend: :ets

  @typedoc "`{limit, window_ms}`: at most `limit` hits per `window_ms`."
  @type limit :: {pos_integer(), pos_integer()}

  @doc "Counts a hit of `ip` in `bucket`, and tells whether it is within `limit`."
  @spec check(atom(), :inet.ip_address(), limit()) :: :allow | :deny
  def check(bucket, ip, {limit, window_ms}) do
    if enabled?() do
      case hit("#{bucket}:#{client_key(ip)}", window_ms, limit) do
        {:allow, _count} -> :allow
        {:deny, _retry_after_ms} -> :deny
      end
    else
      :allow
    end
  end

  defp client_key({a, b, c, d, _e, _f, _g, _h}), do: "#{:inet.ntoa({a, b, c, d, 0, 0, 0, 0})}/64"
  defp client_key(ip), do: to_string(:inet.ntoa(ip))

  defp enabled?, do: :get_in_touch |> Application.get_env(__MODULE__, []) |> Keyword.get(:enabled?, true)
end
