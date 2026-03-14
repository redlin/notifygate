# Script for populating the database with test data
#
# Run with: mix run priv/repo/seeds.exs

alias NotifyGate.Accounts
alias NotifyGate.Workspaces
alias NotifyGate.Events

# Create or get a test user
IO.puts("Creating test user...")

require Ash.Query

# Try to find existing user first
user =
  case Accounts.User
       |> Ash.Query.filter(email == "test@notifygate.io")
       |> Ash.read_one(authorize?: false) do
    {:ok, existing_user} when not is_nil(existing_user) ->
      IO.puts("✓ User already exists: #{existing_user.email}")
      existing_user

    _ ->
      # Bypass authorization for seeds by using authorize?: false
      {:ok, new_user} =
        Accounts.User
        |> Ash.Changeset.for_create(:register_with_password, %{
          email: "test@notifygate.io",
          password: "password123",
          password_confirmation: "password123"
        })
        |> Ash.create(authorize?: false)

      IO.puts("✓ User created: #{new_user.email}")
      new_user
  end

# Create or get workspace
IO.puts("Creating workspace...")

workspace =
  case Workspaces.Workspace
       |> Ash.Query.filter(slug == "test-workspace")
       |> Ash.read_one(authorize?: false) do
    {:ok, existing_workspace} when not is_nil(existing_workspace) ->
      IO.puts("✓ Workspace already exists: #{existing_workspace.slug}")
      existing_workspace

    _ ->
      {:ok, new_workspace} =
        Workspaces.Workspace
        |> Ash.Changeset.for_create(:create, %{
          name: "Test Workspace",
          slug: "test-workspace",
          type: :personal
        })
        |> Ash.create(authorize?: false)

      IO.puts("✓ Workspace created: #{new_workspace.slug}")
      new_workspace
  end

# Create membership
IO.puts("Creating membership...")

_membership =
  case Workspaces.Membership
       |> Ash.Query.filter(workspace_id == ^workspace.id and user_id == ^user.id)
       |> Ash.read_one(tenant: workspace.id, authorize?: false) do
    {:ok, existing_membership} when not is_nil(existing_membership) ->
      IO.puts("✓ Membership already exists (#{existing_membership.role})")
      existing_membership

    _ ->
      {:ok, new_membership} =
        Workspaces.Membership
        |> Ash.Changeset.for_create(:create, %{
          workspace_id: workspace.id,
          user_id: user.id,
          role: :owner
        })
        |> Ash.create(tenant: workspace.id, authorize?: false)

      IO.puts("✓ Membership created (owner)")
      new_membership
  end

# Create connectors
IO.puts("Creating connectors...")

# Slack connector (if SLACK_WEBHOOK_URL env var is set)
slack_webhook = System.get_env("SLACK_WEBHOOK_URL")

slack_connector =
  if slack_webhook do
    IO.puts("  → Creating Slack connector...")

    {:ok, connector} =
      Events.Connector
      |> Ash.Changeset.for_create(
        :create,
        %{
          workspace_id: workspace.id,
          name: "Slack Notifications",
          kind: :slack,
          config: %{"webhook_url" => slack_webhook},
          is_enabled: true,
          scope: %{}
        }
      )
      |> Ash.create(tenant: workspace.id, authorize?: false)

    IO.puts("  ✓ Slack connector created")
    connector
  else
    IO.puts("  ⚠ Skipping Slack connector (SLACK_WEBHOOK_URL not set)")
    nil
  end

# Webhook connector
IO.puts("  → Creating webhook connector...")

{:ok, webhook_connector} =
  Events.Connector
  |> Ash.Changeset.for_create(
    :create,
    %{
      workspace_id: workspace.id,
      name: "Generic Webhook",
      kind: :webhook,
      config: %{
        "url" => "https://webhook.site/your-unique-url",
        "method" => "POST",
        "headers" => []
      },
      is_enabled: false,
      scope: %{}
    }
  )
  |> Ash.create(tenant: workspace.id, authorize?: false)

IO.puts("  ✓ Webhook connector created (disabled)")

# Email connector
IO.puts("  → Creating email connector...")

