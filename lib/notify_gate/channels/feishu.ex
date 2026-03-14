defmodule NotifyGate.Channels.Feishu do
  @moduledoc """
  Sends notifications to Feishu (Lark) via webhook or OpenAPI.
  """

  require Logger

  def send(config, message, _event) do
    webhook_url = config["webhook_url"]
    app_id = config["app_id"]
    app_secret = config["app_secret"]
    chat_id = config["default_chat_id"]

    cond do
      webhook_url ->
        send_via_webhook(webhook_url, message)

      app_id && app_secret && chat_id ->
        send_via_openapi(app_id, app_secret, chat_id, message)

      true ->
        {:error, :missing_config}
    end
  end

  defp send_via_webhook(webhook_url, message) do
    body = %{
      msg_type: "text",
      content: %{
        text: message
      }
    }

    case Req.post(webhook_url, json: body) do
      {:ok, %{status: 200, body: %{"code" => 0}}} ->
        {:ok, %{status: 200}}

      {:ok, %{body: %{"code" => code, "msg" => msg}}} ->
        Logger.warning("Feishu webhook failed: #{code} - #{msg}")
        {:error, {:api_error, code, msg}}

      {:error, reason} ->
        Logger.error("Feishu webhook error: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp send_via_openapi(app_id, app_secret, chat_id, message) do
    # Get tenant access token
    with {:ok, token} <- get_tenant_access_token(app_id, app_secret),
         {:ok, result} <- send_message(token, chat_id, message) do
      {:ok, result}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp get_tenant_access_token(app_id, app_secret) do
    url = "https://open.feishu.cn/open-apis/auth/v3/tenant_access_token/internal"

    body = %{
      app_id: app_id,
      app_secret: app_secret
    }

    case Req.post(url, json: body) do
      {:ok, %{status: 200, body: %{"code" => 0, "tenant_access_token" => token}}} ->
        {:ok, token}

      {:ok, %{body: %{"code" => code, "msg" => msg}}} ->
        Logger.error("Failed to get Feishu token: #{code} - #{msg}")
        {:error, {:auth_error, code, msg}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp send_message(token, chat_id, message) do
    url = "https://open.feishu.cn/open-apis/im/v1/messages"

    params = %{receive_id_type: "chat_id"}

    body = %{
      receive_id: chat_id,
      msg_type: "text",
      content: Jason.encode!(%{text: message})
    }

    headers = [{"authorization", "Bearer #{token}"}]

    case Req.post(url, json: body, params: params, headers: headers) do
      {:ok, %{status: 200, body: %{"code" => 0}}} ->
        {:ok, %{status: 200}}

      {:ok, %{body: %{"code" => code, "msg" => msg}}} ->
        Logger.warning("Feishu send message failed: #{code} - #{msg}")
        {:error, {:api_error, code, msg}}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
