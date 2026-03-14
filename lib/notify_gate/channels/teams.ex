defmodule NotifyGate.Channels.Teams do
  @moduledoc """
  Sends notifications to Microsoft Teams via Power Automate Workflow webhook.
  Uses Adaptive Cards format (v1.4) for modern Teams integrations.
  """

  require Logger

  def send(config, message, _event) do
    webhook_url = config["webhook_url"]

    cond do
      is_nil(webhook_url) or webhook_url == "" ->
        {:error, :missing_webhook_url}

      true ->
        adaptive_cards = [
          %{
            "type" => "AdaptiveCard",
            "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json",
            "version" => "1.4",
            "body" => [
              %{
                "type" => "TextBlock",
                "text" => message,
                "wrap" => true
              }
            ]
          }
        ]

        case Req.post(webhook_url, json: adaptive_cards) do
          # Workflows commonly return 202 Accepted (indicating Flow triggered)
          {:ok, %{status: status}} when status in 200..299 ->
            {:ok, %{status: status}}

          {:ok, %{status: status, body: response_body}} ->
            Logger.warning("Teams workflow webhook failed: #{status} - #{inspect(response_body)}")
            {:error, {:http_error, status, response_body}}

          {:error, reason} ->
            Logger.error("Teams workflow webhook error: #{inspect(reason)}")
            {:error, reason}
        end
    end
  end
end
