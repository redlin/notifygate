defmodule NotifyGate.Secrets do
  use AshAuthentication.Secret

  def secret_for(
        [:authentication, :tokens, :signing_secret],
        NotifyGate.Accounts.User,
        _opts,
        _context
      ) do
    Application.fetch_env(:notify_gate, :token_signing_secret)
  end
end
