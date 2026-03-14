defmodule NotifyGate.Accounts.User.Senders.SendNewUserConfirmationEmail do
  @moduledoc """
  Sends an email for a new user to confirm their email address.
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
    |> subject("Confirm your email address")
    |> html_body(body_html(user.email, token))
    |> Mailer.deliver!()
  end

  defp body_html(email, token) do
    confirmation_url = url(~p"/confirm_new_user/#{token}")

    """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
    </head>
    <body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; line-height: 1.6; color: #374151; margin: 0; padding: 0;">
      <div style="max-width: 600px; margin: 0 auto; padding: 20px;">
        <div style="background: #1f2937; color: white; padding: 20px; border-radius: 8px 8px 0 0;">
          <h1 style="margin: 0; font-size: 20px;">Confirm Your Email</h1>
          <p style="margin: 10px 0 0 0; opacity: 0.9;">
            Welcome to NotifyGate!
          </p>
        </div>

        <div style="background: #f9fafb; padding: 20px; border: 1px solid #e5e7eb; border-top: none; border-radius: 0 0 8px 8px;">
          <p>Hi there,</p>

          <p>Thanks for signing up for NotifyGate! Please confirm your email address to activate your account.</p>

          <div style="background: #f0f9ff; padding: 15px; border-radius: 8px; margin: 20px 0;">
            <p style="margin: 0; color: #0369a1;">
              <strong>Email:</strong> #{email}
            </p>
          </div>

          <p>Click the button below to confirm your email address:</p>

          <div style="text-align: center; margin: 25px 0;">
            <a href="#{confirmation_url}" style="display: inline-block; background: #3b82f6; color: white; padding: 14px 28px; border-radius: 6px; text-decoration: none; font-weight: 600;">
              Confirm Email Address
            </a>
          </div>

          <p style="color: #6b7280; font-size: 14px;">
            Or copy and paste this link into your browser:
          </p>
          <p style="background: #f3f4f6; padding: 10px; border-radius: 4px; word-break: break-all; font-size: 13px; color: #4b5563;">
            #{confirmation_url}
          </p>

          <p style="color: #6b7280; font-size: 14px; margin-top: 20px;">
            If you didn't create an account with NotifyGate, you can safely ignore this email.
          </p>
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
