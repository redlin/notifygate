defmodule NotifyGate.Workspaces do
  use Ash.Domain, otp_app: :notify_gate, extensions: [AshAdmin.Domain]

  admin do
    show? true
  end

  resources do
    resource NotifyGate.Workspaces.Workspace
    resource NotifyGate.Workspaces.Membership
  end
end
