defmodule NotifyGateWeb.TemplatesLive.Index do
  use NotifyGateWeb, :live_view

  alias NotifyGate.Events
  alias NotifyGate.Events.DefaultTemplates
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
     |> assign(:page_title, "Templates")
     |> assign(:active_path, "/dashboard/templates")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:show_form, false)
     |> assign(:selected_template, nil)
     |> assign(:selected_preset, nil)
     |> assign(:form, to_form(%{}))
     |> assign(:templates, [])
     |> assign(:default_templates, [])
     |> assign(:delete_modal_open, false)
     |> assign(:template_to_delete, nil)
     |> assign(:delete_referencing_rules, [])
     |> assign(:rules_modal_open, false)
     |> assign(:template_for_rules, nil)
     |> assign(:referencing_rules, [])
     |> load_templates()}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("new_template", _params, socket) do
    form_data = %{
      "template_id" => "",
      "kind" => "slack",
      "body" => "",
      "subject" => ""
    }

    default_templates = DefaultTemplates.for_kind(:slack)

    {:noreply,
     socket
     |> assign(:show_form, true)
     |> assign(:selected_template, nil)
     |> assign(:selected_preset, nil)
     |> assign(:default_templates, default_templates)
     |> assign(:form, to_form(form_data))}
  end

  def handle_event("edit_template", %{"id" => template_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    template =
      Events.Template
      |> Ash.Query.filter(id == ^template_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    form_data = %{
      "template_id" => template.template_id,
      "kind" => to_string(template.kind),
      "body" => template.body,
      "subject" => template.subject || ""
    }

    default_templates = DefaultTemplates.for_kind(template.kind)

    {:noreply,
     socket
     |> assign(:show_form, true)
     |> assign(:selected_template, template)
     |> assign(:selected_preset, nil)
     |> assign(:default_templates, default_templates)
     |> assign(:form, to_form(form_data))}
  end

  def handle_event("update_template_type", %{"kind" => kind}, socket) do
    kind_atom = String.to_existing_atom(kind)
    default_templates = DefaultTemplates.for_kind(kind_atom)

    form_data =
      socket.assigns.form.params
      |> Map.put("kind", kind)

    {:noreply,
     socket
     |> assign(:form, to_form(form_data))
     |> assign(:default_templates, default_templates)
     |> assign(:selected_preset, nil)}
  end

  def handle_event("update_form", params, socket) do
    # Merge with existing form params to preserve all fields
    merged_params = Map.merge(socket.assigns.form.params, params)

    socket =
      if params["kind"] && params["kind"] != socket.assigns.form.params["kind"] do
        kind = String.to_existing_atom(params["kind"])
        default_templates = DefaultTemplates.for_kind(kind)
        assign(socket, :default_templates, default_templates)
      else
        socket
      end

    {:noreply, assign(socket, :form, to_form(merged_params))}
  end

  def handle_event("select_preset", %{"preset_id" => preset_id}, socket) do
    kind = String.to_existing_atom(socket.assigns.form.params["kind"])
    preset = DefaultTemplates.get(kind, preset_id)

    socket =
      if preset do
        form_data =
          socket.assigns.form.params
          |> Map.put("body", preset.body)
          |> Map.put("subject", preset[:subject] || "")

        socket
        |> assign(:selected_preset, preset_id)
        |> assign(:form, to_form(form_data))
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_event("save_template", params, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    selected_template = socket.assigns[:selected_template]

    # Ensure we have all required fields
    kind = params["kind"] || socket.assigns.form.params["kind"]
    template_id = params["template_id"] || socket.assigns.form.params["template_id"]

    attrs = %{
      workspace_id: workspace_id,
      template_id: template_id,
      kind: String.to_existing_atom(kind),
      body: params["body"],
      subject: if(params["subject"] && params["subject"] != "", do: params["subject"], else: nil)
    }

    result =
      if selected_template do
        selected_template
        |> Ash.Changeset.for_update(:update, Map.take(attrs, [:body, :subject]))
        |> Ash.update(tenant: workspace_id, authorize?: false)
      else
        Events.Template
        |> Ash.Changeset.for_create(:create, attrs)
        |> Ash.create(tenant: workspace_id, authorize?: false)
      end

    case result do
      {:ok, _template} ->
        {:noreply,
         socket
         |> assign(:show_form, false)
         |> assign(:selected_template, nil)
         |> assign(:selected_preset, nil)
         |> assign(:form, to_form(%{}))
         |> load_templates()
         |> put_flash(:info, "Template saved successfully")}

      {:error, changeset} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to save template: #{inspect(changeset.errors)}")}
    end
  end

  def handle_event("show_delete_confirmation", %{"id" => template_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    # Get template details
    template =
      Events.Template
      |> Ash.Query.filter(id == ^template_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    # Check if template is referenced by any rules (using template_id string, not UUID)
    referencing_rules = list_referencing_rules(template.template_id, workspace_id)

    {:noreply,
     assign(socket,
       delete_modal_open: true,
       template_to_delete: template,
       delete_referencing_rules: referencing_rules
     )}
  end

  def handle_event("confirm_delete_template", %{"id" => template_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    # Delete the template
    Events.Template
    |> Ash.Query.filter(id == ^template_id)
    |> Ash.read_one!(tenant: workspace_id, authorize?: false)
    |> Ash.destroy!(tenant: workspace_id, authorize?: false)

    {:noreply,
     socket
     |> assign(delete_modal_open: false, template_to_delete: nil, delete_referencing_rules: [])
     |> put_flash(:info, "Template deleted successfully")
     |> load_templates()}
  end

  def handle_event("cancel_delete", _params, socket) do
    {:noreply,
     assign(socket,
       delete_modal_open: false,
       template_to_delete: nil,
       delete_referencing_rules: []
     )}
  end

  def handle_event("show_referencing_rules", %{"id" => template_id}, socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    template =
      Events.Template
      |> Ash.Query.filter(id == ^template_id)
      |> Ash.read_one!(tenant: workspace_id, authorize?: false)

    referencing_rules = list_referencing_rules(template.template_id, workspace_id)

    {:noreply,
     assign(socket,
       rules_modal_open: true,
       template_for_rules: template,
       referencing_rules: referencing_rules
     )}
  end

  def handle_event("close_rules_modal", _params, socket) do
    {:noreply,
     assign(socket,
       rules_modal_open: false,
       template_for_rules: nil,
       referencing_rules: []
     )}
  end

  def handle_event("close_form", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_form, false)
     |> assign(:selected_template, nil)}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/templates?ws=#{workspace_id}")}
  end

  defp load_templates(socket) do
    workspace_id = socket.assigns[:current_workspace_id]

    if workspace_id do
      templates =
        Events.Template
        |> Ash.Query.sort(inserted_at: :desc)
        |> Ash.read!(tenant: workspace_id, authorize?: false)
        |> Enum.map(fn template ->
          rule_count = count_referencing_rules(template.template_id, workspace_id)
          Map.put(template, :rule_count, rule_count)
        end)

      assign(socket, :templates, templates)
    else
      assign(socket, :templates, [])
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

  defp connector_icon_path(:slack), do: "/images/slack.svg"
  defp connector_icon_path(:feishu), do: "/images/feishu.svg"
  defp connector_icon_path(:discord), do: "/images/discord.svg"
  defp connector_icon_path(:email), do: "/images/email.svg"
  defp connector_icon_path(:push), do: "/images/push.svg"
  defp connector_icon_path(:webhook), do: "/images/webhook.svg"
  defp connector_icon_path(:teams), do: "/images/teams.svg"
  defp connector_icon_path(:telegram), do: "/images/telegram.svg"
  defp connector_icon_path(:generic), do: "/images/webhook.svg"
  defp connector_icon_path(_), do: "/images/webhook.svg"

  defp list_referencing_rules(template_id, workspace_id) do
    Events.Rule
    |> Ash.read!(tenant: workspace_id, authorize?: false)
    |> Enum.filter(fn rule ->
      rule_references_template?(rule, template_id)
    end)
  end

  defp count_referencing_rules(template_id, workspace_id) do
    list_referencing_rules(template_id, workspace_id)
    |> length()
  end

  defp rule_references_template?(rule, template_id) do
    actions = rule.actions || []

    Enum.any?(actions, fn action ->
      case action["type"] do
        "route" ->
          # Check route actions (uses "connectors" or "channels" field)
          connectors = action["connectors"] || action["channels"] || []

          Enum.any?(connectors, fn connector_ref ->
            connector_ref["template_id"] == template_id
          end)

        "escalate" ->
          # Check escalate actions (uses "to" field)
          to = action["to"] || []

          Enum.any?(to, fn connector_ref ->
            connector_ref["template_id"] == template_id
          end)

        _ ->
          false
      end
    end)
  end
end
