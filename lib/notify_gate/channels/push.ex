defmodule NotifyGate.Channels.Push do
  @moduledoc """
  Sends push notifications via FCM or APNS.
  """

  require Logger

  def send(config, message, event) do
    provider = config["provider"]

    case provider do
      "fcm" ->
        send_fcm(config, message, event)

      "apns" ->
        send_apns(config, message, event)

      _ ->
        {:error, :unknown_push_provider}
    end
  end

  defp send_fcm(config, message, event) do
    server_key = config["server_key"]
    topic = config["topic"] || config["topic_prefix"]

    if is_nil(server_key) || is_nil(topic) do
      {:error, :missing_fcm_config}
    else
      url = "https://fcm.googleapis.com/fcm/send"

      body = %{
        to: "/topics/#{topic}",
        notification: %{
          title: event.title,
          body: message
        },
        data: %{
          event_id: event.id,
          level: to_string(event.level)
        }
      }

      headers = [{"authorization", "key=#{server_key}"}]

      case Req.post(url, json: body, headers: headers) do
        {:ok, %{status: 200, body: %{"success" => 1}}} ->
          {:ok, %{status: 200}}

        {:ok, %{status: status, body: response_body}} ->
          Logger.warning("FCM send failed: #{status} - #{inspect(response_body)}")
          {:error, {:http_error, status, response_body}}

        {:error, reason} ->
          Logger.error("FCM error: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  defp send_apns(_config, _message, _event) do
    # APNS implementation would go here
    # For now, return not implemented
    {:error, :apns_not_implemented}
  end
end
