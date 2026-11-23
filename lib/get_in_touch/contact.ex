defmodule GetInTouch.Contact do
  @moduledoc """
  The contact form: validates a message and mails it to the site owner.

  Nothing is stored. The visitor gets no copy: a form that mails any text to an
  address typed into it would be a spam relay.
  """
  alias GetInTouch.Contact.Message
  alias GetInTouch.Contact.Notification
  alias GetInTouch.Mailer

  require Logger

  @doc "Validates the form fields and sends the message."
  @spec send_message(map(), String.t()) :: :ok | {:error, {:invalid, [Message.field()]}} | {:error, :delivery_failed}
  def send_message(params, locale) do
    with {:ok, message} <- validate(params, locale) do
      deliver(message)
    end
  end

  defp validate(params, locale) do
    case Message.new(params, locale) do
      {:ok, message} -> {:ok, message}
      {:error, fields} -> {:error, {:invalid, fields}}
    end
  end

  defp deliver(message) do
    case message |> Notification.build() |> Mailer.deliver() do
      {:ok, _metadata} ->
        :ok

      {:error, reason} ->
        # The reason comes from the mail server, not from the visitor's input.
        Logger.error("contact: mail delivery failed: #{inspect(reason)}")
        {:error, :delivery_failed}
    end
  end
end
