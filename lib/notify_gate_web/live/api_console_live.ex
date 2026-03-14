defmodule NotifyGateWeb.ApiConsoleLive do
  use NotifyGateWeb, :live_view

  require Logger

  @impl true
  def mount(params, _session, socket) do
    workspace_id = socket.assigns[:current_workspace_id]
    current_user = socket.assigns.current_user

    # Load user's workspaces
    workspaces = list_user_workspaces(current_user)

    # Get workspace name
    workspace_name =
      Enum.find(workspaces, fn w -> w.id == workspace_id end)
      |> case do
        nil -> "Unknown"
        ws -> ws.name
      end

    # Get user initials
    initials = get_user_initials(current_user.email)

    # Default endpoint URL
    base_url = NotifyGateWeb.Endpoint.url()
    default_event_api_url = "#{base_url}/api/v1/events"

    # Check if event_id was provided for pre-filling
    form_data =
      case Map.get(params, "event_id") do
        nil ->
          default_form_data()

        event_id ->
          load_event_for_prefill(event_id, workspace_id)
      end

    {:ok,
     socket
     |> assign(:page_title, "API Console")
     |> assign(:active_path, "/dashboard/api-console")
     |> assign(:workspace_name, workspace_name)
     |> assign(:workspaces, workspaces)
     |> assign(:current_workspace_id, workspace_id)
     |> assign(:current_user_email, to_string(current_user.email))
     |> assign(:current_user_initials, initials)
     |> assign(:endpoint_type, "event_api")
     |> assign(:endpoint_url, default_event_api_url)
     |> assign(:api_key, "")
     |> assign(:webhook_token, "")
     |> assign(:form_data, form_data)
     |> assign(:request_preview, nil)
     |> assign(:response_data, nil)
     |> assign(:loading, false)
     |> assign(:test_history, [])
     |> assign(:selected_code_language, "curl")
     |> assign(:show_routing_fields, false)
     |> assign(:show_organization_fields, false)
     |> assign(:show_correlation_fields, false)
     |> update_request_preview()}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    path = URI.parse(uri).path
    {:noreply, assign(socket, :active_path, path)}
  end

  @impl true
  def handle_event("update_endpoint_type", %{"type" => type}, socket) do
    base_url = NotifyGateWeb.Endpoint.url()

    endpoint_url =
      case type do
        "event_api" -> "#{base_url}/api/v1/events"
        "webhook" -> "#{base_url}/api/v1/webhooks/YOUR_WEBHOOK_TOKEN"
        _ -> socket.assigns.endpoint_url
      end

    socket =
      socket
      |> assign(:endpoint_type, type)
      |> assign(:endpoint_url, endpoint_url)
      |> update_request_preview()

    {:noreply, socket}
  end

  def handle_event("update_endpoint_url", params, socket) do
    # Handle both %{"url" => ...} and %{"value" => ...} formats
    url = params["url"] || params["value"] || ""

    socket =
      socket
      |> assign(:endpoint_url, url)
      |> update_request_preview()

    {:noreply, socket}
  end

  def handle_event("update_api_key", params, socket) do
    # Extract the key from params - phx-keyup sends it as "value" not "key"
    key = params["value"] || params["key"] || ""

    # Strip "Bearer " prefix if user accidentally included it
    cleaned_key =
      key
      |> String.trim()
      |> String.replace_prefix("Bearer ", "")
      |> String.replace_prefix("bearer ", "")

    socket =
      socket
      |> assign(:api_key, cleaned_key)
      |> update_request_preview()

    {:noreply, socket}
  end

  def handle_event("update_webhook_token", params, socket) do
    # Handle both %{"token" => ...} and %{"value" => ...} formats
    token = params["token"] || params["value"] || ""
    base_url = NotifyGateWeb.Endpoint.url()
    endpoint_url = "#{base_url}/api/v1/webhooks/#{token}"

    socket =
      socket
      |> assign(:webhook_token, token)
      |> assign(:endpoint_url, endpoint_url)
      |> update_request_preview()

    {:noreply, socket}
  end

  def handle_event("update_field", %{"field" => field, "value" => value}, socket) do
    form_data = Map.put(socket.assigns.form_data, String.to_atom(field), value)

    socket =
      socket
      |> assign(:form_data, form_data)
      |> update_request_preview()

    {:noreply, socket}
  end

  def handle_event("update_tags", params, socket) do
    # Handle both %{"tags" => ...} and %{"value" => ...} formats
    tags_string = params["tags"] || params["value"] || ""

    tags =
      tags_string
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    form_data = Map.put(socket.assigns.form_data, :tags, tags)

    socket =
      socket
      |> assign(:form_data, form_data)
      |> update_request_preview()

    {:noreply, socket}
  end

  def handle_event("update_metadata", params, socket) do
    # Handle both %{"metadata" => ...} and %{"value" => ...} formats
    metadata_json = params["metadata"] || params["value"] || "{}"

    metadata =
      case Jason.decode(metadata_json) do
        {:ok, map} when is_map(map) -> map
        _ -> %{}
      end

    form_data = Map.put(socket.assigns.form_data, :metadata, metadata)

    socket =
      socket
      |> assign(:form_data, form_data)
      |> update_request_preview()

    {:noreply, socket}
  end

  def handle_event("update_links", params, socket) do
    # Handle both %{"links" => ...} and %{"value" => ...} formats
    links_json = params["links"] || params["value"] || "[]"

    links =
      case Jason.decode(links_json) do
        {:ok, list} when is_list(list) -> list
        _ -> []
      end

    form_data = Map.put(socket.assigns.form_data, :links, links)

    socket =
      socket
      |> assign(:form_data, form_data)
      |> update_request_preview()

    {:noreply, socket}
  end

  def handle_event("send_test_request", _params, socket) do
    send(self(), :execute_test_request)
    {:noreply, assign(socket, :loading, true)}
  end

  def handle_event("fill_mock_data", %{"preset" => ""}, socket) do
    # Don't do anything if empty value is selected
    {:noreply, socket}
  end

  def handle_event("fill_mock_data", %{"preset" => preset}, socket) do
    require Logger
    Logger.info("Filling mock data with preset: #{preset}")

    mock_data = get_mock_data(preset)
    Logger.info("Mock data title: #{mock_data.title}")

    socket =
      socket
      |> assign(:form_data, mock_data)
      |> update_request_preview()

    {:noreply, socket}
  end

  def handle_event("switch_code_language", %{"language" => lang}, socket) do
    {:noreply, assign(socket, :selected_code_language, lang)}
  end

  def handle_event("toggle_routing_fields", _params, socket) do
    {:noreply, assign(socket, :show_routing_fields, !socket.assigns.show_routing_fields)}
  end

  def handle_event("toggle_organization_fields", _params, socket) do
    {:noreply,
     assign(socket, :show_organization_fields, !socket.assigns.show_organization_fields)}
  end

  def handle_event("toggle_correlation_fields", _params, socket) do
    {:noreply, assign(socket, :show_correlation_fields, !socket.assigns.show_correlation_fields)}
  end

  def handle_event("switch_workspace", %{"workspace-id" => workspace_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/dashboard/api-console?ws=#{workspace_id}")}
  end

  @impl true
  def handle_info(:execute_test_request, socket) do
    endpoint_url = socket.assigns.endpoint_url
    endpoint_type = socket.assigns.endpoint_type
    api_key = socket.assigns.api_key
    form_data = socket.assigns.form_data

    # Build request
    headers =
      if endpoint_type == "event_api" do
        [
          {"Authorization", "Bearer #{api_key}"},
          {"Content-Type", "application/json"}
        ]
      else
        [{"Content-Type", "application/json"}]
      end

    body = build_request_body(form_data)

    # Send request
    result =
      Req.post(endpoint_url,
        headers: headers,
        json: body,
        receive_timeout: 10_000
      )

    # Process response
    response_data =
      case result do
        {:ok, %{status: status, body: response_body}} ->
          %{
            status: status,
            success: status in 200..299,
            body: response_body,
            timestamp: DateTime.utc_now()
          }

        {:error, error} ->
          %{
            status: nil,
            success: false,
            body: %{error: inspect(error)},
            timestamp: DateTime.utc_now()
          }
      end

    # Add to history
    test_history = [response_data | Enum.take(socket.assigns.test_history, 4)]

    socket =
      socket
      |> assign(:response_data, response_data)
      |> assign(:test_history, test_history)
      |> assign(:loading, false)

    {:noreply, socket}
  end

  defp update_request_preview(socket) do
    request_preview = %{
      method: "POST",
      url: socket.assigns.endpoint_url,
      headers:
        if socket.assigns.endpoint_type == "event_api" do
          %{
            "Authorization" =>
              "Bearer #{if socket.assigns.api_key != "", do: socket.assigns.api_key, else: "YOUR_API_KEY"}",
            "Content-Type" => "application/json"
          }
        else
          %{"Content-Type" => "application/json"}
        end,
      body: build_request_body(socket.assigns.form_data)
    }

    assign(socket, :request_preview, request_preview)
  end

  defp build_request_body(form_data) do
    %{
      "title" => form_data.title,
      "content" => form_data.content,
      "level" => form_data.level,
      "priority" => form_data.priority,
      "environment" => form_data.environment,
      "project" => form_data.project,
      "module" => form_data.module,
      "type" => form_data.type,
      "source" => "api-console",
      "tags" => form_data.tags,
      "dedup_key" => form_data.dedup_key,
      "correlation_id" => form_data.correlation_id,
      "trace_id" => form_data.trace_id,
      "span_id" => form_data.span_id,
      "occurred_at" => form_data.occurred_at,
      "links" => form_data.links,
      "metadata" => form_data.metadata
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) || v == "" || v == [] || v == %{} end)
    |> Enum.into(%{})
  end

  defp default_form_data do
    %{
      title: "Test Event from API Console",
      content: "This is a test event sent from the NotifyGate API Console",
      level: "info",
      priority: "normal",
      environment: "development",
      project: "",
      module: "",
      type: "",
      source: "",
      tags: [],
      dedup_key: "",
      correlation_id: "",
      trace_id: "",
      span_id: "",
      occurred_at: nil,
      links: [],
      metadata: %{}
    }
  end

  defp load_event_for_prefill(event_id, workspace_id) do
    require Ash.Query
    alias NotifyGate.Events

    try do
      event =
        Events.Event
        |> Ash.Query.filter(id == ^event_id)
        |> Ash.read_one!(tenant: workspace_id, authorize?: false)

      if event do
        %{
          title: event.title || "",
          content: event.content || "",
          level: to_string(event.level || "info"),
          priority: to_string(event.priority || "normal"),
          environment: event.environment || "",
          project: event.project || "",
          module: event.module || "",
          type: event.type || "",
          source: event.source || "",
          tags: event.tags || [],
          dedup_key: "",
          correlation_id: event.correlation_id || "",
          trace_id: event.trace_id || "",
          span_id: event.span_id || "",
          occurred_at: nil,
          links: event.links || [],
          metadata: event.metadata || %{}
        }
      else
        default_form_data()
      end
    rescue
      _ ->
        Logger.warning("Failed to load event #{event_id} for pre-fill, using default data")
        default_form_data()
    end
  end

  defp list_user_workspaces(user) do
    NotifyGate.Workspaces.Workspace
    |> Ash.read!(actor: user, authorize?: true)
  end

  defp get_mock_data("payment_error") do
    %{
      title: "Payment Processing Failed",
      content:
        "Unable to process payment for order #ORD-12345. The payment gateway returned a timeout error after 30 seconds.",
      level: "error",
      priority: "high",
      environment: "production",
      project: "payment-api",
      module: "StripePaymentProcessor",
      type: "error.payment.timeout",
      source: "api-server-01",
      tags: ["payment", "stripe", "timeout", "revenue"],
      dedup_key: "",
      correlation_id: "order_67890",
      trace_id: "4bf92f3577b34da6a3ce929d0e0e4736",
      span_id: "00f067aa0ba902b7",
      occurred_at: nil,
      links: [
        %{"title" => "View in Sentry", "url" => "https://sentry.io/issue/12345"},
        %{"title" => "Payment Dashboard", "url" => "https://dashboard.stripe.com"}
      ],
      metadata: %{
        "user_id" => "usr_123456",
        "order_id" => "ORD-12345",
        "amount" => 99.99,
        "currency" => "USD",
        "error_code" => "GATEWAY_TIMEOUT",
        "retry_count" => 3
      }
    }
  end

  defp get_mock_data("database_error") do
    %{
      title: "Database Connection Pool Exhausted",
      content:
        "All database connections in the pool are in use. Current pool size: 20. Waiting connections: 45.",
      level: "critical",
      priority: "critical",
      environment: "production",
      project: "user-service",
      module: "DatabasePool",
      type: "error.database.connection",
      source: "db-server-02",
      tags: ["database", "postgresql", "connection-pool", "infrastructure"],
      dedup_key: "db_pool_exhausted",
      correlation_id: "",
      trace_id: "",
      span_id: "",
      occurred_at: nil,
      links: [
        %{"title" => "Database Metrics", "url" => "https://grafana.example.com/db/postgresql"},
        %{"title" => "Runbook", "url" => "https://wiki.example.com/runbooks/db-pool"}
      ],
      metadata: %{
        "pool_size" => 20,
        "active_connections" => 20,
        "waiting_connections" => 45,
        "max_wait_time_ms" => 5000,
        "database" => "users_production"
      }
    }
  end

  defp get_mock_data("api_slowdown") do
    %{
      title: "API Response Time Degradation",
      content:
        "Average API response time has increased to 2.5s (normal: 200ms). Affecting /api/v1/users endpoint.",
      level: "warning",
      priority: "high",
      environment: "production",
      project: "api-gateway",
      module: "UserController",
      type: "performance.latency",
      source: "api-gateway-03",
      tags: ["performance", "latency", "api", "users"],
      dedup_key: "",
      correlation_id: "",
      trace_id: "9bf92f3577b34da6a3ce929d0e0e4736",
      span_id: "",
      occurred_at: nil,
      links: [
        %{"title" => "Performance Dashboard", "url" => "https://datadog.com/apm/trace/123"},
        %{"title" => "Service Health", "url" => "https://status.example.com"}
      ],
      metadata: %{
        "endpoint" => "/api/v1/users",
        "avg_response_time_ms" => 2500,
        "p95_response_time_ms" => 4200,
        "p99_response_time_ms" => 6800,
        "request_count" => 1543,
        "affected_users" => 234
      }
    }
  end

  defp get_mock_data("deployment_success") do
    %{
      title: "Production Deployment Successful",
      content: "Successfully deployed version v2.4.5 to production. All health checks passed.",
      level: "info",
      priority: "normal",
      environment: "production",
      project: "web-app",
      module: "DeploymentPipeline",
      type: "deployment.success",
      source: "ci-cd-runner",
      tags: ["deployment", "production", "release"],
      dedup_key: "",
      correlation_id: "deploy_v2.4.5",
      trace_id: "",
      span_id: "",
      occurred_at: nil,
      links: [
        %{
          "title" => "Release Notes",
          "url" => "https://github.com/company/web-app/releases/v2.4.5"
        },
        %{"title" => "Deployment Log", "url" => "https://ci.example.com/builds/12345"}
      ],
      metadata: %{
        "version" => "v2.4.5",
        "commit_sha" => "abc123def456",
        "deployed_by" => "john.doe@example.com",
        "deployment_duration_seconds" => 245,
        "services_restarted" => 12
      }
    }
  end

  defp get_mock_data("security_alert") do
    %{
      title: "Suspicious Login Attempt Detected",
      content:
        "Multiple failed login attempts detected from IP 203.0.113.42. Account locked for security.",
      level: "warning",
      priority: "high",
      environment: "production",
      project: "auth-service",
      module: "LoginController",
      type: "security.authentication.failed",
      source: "auth-server-01",
      tags: ["security", "authentication", "brute-force", "suspicious"],
      dedup_key: "",
      correlation_id: "",
      trace_id: "",
      span_id: "",
      occurred_at: nil,
      links: [
        %{"title" => "Security Dashboard", "url" => "https://security.example.com/incidents"},
        %{"title" => "IP Analysis", "url" => "https://virustotal.com/gui/ip-address/203.0.113.42"}
      ],
      metadata: %{
        "user_id" => "usr_789012",
        "ip_address" => "203.0.113.42",
        "failed_attempts" => 15,
        "time_window_minutes" => 5,
        "account_locked" => true,
        "country" => "Unknown"
      }
    }
  end

  defp get_mock_data(_), do: default_form_data()

  defp get_user_initials(email) do
    email
    |> to_string()
    |> String.split("@")
    |> List.first()
    |> String.slice(0, 2)
    |> String.upcase()
  end

  # Code generation helpers
  def generate_curl_code(assigns) do
    endpoint_url = assigns.endpoint_url
    endpoint_type = assigns.endpoint_type
    api_key = assigns.api_key
    body = build_request_body(assigns.form_data)
    body_json = Jason.encode!(body, pretty: true)

    auth_header =
      if endpoint_type == "event_api" do
        ~s(  -H "Authorization: Bearer #{if api_key != "", do: api_key, else: "YOUR_API_KEY"}" \\\n)
      else
        ""
      end

    """
    curl -X POST #{endpoint_url} \\
    #{auth_header}  -H "Content-Type: application/json" \\
      -d '#{body_json}'
    """
  end

  def generate_javascript_code(assigns) do
    endpoint_url = assigns.endpoint_url
    endpoint_type = assigns.endpoint_type
    api_key = assigns.api_key
    body = build_request_body(assigns.form_data)
    body_json = Jason.encode!(body, pretty: true)

    auth_header =
      if endpoint_type == "event_api" do
        ~s('Authorization': 'Bearer #{if api_key != "", do: api_key, else: "YOUR_API_KEY"}',\n        )
      else
        ""
      end

    """
    const axios = require('axios');

    async function sendEvent() {
      try {
        const response = await axios.post(
          '#{endpoint_url}',
          #{body_json},
          {
            headers: {
              #{auth_header}'Content-Type': 'application/json'
            }
          }
        );
        console.log('Event sent:', response.data);
      } catch (error) {
        console.error('Failed:', error.response?.data || error.message);
      }
    }

    sendEvent();
    """
  end

  def generate_python_code(assigns) do
    endpoint_url = assigns.endpoint_url
    endpoint_type = assigns.endpoint_type
    api_key = assigns.api_key
    body = build_request_body(assigns.form_data)
    body_json = Jason.encode!(body, pretty: true)

    auth_header =
      if endpoint_type == "event_api" do
        ~s("Authorization": "Bearer #{if api_key != "", do: api_key, else: "YOUR_API_KEY"}",\n        )
      else
        ""
      end

    """
    import requests
    import json

    url = "#{endpoint_url}"
    headers = {
        #{auth_header}"Content-Type": "application/json"
    }
    payload = #{body_json}

    try:
        response = requests.post(url, headers=headers, json=payload)
        response.raise_for_status()
        print("Event sent:", response.json())
    except requests.exceptions.RequestException as e:
        print(f"Failed: {e}")
    """
  end
end
