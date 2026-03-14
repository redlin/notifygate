defmodule NotifyGate.Channels.Telegram do
  @moduledoc """
  Sends notifications to Telegram via Bot API.
  Supports sending messages to groups, channels, and private chats.
  """

  require Logger

  def send(config, message, _event) do
    bot_token = config["bot_token"]
    chat_id = config["chat_id"]

    cond do
      is_nil(bot_token) or bot_token == "" ->
        {:error, :missing_bot_token}

      is_nil(chat_id) or chat_id == "" ->
        {:error, :missing_chat_id}

      true ->
        url = "https://api.telegram.org/bot#{bot_token}/sendMessage"

        body = %{
          chat_id: chat_id,
          text: message,
          parse_mode: "HTML"
        }

        # Proxy only in dev for regions with restricted access
        connect_opts =
          if Application.get_env(:notify_gate, :env) == :dev do
            [timeout: 10_000, proxy: {:http, "127.0.0.1", 7890, []}]
          else
            [timeout: 10_000]
          end

        req =
          Req.new(
            base_url: url,
            retry: false,
            connect_options: connect_opts,
            receive_timeout: 10_000
          )

        case Req.post(req, json: body) do
          {:ok, %{status: 200, body: %{"ok" => true}}} ->
            {:ok, %{status: 200}}

          {:ok, %{status: 200, body: %{"ok" => false, "description" => error}}} ->
            Logger.warning("Telegram API error: #{error}")
            {:error, {:api_error, error}}

          {:ok, %{status: status, body: response_body}} ->
            Logger.warning("Telegram request failed: #{status} - #{inspect(response_body)}")
            {:error, {:http_error, status, response_body}}

          {:error, reason} ->
            Logger.error("Telegram request error: #{inspect(reason)}")
            {:error, reason}
        end
    end
  end
end
