defmodule NotifyGate.Accounts do
  use Ash.Domain, otp_app: :notify_gate, extensions: [AshAdmin.Domain]

  admin do
    show? true
  end

  resources do
    resource NotifyGate.Accounts.Token
    resource NotifyGate.Accounts.User
    resource NotifyGate.Accounts.ApiKey
  end
end
