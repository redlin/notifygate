defmodule NotifyGate.Accounts.User.Senders.SendPasswordResetEmail do
  @moduledoc """
  Sends a password reset email
  """

  use AshAuthentication.Sender
  use NotifyGateWeb, :verified_routes

  import Swoosh.Email

  alias NotifyGate.Mailer

  @impl true
  def send(user, token, _) do
    new()
    |> from(Application.get_env(:notify_gate, :mailer_from_email, "noreply@example.com"))
    |> to(to_string(user.email))
    |> subject("Reset your password")
    |> html_body(body_html(user.email, token))
    |> Mailer.deliver!()
  end

  defp body_html(email, token) do
    reset_url = url(~p"/reset-password/#{token}")

    """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
    </head>
    <body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; line-height: 1.6; color: #374151; margin: 0; padding: 0;">
      <div style="max-width: 600px; margin: 0 auto; padding: 20px;">
        <div style="background: #1f2937; color: white; padding: 20px; border-radius: 8px 8px 0 0;">
          <h1 style="margin: 0; font-size: 20px;">Reset Your Password</h1>
          <p style="margin: 10px 0 0 0; opacity: 0.9;">
            Password recovery request
          </p>
        </div>

        <div style="background: #f9fafb; padding: 20px; border: 1px solid #e5e7eb; border-top: none; border-radius: 0 0 8px 8px;">
          <p>Hi there,</p>

          <p>We received a request to reset the password for your NotifyGate account.</p>

          <div style="background: #f0f9ff; padding: 15px; border-radius: 8px; margin: 20px 0;">
            <p style="margin: 0; color: #0369a1;">
              <strong>Account:</strong> #{email}
            </p>
          </div>

          <p>Click the button below to set a new password:</p>

          <div style="text-align: center; margin: 25px 0;">
            <a href="#{reset_url}" style="display: inline-block; background: #3b82f6; color: white; padding: 14px 28px; border-radius: 6px; text-decoration: none; font-weight: 600;">
              Reset Password
            </a>
          </div>

          <p style="color: #6b7280; font-size: 14px;">
            Or copy and paste this link into your browser:
          </p>
          <p style="background: #f3f4f6; padding: 10px; border-radius: 4px; word-break: break-all; font-size: 13px; color: #4b5563;">
            #{reset_url}
          </p>

          <div style="background: #fef3c7; padding: 15px; border-radius: 8px; margin: 20px 0;">
            <p style="margin: 0; color: #92400e; font-size: 14px;">
              <strong>Security note:</strong> This link will expire soon. If you didn't request a password reset, you can safely ignore this email.
            </p>
          </div>
        </div>

        <div style="padding: 20px; color: #9ca3af; font-size: 12px; text-align: center;">
          <p>NotifyGate - Event Routing Made Simple</p>
        </div>
      </div>
    </body>
    </html>
    """
  end
end
