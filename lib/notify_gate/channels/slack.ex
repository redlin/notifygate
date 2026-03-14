defmodule NotifyGate.Channels.Slack do
  @moduledoc """
  Sends notifications to Slack via webhook or bot token.
  """

  require Logger

  def send(config, message, _event) do
    webhook_url = config["webhook_url"]
    bot_token = config["bot_token"]
    channel = config["default_channel"]

    cond do
      webhook_url ->
        send_via_webhook(webhook_url, message)

      bot_token && channel ->
        send_via_bot(bot_token, channel, message)

      true ->
        {:error, :missing_config}
    end
  end

  defp send_via_webhook(webhook_url, message) do
    body = %{
      text: message,
      blocks: [
        %{
          type: "section",
          text: %{
            type: "mrkdwn",
            text: message
          }
        }
      ]
    }

    case Req.post(webhook_url, json: body) do
      {:ok, %{status: status}} when status in 200..299 ->
        {:ok, %{status: status}}

      {:ok, %{status: status, body: response_body}} ->
        Logger.warning("Slack webhook failed: #{status} - #{inspect(response_body)}")
        {:error, {:http_error, status, response_body}}

      {:error, reason} ->
        Logger.error("Slack webhook error: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp send_via_bot(bot_token, channel, message) do
    url = "https://slack.com/api/chat.postMessage"

    body = %{
      channel: channel,
      text: message
    }

    headers = [{"authorization", "Bearer #{bot_token}"}]

    case Req.post(url, json: body, headers: headers) do
      {:ok, %{status: 200, body: %{"ok" => true}}} ->
        {:ok, %{status: 200}}

      {:ok, %{body: %{"error" => error}}} ->
        Logger.warning("Slack API error: #{error}")
        {:error, {:api_error, error}}

      {:error, reason} ->
        Logger.error("Slack API request error: #{inspect(reason)}")
        {:error, reason}
    end
  end
end
