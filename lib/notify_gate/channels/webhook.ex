defmodule NotifyGate.Channels.Webhook do
  @moduledoc """
  Sends notifications to generic webhook endpoints.
  """

  require Logger

  def send(config, message, event) do
    url = config["url"]
    method = config["method"] || "POST"
    headers = config["headers"] || []

    if is_nil(url) || url == "" do
      {:error, :missing_webhook_url}
    else
      # Auto-detect service type from URL and format payload accordingly
      body = build_payload(url, message, event)

      request_headers = Enum.map(headers, fn {k, v} -> {k, v} end)

      Logger.info("📤 Sending webhook to: #{url} (method: #{method})")
      Logger.debug("Webhook body: #{inspect(body)}")

      result =
        case String.upcase(method) do
          "POST" ->
            Req.post(url, json: body, headers: request_headers)

          "PUT" ->
            Req.put(url, json: body, headers: request_headers)

          _ ->
            {:error, :unsupported_method}
        end

      case result do
        {:ok, %{status: status}} when status in 200..299 ->
          {:ok, %{status: status}}

        {:ok, %{status: status, body: response_body}} ->
          Logger.warning("Webhook failed: #{status} - #{inspect(response_body)}")
          {:error, {:http_error, status, response_body}}

        {:error, reason} ->
          Logger.error("Webhook error: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  # Build payload based on detected service type from URL
  defp build_payload(url, message, event) do
    cond do
      # Feishu/Lark webhook
      String.contains?(url, "feishu.cn") or String.contains?(url, "larksuite.com") ->
        %{
          msg_type: "text",
          content: %{
            text: message
          }
        }

      # Slack webhook
      String.contains?(url, "slack.com") ->
        %{
          text: message
        }

      # Discord webhook
      String.contains?(url, "discord.com") or String.contains?(url, "discordapp.com") ->
        %{
          content: message
        }

      # Generic webhook (default)
      true ->
        %{
          event_id: event.id,
          title: event.title,
          content: event.content,
          message: message,
          level: to_string(event.level),
          project: event.project,
          module: event.module,
          tags: event.tags,
          metadata: event.metadata,
          occurred_at: DateTime.to_iso8601(event.occurred_at)
        }
    end
  end
end
