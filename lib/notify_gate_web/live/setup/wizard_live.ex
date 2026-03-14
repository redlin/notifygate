defmodule NotifyGateWeb.Setup.WizardLive do
  use NotifyGateWeb, :live_view

  alias NotifyGate.Events
  require Ash.Query

  @impl true
  def mount(params, _session, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    current_user = socket.assigns[:current_user]

    workspaces = list_user_workspaces(current_user)

    workspace_name =
      Enum.find(workspaces, fn w -> w.id == workspace_id end)
      |> case do
        nil -> "Unknown"
        ws -> ws.name
      end

    initials = get_user_initials(current_user.email)

    # Check if user has already completed basic setup
    connectors_count = count_connectors(workspace_id)
    rules_count = count_rules(workspace_id)

    # Allow force parameter to bypass auto-skip for testing/re-running wizard
    force_wizard = Map.get(params, "force") == "true"

    # Auto-skip if setup already complete (unless forced)
    if connectors_count > 0 && rules_count > 0 && !force_wizard do
      {:ok,
       socket
       |> put_flash(:info, "Setup already completed! Welcome back.")
       |> push_navigate(to: ~p"/dashboard")}
    else
      {:ok,
       socket
       |> assign(:page_title, "Quick Setup")
       |> assign(:active_path, "/dashboard/setup")
       |> assign(:workspace_name, workspace_name)
       |> assign(:workspaces, workspaces)
       |> assign(:current_workspace_id, workspace_id)
       |> assign(:current_user_email, to_string(current_user.email))
       |> assign(:current_user_initials, initials)
       |> assign(:current_step, 1)
       |> assign(:selected_connector_type, nil)
       |> assign(:connector_form, to_form(%{}))
       |> assign(:created_connector, nil)
       |> assign(:created_rule, nil)
       |> assign(:test_result, nil)}
    end
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("select_connector_type", %{"type" => type}, socket) do
    form_data = build_simple_connector_form(type)

    {:noreply,
     socket
     |> assign(:selected_connector_type, type)
     |> assign(:connector_form, to_form(form_data))
     |> assign(:current_step, 2)}
  end

  def handle_event("back_to_step_1", _params, socket) do
    {:noreply, assign(socket, :current_step, 1)}
  end

  def handle_event("create_connector", params, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    type = socket.assigns[:selected_connector_type]
    config = build_connector_config(type, params)

    attrs = %{
      workspace_id: workspace_id,
      name: params["name"],
      kind: String.to_existing_atom(type),
      is_enabled: true,
      config: config
    }

    case create_connector(attrs, workspace_id) do
      {:ok, connector} ->
        {:noreply,
         socket
         |> assign(:created_connector, connector)
         |> assign(:current_step, 3)
         |> put_flash(:info, "Connector created successfully!")}

      {:error, changeset} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to create connector. Please check your inputs.")
         |> assign(:connector_form, to_form(changeset))}
    end
  end

  def handle_event("create_default_rule", _params, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    connector = socket.assigns[:created_connector]

    # Auto-create a simple "catch-all" rule that routes all events to the connector
    attrs = %{
      workspace_id: workspace_id,
      name: "Route All Events",
      priority: 10,
      is_enabled: true,
      stop_on_match: false,
      scope: %{},
      match: %{},
      schedule: %{"active" => true, "timezone" => "UTC"},
      actions: [
        %{
          "type" => "route",
          "connectors" => [%{"connector_id" => connector.id, "template_id" => ""}]
        }
      ]
    }

    case create_rule(attrs, workspace_id) do
      {:ok, rule} ->
        {:noreply,
         socket
         |> assign(:created_rule, rule)
         |> assign(:current_step, 4)
         |> put_flash(:info, "Rule created successfully!")}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to create rule. Please try again.")}
    end
  end

  def handle_event("send_test_event", _params, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    test_event_attrs = %{
      workspace_id: workspace_id,
      type: "setup.test",
      level: :info,
      title: "✅ Setup Complete - Test Notification",
      content:
        "Congratulations🎉! Your NotifyGate setup is working correctly. You're now ready to receive real notifications through this connector.",
      project: "NotifyGate",
      environment: "setup",
      tags: ["setup", "test", "success"],
      metadata: %{"source" => "setup_wizard", "test" => true}
    }

    case create_test_event(test_event_attrs, workspace_id) do
      {:ok, _event} ->
        {:noreply,
         socket
         |> assign(:test_result, :success)
         |> put_flash(:info, "Test event sent! Check your notification channel.")}

      {:error, _} ->
        {:noreply,
         socket
         |> assign(:test_result, :error)
         |> put_flash(:error, "Failed to send test event. Please try again.")}
    end
  end

  def handle_event("skip_wizard", _params, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard")}
  end

  def handle_event("finish_wizard", _params, socket) do
    {:noreply,
     socket
     |> put_flash(:info, "Setup complete! Welcome to NotifyGate.")
     |> push_navigate(to: ~p"/dashboard")}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/setup?ws=#{workspace_id}")}
  end

  # Helper functions
  defp build_simple_connector_form("slack") do
    %{"name" => "Slack Notifications", "slack_webhook_url" => ""}
  end

  defp build_simple_connector_form("discord") do
    %{"name" => "Discord Notifications", "discord_webhook_url" => ""}
  end

  defp build_simple_connector_form("email") do
    %{"name" => "Email Notifications", "email_from" => "", "email_to" => ""}
  end

  defp build_simple_connector_form("feishu") do
    %{"name" => "Feishu Notifications", "feishu_webhook_url" => ""}
  end

  defp build_simple_connector_form("teams") do
    %{"name" => "Teams Notifications", "teams_webhook_url" => ""}
  end

  defp build_simple_connector_form("telegram") do
    %{"name" => "Telegram Notifications", "telegram_bot_token" => "", "telegram_chat_id" => ""}
  end

  defp build_simple_connector_form("webhook") do
    %{"name" => "Webhook Notifications", "webhook_webhook_url" => ""}
  end

  defp build_simple_connector_form(_), do: %{"name" => ""}

  defp build_connector_config("slack", params) do
    %{"webhook_url" => params["slack_webhook_url"] || ""}
    |> reject_empty_values()
  end

  defp build_connector_config("discord", params) do
    %{"webhook_url" => params["discord_webhook_url"] || ""}
    |> reject_empty_values()
  end

  defp build_connector_config("email", params) do
    %{
      "from" => params["email_from"] || "",
      "to" => params["email_to"] || ""
    }
    |> reject_empty_values()
  end

  defp build_connector_config("feishu", params) do
    %{"webhook_url" => params["feishu_webhook_url"] || ""}
    |> reject_empty_values()
  end

  defp build_connector_config("teams", params) do
    %{"webhook_url" => params["teams_webhook_url"] || ""}
    |> reject_empty_values()
  end

  defp build_connector_config("telegram", params) do
    %{
      "bot_token" => params["telegram_bot_token"] || "",
      "chat_id" => params["telegram_chat_id"] || ""
    }
    |> reject_empty_values()
  end

  defp build_connector_config("webhook", params) do
    %{
      "url" => params["webhook_webhook_url"] || "",
      "method" => "POST"
    }
    |> reject_empty_values()
  end

  defp build_connector_config(_, _params), do: %{}

  defp reject_empty_values(map) do
    map
    |> Enum.reject(fn {_k, v} -> v == "" || v == nil end)
    |> Enum.into(%{})
  end

  defp create_connector(attrs, workspace_id) do
    Events.Connector
    |> Ash.Changeset.for_create(:create, attrs)
    |> Ash.create(tenant: workspace_id, authorize?: false)
  end

  defp create_rule(attrs, workspace_id) do
    Events.Rule
    |> Ash.Changeset.for_create(:create, attrs)
    |> Ash.create(tenant: workspace_id, authorize?: false)
  end

  defp create_test_event(attrs, workspace_id) do
    Events.Event
    |> Ash.Changeset.for_create(:ingest, attrs)
    |> Ash.create(tenant: workspace_id, authorize?: false)
  end

  defp count_connectors(workspace_id) do
    Events.Connector
    |> Ash.read!(tenant: workspace_id, authorize?: false)
    |> length()
  end

  defp count_rules(workspace_id) do
    Events.Rule
    |> Ash.read!(tenant: workspace_id, authorize?: false)
    |> length()
  end

  defp list_user_workspaces(user) do
    NotifyGate.Workspaces.Workspace
    |> Ash.read!(actor: user, authorize?: true)
  end

  defp get_user_initials(email) do
    email
    |> to_string()
    |> String.split("@")
    |> List.first()
    |> String.slice(0, 2)
    |> String.upcase()
  end
end
