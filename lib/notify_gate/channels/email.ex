defmodule NotifyGate.Channels.Email do
  @moduledoc """
  Sends notifications via email using Swoosh.
  """

  require Logger
  import Swoosh.Email

  def send(config, message, event) do
    to_email = config["to"]
    from_email = config["from"]
    subject = config["subject"] || event.title

    # Parse recipients - support comma-separated emails or list
    recipients = parse_recipients(to_email)

    Logger.info(
      "📧 Email.send called - to: #{inspect(recipients)}, from: #{inspect(from_email)}, subject: #{inspect(subject)}"
    )

    if Enum.empty?(recipients) || is_nil(from_email) do
      Logger.error(
        "📧 Missing email config - to: #{inspect(to_email)}, from: #{inspect(from_email)}"
      )

      {:error, :missing_email_config}
    else
      email =
        new()
        |> to(recipients)
        |> from(from_email)
        |> subject(subject)
        |> text_body(message)

      Logger.info("📧 Calling Mailer.deliver...")

      case NotifyGate.Mailer.deliver(email) do
        {:ok, _metadata} ->
          Logger.info("📧 Email delivered successfully to #{inspect(recipients)}")
          {:ok, %{status: :sent}}

        {:error, reason} ->
          Logger.error("📧 Email send error: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  defp parse_recipients(nil), do: []
  defp parse_recipients(""), do: []

  defp parse_recipients(recipients) when is_binary(recipients) do
    recipients
    |> String.split([",", ";"], trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_recipients(recipients) when is_list(recipients), do: recipients
  defp parse_recipients(_), do: []
end