{:ok, email_connector} =
  Events.Connector
  |> Ash.Changeset.for_create(
    :create,
    %{
      workspace_id: workspace.id,
      name: "Email Alerts",
      kind: :email,
      config: %{
        "from" => "alerts@notifygate.io",
        "to" => "admin@example.com",
        "subject" => "NotifyGate Alert"
      },
      is_enabled: false,
      scope: %{}
    }
  )
  |> Ash.create(tenant: workspace.id, authorize?: false)

IO.puts("  ✓ Email connector created (disabled)")

# Create templates
IO.puts("Creating templates...")

# Slack template
IO.puts("  → Creating Slack template...")

{:ok, slack_template} =
  Events.Template
  |> Ash.Changeset.for_create(
    :create,
    %{
      workspace_id: workspace.id,
      template_id: "slack-error",
      kind: :slack,
      body: """
      :rotating_light: *{{level}}* - {{title}}

      {{content}}

      *Project:* {{project}} | *Module:* {{module}}
      *Environment:* {{environment}}
      *Tags:* {{tags}}
      *Count:* {{count}}
      """,
      subject: nil
    }
  )
  |> Ash.create(tenant: workspace.id, authorize?: false)

IO.puts("  ✓ Slack template created")

# Email template
IO.puts("  → Creating email template...")

{:ok, email_template} =
  Events.Template
  |> Ash.Changeset.for_create(
    :create,
    %{
      workspace_id: workspace.id,
      template_id: "email-critical",
      kind: :email,
      subject: "[{{level}}] {{title}}",
      body: """
      Event Details:

      Title: {{title}}
      Level: {{level}}
      Project: {{project}}
      Module: {{module}}
      Environment: {{environment}}

      Description:
      {{content}}

      Metadata:
      {{metadata}}
      """
    }
  )
  |> Ash.create(tenant: workspace.id, authorize?: false)

IO.puts("  ✓ Email template created")

# Create event API key
IO.puts("Creating event API key...")

{:ok, api_key_record} =
  Events.ApiKey
  |> Ash.Changeset.for_create(
    :create,
    %{
      workspace_id: workspace.id,
      name: "Test API Key",
      scopes: ["events:write"]
    }
  )
  |> Ash.create(tenant: workspace.id, authorize?: false)

# Get the plain text API key from metadata (only available during creation)
plain_api_key = Ash.Resource.get_metadata(api_key_record, :api_key)

IO.puts("  ✓ Event API key created")

# Create rules with new format
IO.puts("Creating rules...")

# Rule 1: Route all errors to Slack (if connector exists)
if slack_connector do
  IO.puts("  → Creating error routing rule...")

  {:ok, _rule} =
    Events.Rule
    |> Ash.Changeset.for_create(
      :create,
      %{
        workspace_id: workspace.id,
        name: "Route Errors to Slack",
        is_enabled: true,
        priority: 10,
        scope: %{},
        match: %{
          "level" => ["error", "critical", "alert", "emergency"]
        },
        schedule: %{
          "active" => true,
          "timezone" => "UTC"
        },
        actions: [
          %{
            "type" => "route",
            "channels" => [
              %{
                "connector_id" => slack_connector.id,
                "template_id" => "slack-error"
              }
            ]
          }
        ],
        stop_on_match: false
      }
    )
    |> Ash.create(tenant: workspace.id, authorize?: false)

  IO.puts("  ✓ Error routing rule created")
end

# Rule 2: Throttle payment events
IO.puts("  → Creating payment throttle rule...")

{:ok, _rule} =
  Events.Rule
  |> Ash.Changeset.for_create(
    :create,
    %{
      workspace_id: workspace.id,
      name: "Throttle Payment Errors",
      is_enabled: true,
      priority: 5,
      scope: %{
        "project" => "handmall",
        "module" => "payments"
      },
      match: %{
        "level" => ["error", "warn"],
        "tags_any" => ["checkout", "plutu"]
      },
      schedule: %{
        "active" => true,
        "timezone" => "UTC"
      },
      actions: [
        %{
          "type" => "throttle",
          "key" => "event_key",
          "window_seconds" => 300,
          "burst" => 3
        }
      ],
      stop_on_match: false
    }
  )
  |> Ash.create(tenant: workspace.id, authorize?: false)

IO.puts("  ✓ Payment throttle rule created")

