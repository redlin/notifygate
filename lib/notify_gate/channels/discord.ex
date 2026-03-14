defmodule NotifyGate.Channels.Discord do
  @moduledoc """
  Sends notifications to Discord via webhook.
  """

  require Logger

  @max_retries 3
  @retry_delay 1000

  def send(config, message, _event) do
    webhook_url = config["webhook_url"]

    if is_nil(webhook_url) || webhook_url == "" do
      {:error, :missing_webhook_url}
    else
      body = %{
        content: message
      }

      send_with_retry(webhook_url, body, @max_retries)
    end
  end

  defp send_with_retry(webhook_url, body, retries_left) do
    # Proxy only in dev for regions with restricted access
    connect_opts =
      if Application.get_env(:notify_gate, :env) == :dev do
        [timeout: 10_000, proxy: {:http, "127.0.0.1", 7890, []}]
      else
        [timeout: 10_000]
      end

    req =
      Req.new(
        base_url: webhook_url,
        retry: false,
        connect_options: connect_opts,
        receive_timeout: 10_000
      )

    case Req.post(req, json: body) do
      {:ok, %{status: status}} when status in 200..299 ->
        {:ok, %{status: status}}

      {:ok, %{status: 429, body: response_body}} when retries_left > 0 ->
        # Rate limited - retry after delay
        retry_after = get_retry_after(response_body)
        Logger.warning("Discord rate limited, retrying after #{retry_after}ms")
        Process.sleep(retry_after)
        send_with_retry(webhook_url, body, retries_left - 1)

      {:ok, %{status: status, body: response_body}} ->
        Logger.warning("Discord webhook failed: #{status} - #{inspect(response_body)}")
        {:error, {:http_error, status, response_body}}

      {:error, %Req.TransportError{reason: :closed}} when retries_left > 0 ->
        # Connection closed - retry with fresh connection
        Logger.warning("Discord connection closed, retrying (#{retries_left} attempts left)")
        Process.sleep(@retry_delay)
        send_with_retry(webhook_url, body, retries_left - 1)

      {:error, reason} ->
        Logger.error("Discord webhook error: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp get_retry_after(response_body) when is_map(response_body) do
    case response_body do
      %{"retry_after" => retry_after} when is_number(retry_after) ->
        # Discord returns retry_after in seconds
        trunc(retry_after * 1000)

      _ ->
        @retry_delay
    end
  end

  defp get_retry_after(_), do: @retry_delay
end
