defmodule NotifyGate.Events do
  use Ash.Domain, otp_app: :notify_gate, extensions: [AshAdmin.Domain]

  admin do
    show? true
  end

  resources do
    resource NotifyGate.Events.Project
    resource NotifyGate.Events.Module
    resource NotifyGate.Events.Channel
    resource NotifyGate.Events.Connector
    resource NotifyGate.Events.Template
    resource NotifyGate.Events.ApiKey
    resource NotifyGate.Events.InboundWebhook
    resource NotifyGate.Events.RateLimit
    resource NotifyGate.Events.EventTemplate
    resource NotifyGate.Events.Rule
    resource NotifyGate.Events.Event
    resource NotifyGate.Events.EventLog
  end
end
