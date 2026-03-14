defmodule NotifyGateWeb.ConnectorsLive.Index do
  use NotifyGateWeb, :live_view

  alias NotifyGate.Events
  require Ash.Query

  @impl true
  def mount(_params, _session, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    current_user = socket.assigns.current_user

    workspaces = list_user_workspaces(current_user)

    workspace_name =
      Enum.find(workspaces, fn w -> w.id == workspace_id end)
      |> case do
        nil -> "Unknown"
        ws -> ws.name
      end

    initials = get_user_initials(current_user.email)

    all_channels = [:slack, :discord, :webhook, :feishu, :teams, :telegram, :email, :push]

    {:ok,
     socket
     |> assign(:page_title, "Connectors")
     |> assign(:active_path, "/dashboard/connectors")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:show_form, false)
     |> assign(:selected_connector, nil)
     |> assign(:form, to_form(%{}))
     |> assign(:connectors, [])
     |> assign(:show_rules_modal, false)
     |> assign(:referencing_rules, [])
     |> assign(:delete_modal_open, false)
     |> assign(:connector_to_delete, nil)
     |> assign(:delete_referencing_rules, [])
     |> assign(:disable_modal_open, false)
     |> assign(:connector_to_disable, nil)
     |> assign(:disable_referencing_rules, [])
     |> assign(:allowed_channels, all_channels)
     |> load_connectors()}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("new_connector", _params, socket) do
    # Default to first allowed channel type
    allowed = socket.assigns[:allowed_channels]
    default_kind = List.first(allowed) |> to_string()

    form_data = %{
      "name" => "",
      "kind" => default_kind,
      "is_enabled" => true,
      # Slack fields
      "slack_webhook_url" => "",
      # Discord fields
      "discord_webhook_url" => "",
      # Email fields
      "email_from" => "",
      "email_to" => "",
      # Webhook fields
      "webhook_url" => "",
      "webhook_method" => "POST",
      "webhook_headers" => "",
      # Feishu fields
      "feishu_webhook_url" => "",
      "feishu_app_id" => "",
      "feishu_app_secret" => "",
      # Push fields
      "push_provider" => "",
      "push_api_key" => "",
      "push_api_secret" => "",
      # Teams fields
      "teams_webhook_url" => "",
      # Telegram fields
      "telegram_bot_token" => "",
      "telegram_chat_id" => ""
    }

    {:noreply,
     socket
     |> assign(:show_form, true)
     |> assign(:selected_connector, nil)
     |> assign(:form, to_form(form_data))}
  end

  def handle_event("edit_connector", %{"id" => connector_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    connector =
      Events.Connector
      |> Ash.Query.filter(id == ^connector_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    config = connector.config || %{}

    form_data = %{
      "name" => connector.name,
      "kind" => to_string(connector.kind),
      "is_enabled" => connector.is_enabled,
      # Slack fields
      "slack_webhook_url" => config["webhook_url"] || "",
      # Discord fields
      "discord_webhook_url" => config["webhook_url"] || "",
      # Email fields
      "email_from" => config["from"] || "",
      "email_to" => config["to"] || "",
      # Webhook fields
      "webhook_url" => config["url"] || "",
      "webhook_method" => config["method"] || "POST",
      "webhook_headers" => config["headers"] || "",
      # Feishu fields
      "feishu_webhook_url" => config["webhook_url"] || "",
      "feishu_app_id" => config["app_id"] || "",
      "feishu_app_secret" => config["app_secret"] || "",
      # Push fields
      "push_provider" => config["provider"] || "",
      "push_api_key" => config["api_key"] || "",
      "push_api_secret" => config["api_secret"] || "",
      # Teams fields
      "teams_webhook_url" => config["webhook_url"] || "",
      # Telegram fields
      "telegram_bot_token" => config["bot_token"] || "",
      "telegram_chat_id" => config["chat_id"] || ""
    }

    {:noreply,
     socket
     |> assign(:show_form, true)
     |> assign(:selected_connector, connector)
     |> assign(:form, to_form(form_data))}
  end

  def handle_event("update_form", params, socket) do
    # Update form with current params to trigger re-render with correct fields shown
    {:noreply, assign(socket, :form, to_form(params))}
  end

  def handle_event("update_connector_type", %{"kind" => kind}, socket) do
    current_form_data = Map.new(socket.assigns.form.params)
    updated_form_data = Map.put(current_form_data, "kind", kind)
    {:noreply, assign(socket, :form, to_form(updated_form_data))}
  end

  def handle_event("save_connector", params, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    selected_connector = socket.assigns[:selected_connector]
    do_save_connector(params, workspace_id, selected_connector, socket)
  end

  def handle_event("toggle_connector", %{"id" => connector_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    connector =
      Events.Connector
      |> Ash.Query.filter(id == ^connector_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    # If trying to disable (is_enabled is currently true), check for dependent rules
    if connector.is_enabled do
      # Disabling - check for referencing rules
      referencing_rules = list_referencing_rules(connector_id, workspace_id)

      if referencing_rules != [] do
        # Show warning modal
        {:noreply,
         assign(socket,
           disable_modal_open: true,
           connector_to_disable: connector,
           disable_referencing_rules: referencing_rules
         )}
      else
        # No dependent rules, proceed with disable
        connector
        |> Ash.Changeset.for_update(:update, %{is_enabled: false})
        |> Ash.update!(tenant: workspace_id, authorize?: false)

        {:noreply,
         socket
         |> load_connectors()
         |> put_flash(:info, "Connector disabled successfully")}
      end
    else
      # Enabling - proceed without warning
      connector
      |> Ash.Changeset.for_update(:update, %{is_enabled: true})
      |> Ash.update!(tenant: workspace_id, authorize?: false)

      {:noreply,
       socket
       |> load_connectors()
       |> put_flash(:info, "Connector enabled successfully")}
    end
  end

  def handle_event("show_delete_confirmation", %{"id" => connector_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    # Get connector details
    connector =
      Events.Connector
      |> Ash.Query.filter(id == ^connector_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    # Check if connector is referenced by any rules
    referencing_rules = list_referencing_rules(connector_id, workspace_id)

    {:noreply,
     assign(socket,
       delete_modal_open: true,
       connector_to_delete: connector,
       delete_referencing_rules: referencing_rules
     )}
  end

  def handle_event("confirm_delete_connector", %{"id" => connector_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    # Delete the connector
    Events.Connector
    |> Ash.Query.filter(id == ^connector_id)
    |> Ash.read_one!(tenant: workspace_id, authorize?: false)
    |> Ash.destroy!(tenant: workspace_id, authorize?: false)

    {:noreply,
     socket
     |> assign(delete_modal_open: false, connector_to_delete: nil, delete_referencing_rules: [])
     |> put_flash(:info, "Connector deleted successfully")
     |> load_connectors()}
  end

  def handle_event("close_delete_modal", _params, socket) do
    {:noreply,
     assign(socket,
       delete_modal_open: false,
       connector_to_delete: nil,
       delete_referencing_rules: []
     )}
  end

  def handle_event("confirm_disable_connector", %{"id" => connector_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    # Disable the connector even though it has dependent rules
    Events.Connector
    |> Ash.Query.filter(id == ^connector_id)
    |> Ash.read_one!(tenant: workspace_id, authorize?: false)
    |> Ash.Changeset.for_update(:update, %{is_enabled: false})
    |> Ash.update!(tenant: workspace_id, authorize?: false)

    {:noreply,
     socket
     |> assign(
       disable_modal_open: false,
       connector_to_disable: nil,
       disable_referencing_rules: []
     )
     |> put_flash(
       :warning,
       "Connector disabled. Rules using this connector may fail to send notifications."
     )
     |> load_connectors()}
  end

  def handle_event("close_disable_modal", _params, socket) do
    {:noreply,
     assign(socket,
       disable_modal_open: false,
       connector_to_disable: nil,
       disable_referencing_rules: []
     )}
  end

  def handle_event("close_form", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_form, false)
     |> assign(:selected_connector, nil)}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/connectors?ws=#{workspace_id}")}
  end

  def handle_event("show_referencing_rules", %{"id" => connector_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    referencing_rules = list_referencing_rules(connector_id, workspace_id)

    {:noreply,
     socket
     |> assign(:show_rules_modal, true)
     |> assign(:referencing_rules, referencing_rules)}
  end

  def handle_event("close_rules_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_rules_modal, false)
     |> assign(:referencing_rules, [])}
  end

  # Private helper for save_connector - extracted to avoid warning about grouping handle_event clauses
  defp do_save_connector(params, workspace_id, selected_connector, socket) do
    # Build config based on connector kind
    config = build_connector_config(params["kind"], params)

    result =
      if selected_connector do
        # For updates, only include accepted attributes
        update_attrs = %{
          name: params["name"],
          is_enabled: params["is_enabled"] == "true",
          config: config
        }

        selected_connector
        |> Ash.Changeset.for_update(:update, update_attrs)
        |> Ash.update(tenant: workspace_id, authorize?: false)
      else
        # For creates, include all attributes
        create_attrs = %{
          workspace_id: workspace_id,
          name: params["name"],
          kind: String.to_existing_atom(params["kind"]),
          is_enabled: params["is_enabled"] == "true",
          config: config
        }

        Events.Connector
        |> Ash.Changeset.for_create(:create, create_attrs)
        |> Ash.create(tenant: workspace_id, authorize?: false)
      end

    case result do
      {:ok, _connector} ->
        {:noreply,
         socket
         |> assign(:show_form, false)
         |> assign(:selected_connector, nil)
         |> assign(:form, to_form(%{}))
         |> load_connectors()
         |> put_flash(:info, "Connector saved successfully")}

      {:error, message} when is_binary(message) ->
        {:noreply,
         socket
         |> put_flash(:warning, message)}

      {:error, changeset} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to save connector: #{inspect(changeset.errors)}")}
    end
  end

  defp load_connectors(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    if workspace_id do
      connectors =
        Events.Connector
        |> Ash.Query.sort(inserted_at: :desc)
        |> Ash.read!(tenant: workspace_id, authorize?: false)

      # Add reference counts to each connector
      connectors_with_counts =
        Enum.map(connectors, fn connector ->
          count = count_referencing_rules(connector.id, workspace_id)
          Map.put(connector, :rule_count, count)
        end)

      assign(socket, :connectors, connectors_with_counts)
    else
      assign(socket, :connectors, [])
    end
  end

  defp list_user_workspaces(user) do
    # Ash policies will automatically filter to only workspaces the user is a member of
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

  defp build_connector_config("slack", params) do
    %{
      "webhook_url" => params["slack_webhook_url"] || ""
    }
    |> reject_empty_values()
  end

  defp build_connector_config("discord", params) do
    %{
      "webhook_url" => params["discord_webhook_url"] || ""
    }
    |> reject_empty_values()
  end

  defp build_connector_config("email", params) do
    %{
      "from" => params["email_from"] || "",
      "to" => params["email_to"] || ""
    }
    |> reject_empty_values()
  end

  defp build_connector_config("webhook", params) do
    %{
      "url" => params["webhook_url"] || "",
      "method" => params["webhook_method"] || "POST",
      "headers" => params["webhook_headers"] || ""
    }
    |> reject_empty_values()
  end

  defp build_connector_config("feishu", params) do
    %{
      "webhook_url" => params["feishu_webhook_url"] || "",
      "app_id" => params["feishu_app_id"] || "",
      "app_secret" => params["feishu_app_secret"] || ""
    }
    |> reject_empty_values()
  end

  defp build_connector_config("push", params) do
    %{
      "provider" => params["push_provider"] || "",
      "api_key" => params["push_api_key"] || "",
      "api_secret" => params["push_api_secret"] || ""
    }
    |> reject_empty_values()
  end

  defp build_connector_config("teams", params) do
    %{
      "webhook_url" => params["teams_webhook_url"] || ""
    }
    |> reject_empty_values()
  end

  defp build_connector_config("telegram", params) do
    %{
      "bot_token" => params["telegram_bot_token"] || "",
      "chat_id" => params["telegram_chat_id"] || ""
    }
    |> reject_empty_values()
  end

  defp build_connector_config(_, _params), do: %{}

  defp reject_empty_values(map) do
    map
    |> Enum.reject(fn {_k, v} -> v == "" || v == nil end)
    |> Enum.into(%{})
  end

  defp connector_icon_path(:slack), do: "/images/slack.svg"
  defp connector_icon_path(:feishu), do: "/images/feishu.svg"
  defp connector_icon_path(:discord), do: "/images/discord.svg"
  defp connector_icon_path(:email), do: "/images/email.svg"
  defp connector_icon_path(:push), do: "/images/push.svg"
  defp connector_icon_path(:webhook), do: "/images/webhook.svg"
  defp connector_icon_path(:teams), do: "/images/teams.svg"
  defp connector_icon_path(:telegram), do: "/images/telegram.svg"
  defp connector_icon_path(_), do: "/images/webhook.svg"

  # Helper functions to find rules that reference a connector
  defp list_referencing_rules(connector_id, workspace_id) do
    Events.Rule
    |> Ash.read!(tenant: workspace_id, authorize?: false)
    |> Enum.filter(fn rule ->
      rule_references_connector?(rule, connector_id)
    end)
  end

  defp count_referencing_rules(connector_id, workspace_id) do
    list_referencing_rules(connector_id, workspace_id)
    |> length()
  end

  defp rule_references_connector?(rule, connector_id) do
    actions = rule.actions || []

    Enum.any?(actions, fn action ->
      case action["type"] do
        "route" ->
          # Check route actions (uses "connectors" field)
          connectors = action["connectors"] || action["channels"] || []

          Enum.any?(connectors, fn connector_ref ->
            connector_ref["connector_id"] == connector_id ||
              connector_ref["channel_id"] == connector_id
          end)

        "escalate" ->
          # Check escalate actions (uses "to" field)
          to = action["to"] || []

          Enum.any?(to, fn connector_ref ->
            connector_ref["connector_id"] == connector_id ||
              connector_ref["channel_id"] == connector_id
          end)

        _ ->
          false
      end
    end)
  end
end
