defmodule NotifyGate.Events.DefaultTemplates do
  @moduledoc """
  Default template presets for each channel type.
  Provides standard templates that users can select and customize.
  """

  # Common messaging templates shared across Slack, Discord, Feishu, Teams, Telegram
  @messaging_templates [
    %{
      id: "basic",
      name: "Basic Message",
      description: "Simple message with title and content",
      body: """
      📢 **{{title}}**
      {{content}}
      """,
      preview: """
      📢 **Alert: System Update**
      The system will undergo maintenance tonight.
      """
    },
    %{
      id: "detailed",
      name: "Detailed Alert",
      description: "Complete alert with all event fields and conditional sections",
      body: """
      🚨 **[{{level}}] {{title}}**

      {{content}}

      {{#priority}}⚡ Priority: {{priority}}{{/priority}}
      {{#environment}}🌍 Environment: {{environment}}{{/environment}}
      {{#project}}📦 Project: {{project}}{{/project}}
      {{#module}}🔧 Module: {{module}}{{/module}}
      {{#type}}📑 Type: {{type}}{{/type}}
      {{#source}}📍 Source: {{source}}{{/source}}

      {{#dedup_key}}🔑 Dedup Key: {{dedup_key}}{{/dedup_key}}
      {{#correlation_id}}🔗 Correlation ID: {{correlation_id}}{{/correlation_id}}
      {{#trace_id}}🔍 Trace ID: {{trace_id}}{{/trace_id}}
      {{#span_id}}📊 Span ID: {{span_id}}{{/span_id}}

      {{#tags}}🏷️ Tags: {{tags}}{{/tags}}
      {{#links}}🔗 Links:
      {{links}}{{/links}}
      {{#metadata}}📋 Metadata:
      {{metadata}}{{/metadata}}
      """,
      preview: """
      🚨 **[error] Payment Service Down**

      The payment service is experiencing high error rates and timeouts.

      ⚡ Priority: high
      🌍 Environment: production
      📦 Project: payment-api
      🔧 Module: StripePaymentProcessor
      📑 Type: error.payment
      📍 Source: api-server-01

      🔗 Correlation ID: order_67890

      🏷️ Tags: payment, critical, revenue
      🔗 Links:
      [View in Sentry](https://sentry.io/issue/123)
      [Runbook](https://wiki.company.com/payments)
      📋 Metadata:
      {
        "user_id": "usr_123",
        "amount": 99.99,
        "error_code": "TIMEOUT"
      }
      """
    }
  ]

  @templates %{
    slack: @messaging_templates,
    discord: @messaging_templates,
    feishu: @messaging_templates,
    teams: @messaging_templates,
    telegram: @messaging_templates,
    webhook: @messaging_templates,
    email: [
      %{
        id: "basic",
        name: "Basic Email",
        description: "Simple text email",
        subject: "{{title}}",
        body: """
        {{content}}

        ---
        📧 Sent by NotifyGate
        """,
        preview: """
        Subject: System Maintenance Notification

        The system will undergo maintenance tonight at 10 PM UTC.
        Expected downtime: 2 hours.

        ---
        📧 Sent by NotifyGate
        """
      },
      %{
        id: "detailed",
        name: "Detailed Alert Email",
        description: "Complete email with all event fields and conditional sections",
        subject: "[{{level}}] {{title}}",
        body: """
        Hello,

        ⚠️ An event has occurred that requires your attention:

        📋 Title: {{title}}
        🔥 Level: {{level}}
        {{#priority}}⚡ Priority: {{priority}}{{/priority}}

        Details:
        {{content}}

        {{#environment}}🌍 Environment: {{environment}}{{/environment}}
        {{#project}}📦 Project: {{project}}{{/project}}
        {{#module}}🔧 Module: {{module}}{{/module}}
        {{#type}}📑 Type: {{type}}{{/type}}
        {{#source}}📍 Source: {{source}}{{/source}}

        {{#dedup_key}}🔑 Dedup Key: {{dedup_key}}{{/dedup_key}}
        {{#correlation_id}}🔗 Correlation ID: {{correlation_id}}{{/correlation_id}}
        {{#trace_id}}🔍 Trace ID: {{trace_id}}{{/trace_id}}
        {{#span_id}}📊 Span ID: {{span_id}}{{/span_id}}

        {{#tags}}
        🏷️ Tags: {{tags}}
        {{/tags}}

        {{#links}}
        🔗 Related Links:
        {{links}}
        {{/links}}

        {{#metadata}}
        📋 Metadata:
        {{metadata}}
        {{/metadata}}

        ---
        📧 This is an automated message from NotifyGate
        """,
        preview: """
        Subject: [error] Payment Service Down

        Hello,

        ⚠️ An event has occurred that requires your attention:

        📋 Title: Payment Service Down
        🔥 Level: error
        ⚡ Priority: high

        Details:
        The payment service is experiencing high error rates and timeouts.

        🌍 Environment: production
        📦 Project: payment-api
        🔧 Module: StripePaymentProcessor
        📑 Type: error.payment
        📍 Source: api-server-01

        🔗 Correlation ID: order_67890

        🏷️ Tags: payment, critical, revenue

        🔗 Related Links:
        [View in Sentry](https://sentry.io/issue/123)
        [Runbook](https://wiki.company.com/payments)

        📋 Metadata:
        {
          "user_id": "usr_123",
          "amount": 99.99,
          "error_code": "TIMEOUT"
        }

        ---
        📧 This is an automated message from NotifyGate
        """
      }
    ],
    push: [
      %{
        id: "basic",
        name: "Basic Push",
        description: "Simple push notification",
        body: """
        📱 {{title}}: {{content}}
        """,
        preview: """
        📱 System Alert: Maintenance scheduled for tonight
        """
      },
      %{
        id: "detailed",
        name: "Rich Push",
        description: "Push notification with metadata",
        body: """
        🚨 [{{level}}] {{title}}

        {{content}}

        📦 {{project}} - 🔧 {{module}}
        """,
        preview: """
        🚨 [critical] Payment Service Down

        The payment service is experiencing high error rates.

        📦 payment-api - 🔧 checkout
        """
      }
    ],
    generic: [
      %{
        id: "basic",
        name: "Basic Template",
        description: "Generic template for any channel",
        body: """
        📢 {{title}}
        {{content}}
        """,
        preview: """
        📢 Alert: System Update
        The system will undergo maintenance tonight.
        """
      },
      %{
        id: "json",
        name: "JSON Template",
        description: "Structured JSON output",
        body: """
        {
          "title": "{{title}}",
          "content": "{{content}}",
          "level": "{{level}}",
          "project": "{{project}}",
          "module": "{{module}}",
          "tags": "{{tags}}",
          "links": [
            {{#links}}{{links}}{{/links}}
          ],
          "metadata": {
            {{#metadata}}{{metadata}}{{/metadata}}
          }
        }
        """,
        preview: """
        {
          "title": "System Alert",
          "content": "Maintenance scheduled",
          "level": "info",
          "project": "platform",
          "module": "core",
          "tags": "maintenance, scheduled",
          "links": [
            [Dashboard](https://example.com/dashboard)
          ],
          "metadata": {
            "sku": "SYS-001",
            "environment": "production"
          }
        }
        """
      }
    ]
  }

  @doc """
  Get all default templates for a specific channel kind.
  """
  def for_kind(kind) when is_atom(kind) do
    Map.get(@templates, kind, [])
  end

  @doc """
  Get a specific template by kind and template id.
  """
  def get(kind, template_id) when is_atom(kind) do
    @templates
    |> Map.get(kind, [])
    |> Enum.find(&(&1.id == template_id))
  end

  @doc """
  List all available channel kinds.
  """
  def kinds do
    Map.keys(@templates)
  end

  @doc """
  Get all templates grouped by kind.
  """
  def all do
    @templates
  end
end
