defmodule NotifyGateWeb.WebhooksLive.Index do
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

    {:ok,
     socket
     |> assign(:page_title, "Webhooks")
     |> assign(:active_path, "/dashboard/webhooks")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:show_form, false)
     |> assign(:show_webhook_modal, false)
     |> assign(:new_webhook_token, nil)
     |> assign(:new_webhook_url, nil)
     |> assign(:form, to_form(%{}))
     |> load_webhooks()}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("new_webhook", _params, socket) do
    form_data = %{
      "name" => "",
      "description" => ""
    }

    {:noreply,
     socket
     |> assign(:show_form, true)
     |> assign(:form, to_form(form_data))}
  end

  def handle_event("close_form", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_form, false)
     |> assign(:form, to_form(%{}))}
  end

  def handle_event("close_webhook_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_webhook_modal, false)
     |> assign(:new_webhook_token, nil)
     |> assign(:new_webhook_url, nil)}
  end

  def handle_event("create_webhook", params, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    metadata =
      if description = params["description"], do: %{"description" => description}, else: %{}

    attrs = %{
      workspace_id: workspace_id,
      name: params["name"],
      metadata: metadata
    }

    case Events.InboundWebhook
         |> Ash.Changeset.for_create(:create, attrs)
         |> Ash.create(tenant: workspace_id, authorize?: false) do
      {:ok, webhook} ->
        # Get the plain webhook token from metadata
        plain_token = Ash.Resource.get_metadata(webhook, :webhook_token)
        webhook_url = build_webhook_url(plain_token)

        {:noreply,
         socket
         |> assign(:show_form, false)
         |> assign(:show_webhook_modal, true)
         |> assign(:new_webhook_token, plain_token)
         |> assign(:new_webhook_url, webhook_url)
         |> load_webhooks()
         |> put_flash(:info, "Webhook created successfully")}

      {:error, changeset} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to create webhook: #{inspect(changeset.errors)}")}
    end
  end

  def handle_event("disable_webhook", %{"id" => webhook_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    webhook =
      Events.InboundWebhook
      |> Ash.Query.filter(id == ^webhook_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    case webhook
         |> Ash.Changeset.for_update(:update, %{is_enabled: false})
         |> Ash.update(tenant: workspace_id, authorize?: false) do
      {:ok, _} ->
        {:noreply,
         socket
         |> load_webhooks()
         |> put_flash(:info, "Webhook disabled successfully")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to disable webhook")}
    end
  end

  def handle_event("enable_webhook", %{"id" => webhook_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    webhook =
      Events.InboundWebhook
      |> Ash.Query.filter(id == ^webhook_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    case webhook
         |> Ash.Changeset.for_update(:update, %{is_enabled: true})
         |> Ash.update(tenant: workspace_id, authorize?: false) do
      {:ok, _} ->
        {:noreply,
         socket
         |> load_webhooks()
         |> put_flash(:info, "Webhook enabled successfully")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to enable webhook")}
    end
  end

  def handle_event("delete_webhook", %{"id" => webhook_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    Events.InboundWebhook
    |> Ash.Query.filter(id == ^webhook_id)
    |> Ash.read_one!(tenant: workspace_id, authorize?: false)
    |> Ash.destroy!(tenant: workspace_id, authorize?: false)

    {:noreply,
     socket
     |> load_webhooks()
     |> put_flash(:info, "Webhook deleted successfully")}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/webhooks?ws=#{workspace_id}")}
  end

  defp load_webhooks(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    if workspace_id do
      webhooks =
        Events.InboundWebhook
        |> Ash.Query.sort(inserted_at: :desc)
        |> Ash.read!(tenant: workspace_id, authorize?: false)

      assign(socket, :webhooks, webhooks)
    else
      assign(socket, :webhooks, [])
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

  defp is_enabled?(webhook) do
    webhook.is_enabled
  end

  defp build_webhook_url(token) do
    # In production, this should use the actual domain
    base_url = System.get_env("PHX_HOST") || "localhost:4000"
    protocol = if System.get_env("PHX_HOST"), do: "https", else: "http"
    "#{protocol}://#{base_url}/api/v1/webhooks/#{token}"
  end
end
