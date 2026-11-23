defmodule GetInTouchWeb.ContactController do
  @moduledoc """
  `POST /contact`: the contact form of the static site posts here.

  The checks, in order:

    1. The `Origin` header must be an allowed origin. Otherwise `403`: the
       request does not come from the site's form.
    2. Per-IP rate limit. Over it: redirect to the error URL.
    3. Honeypot: a filled `website` field means a bot. The message is dropped,
       and the bot still gets the success redirect.
    4. Validation and delivery: success or error URL.

  Redirects are `303` to the URL configured for the form's `locale`, never to a
  URL from the request.
  """
  use GetInTouchWeb, :controller

  alias GetInTouch.Contact
  alias GetInTouch.RateLimiter
  alias GetInTouchWeb.Locale

  require Logger

  def create(conn, params) do
    config = Contact.Config.fetch!()
    locale = if Locale.supported?(params["locale"]), do: params["locale"], else: Locale.default()

    cond do
      not allowed_origin?(conn, config.allowed_origins) ->
        Logger.info("contact: rejected, origin not allowed")
        send_resp(conn, 403, "Forbidden")

      RateLimiter.check(:contact, conn.remote_ip, config.rate_limit) == :deny ->
        Logger.info("contact: rejected, rate limit reached")
        redirect_back(conn, config.error_urls[locale])

      honeypot_filled?(params) ->
        Logger.info("contact: dropped, honeypot filled")
        redirect_back(conn, config.success_urls[locale])

      sent?(params, locale) ->
        redirect_back(conn, config.success_urls[locale])

      true ->
        redirect_back(conn, config.error_urls[locale])
    end
  end

  defp sent?(params, locale) do
    case Contact.send_message(params, locale) do
      :ok ->
        Logger.info("contact: message sent")
        true

      {:error, {:invalid, fields}} ->
        Logger.info("contact: rejected, invalid #{Enum.join(fields, ", ")}")
        false

      {:error, :delivery_failed} ->
        false
    end
  end

  defp allowed_origin?(conn, allowed_origins) do
    case get_req_header(conn, "origin") do
      [origin] -> String.downcase(origin) in allowed_origins
      _missing -> false
    end
  end

  defp honeypot_filled?(params), do: params["website"] not in [nil, ""]

  defp redirect_back(conn, url), do: conn |> put_status(303) |> redirect(external: url)
end