# Rule 3: Mute during maintenance window
IO.puts("  → Creating maintenance silence rule...")

{:ok, _rule} =
  Events.Rule
  |> Ash.Changeset.for_create(
    :create,
    %{
      workspace_id: workspace.id,
      name: "Silence During Maintenance",
      is_enabled: false,
      priority: 1,
      scope: %{},
      match: %{},
      schedule: %{
        "active" => true,
        "timezone" => "UTC",
        "silence_windows" => [
          %{
            "start" => "2025-11-10T00:00:00Z",
            "end" => "2025-11-10T04:00:00Z"
          }
        ]
      },
      actions: [
        %{
          "type" => "mute",
          "reason" => "Scheduled maintenance window"
        }
      ],
      stop_on_match: true
    }
  )
  |> Ash.create(tenant: workspace.id, authorize?: false)

IO.puts("  ✓ Maintenance silence rule created (disabled)")

# Rule 4: Transform and escalate critical events
if email_connector do
  IO.puts("  → Creating critical escalation rule...")

  {:ok, _rule} =
    Events.Rule
    |> Ash.Changeset.for_create(
      :create,
      %{
        workspace_id: workspace.id,
        name: "Escalate Critical Events",
        is_enabled: false,
        priority: 2,
        scope: %{
          "project" => "handmall"
        },
        match: %{
          "level" => ["critical", "emergency"]
        },
        schedule: %{
          "active" => true,
          "timezone" => "UTC"
        },
        actions: [
          %{
            "type" => "transform",
            "set_priority" => "high",
            "add_tags" => ["needs-attention"]
          },
          %{
            "type" => "escalate",
            "after_seconds" => 900,
            "to" => [
              %{
                "connector_id" => email_connector.id,
                "template_id" => "email-critical"
              }
            ]
          }
        ],
        stop_on_match: false
      }
    )
    |> Ash.create(tenant: workspace.id, authorize?: false)

  IO.puts("  ✓ Critical escalation rule created (disabled)")
end

IO.puts("")
IO.puts("=" |> String.duplicate(70))
IO.puts("🎉 Seeds completed successfully!")
IO.puts("=" |> String.duplicate(70))
IO.puts("")
IO.puts("Test Credentials:")
IO.puts("  Email: test@notifygate.io")
IO.puts("  Password: password123")
IO.puts("")
IO.puts("Workspace:")
IO.puts("  Name: Test Workspace")
IO.puts("  Slug: test-workspace")
IO.puts("")
IO.puts("Dashboard:")
IO.puts("  URL: http://localhost:4000/dashboard")
IO.puts("")
IO.puts("Event API Key:")
IO.puts("  #{plain_api_key}")
IO.puts("")
IO.puts("Test Event Ingestion:")

IO.puts(~s"""
  # Using API key to post events
  curl -X POST http://localhost:4000/api/v1/events \\
    -H 'Content-Type: application/json' \\
    -H 'Authorization: Bearer #{plain_api_key}' \\
    -d '{
      "title": "Payment failed: Order #A1023",
      "content": "调用 Plutu /charge 返回 402。用户ID=9237。重试3次仍失败。",
      "level": "error",
      "project": "handmall",
      "module": "payments",
      "tags": ["checkout", "plutu", "retry"],
      "environment": "prod",
      "metadata": {
        "user_id": "9237",
        "amount": 129.9,
        "currency": "LYD",
        "gateway": "plutu"
      }
    }'

  # Or use the test script:
  ./scripts/test_feishu_webhook.exs test-workspace #{plain_api_key}
""")

IO.puts("")
IO.puts("Resources Created:")
IO.puts("  • 1 User (test@notifygate.io)")
IO.puts("  • 1 Workspace (test-workspace)")

IO.puts(
  "  • #{if slack_connector, do: "3", else: "2"} Connectors (#{if slack_connector, do: "Slack, ", else: ""}Webhook, Email)"
)

IO.puts("  • 2 Templates (Slack, Email)")

IO.puts(
  "  • #{if slack_connector && email_connector, do: "4", else: if(slack_connector || email_connector, do: "3", else: "2")} Rules (Error routing, Throttle, Maintenance, #{if email_connector, do: "Escalation", else: ""})"
)

IO.puts("")
IO.puts("=" |> String.duplicate(70))
