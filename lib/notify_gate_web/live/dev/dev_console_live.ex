defmodule NotifyGateWeb.Dev.DevConsoleLive do
  @moduledoc """
  Development console for testing auth emails and workers.
  Only available when dev_routes is enabled.
  """
  use NotifyGateWeb, :live_view

  require Logger

  alias NotifyGate.Workers.EventRetentionWorker

  alias NotifyGate.Accounts.User.Senders.{
    SendNewUserConfirmationEmail,
    SendPasswordResetEmail,
    SendMagicLinkEmail
  }

  @tabs [
    %{id: "auth_emails", label: "Auth Emails", icon: "hero-user-circle"},
    %{id: "workers", label: "Workers", icon: "hero-cog-6-tooth"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:active_tab, "auth_emails")
     |> assign(:tabs, @tabs)
     |> assign(:result, nil)
     |> assign(:running_worker, nil)
     |> assign(:auth_test_email, "")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900 text-gray-100 p-8">
      <div class="max-w-4xl mx-auto">
        <%!-- Header --%>
        <div class="flex items-center justify-between mb-6">
          <h1 class="text-2xl font-bold">Dev Console</h1>
          <div class="flex gap-4">
            <a
              href="/dev/mailbox"
              target="_blank"
              class="text-blue-400 hover:text-blue-300 flex items-center gap-2 text-sm"
            >
              <.icon name="hero-envelope" class="w-4 h-4" />
              <span>Mailbox</span>
            </a>
            <a
              href="/oban"
              target="_blank"
              class="text-blue-400 hover:text-blue-300 flex items-center gap-2 text-sm"
            >
              <.icon name="hero-queue-list" class="w-4 h-4" />
              <span>Oban</span>
            </a>
          </div>
        </div>

        <%!-- Tabs --%>
        <div class="border-b border-gray-700 mb-6">
          <nav class="flex gap-4" aria-label="Tabs">
            <%= for tab <- @tabs do %>
              <button
                phx-click="switch_tab"
                phx-value-tab={tab.id}
                class={[
                  "py-3 px-4 font-medium text-sm border-b-2 transition-colors flex items-center gap-2",
                  if(@active_tab == tab.id,
                    do: "border-blue-500 text-blue-400",
                    else: "border-transparent text-gray-400 hover:text-gray-300 hover:border-gray-600"
                  )
                ]}
              >
                <.icon name={tab.icon} class="w-4 h-4" />
                {tab.label}
              </button>
            <% end %>
          </nav>
        </div>

        <%!-- Result Banner --%>
        <%= if @result do %>
          <div class={[
            "mb-6 p-4 rounded-lg border flex items-start gap-3",
            if(@result.success,
              do: "bg-green-900/30 border-green-700",
              else: "bg-red-900/30 border-red-700"
            )
          ]}>
            <.icon
              name={if @result.success, do: "hero-check-circle", else: "hero-x-circle"}
              class={"w-5 h-5 shrink-0 mt-0.5 " <> if(@result.success, do: "text-green-400", else: "text-red-400")}
            />
            <div class="flex-1 min-w-0">
              <p class={[
                "font-medium",
                if(@result.success, do: "text-green-300", else: "text-red-300")
              ]}>
                {@result.message}
              </p>
              <%= if @result[:details] do %>
                <pre class="text-xs text-gray-400 mt-1 whitespace-pre-wrap">{@result.details}</pre>
              <% end %>
            </div>
            <button phx-click="clear_result" class="text-gray-500 hover:text-gray-300">
              <.icon name="hero-x-mark" class="w-4 h-4" />
            </button>
          </div>
        <% end %>

        <%!-- Tab Content --%>
        {render_tab_content(assigns)}
      </div>
    </div>
    """
  end

  defp render_tab_content(%{active_tab: "auth_emails"} = assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-gray-800 rounded-lg p-6">
        <h2 class="text-lg font-semibold mb-4">Send Test Auth Email</h2>
        <p class="text-gray-400 text-sm mb-4">
          Test authentication emails (confirmation, password reset, magic link).
          Emails are sent to the in-memory mailbox. View them at
          <a href="/dev/mailbox" target="_blank" class="text-blue-400 hover:underline">
            /dev/mailbox
          </a>
        </p>

        <form phx-change="update_auth_email" phx-submit="noop" class="mb-6">
          <label for="auth_test_email" class="block text-sm font-medium text-gray-300 mb-2">
            Test Email Address
          </label>
          <input
            type="email"
            id="auth_test_email"
            name="auth_test_email"
            value={@auth_test_email}
            phx-debounce="100"
            placeholder="test@example.com"
            class="w-full px-4 py-2 bg-gray-700 border border-gray-600 rounded-lg text-gray-100 placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-transparent"
          />
          <p class="text-xs text-gray-500 mt-1">
            Enter the email address to send test emails to (doesn't need to be a real user)
          </p>
        </form>

        <div class="grid grid-cols-3 gap-4">
          <button
            phx-click="send_auth_email"
            phx-value-type="confirmation"
            disabled={@auth_test_email == ""}
            class={[
              "p-4 rounded-lg border transition-colors text-left",
              if(@auth_test_email == "",
                do: "bg-gray-700/50 border-gray-600 opacity-50 cursor-not-allowed",
                else: "bg-green-600/20 border-green-600 hover:bg-green-600/30"
              )
            ]}
          >
            <div class="flex items-center gap-2 mb-2">
              <.icon name="hero-check-badge" class="w-5 h-5 text-green-400" />
              <div class="font-medium text-green-400">Email Confirmation</div>
            </div>
            <div class="text-sm text-gray-400">
              New user signup confirmation email
            </div>
          </button>

          <button
            phx-click="send_auth_email"
            phx-value-type="password_reset"
            disabled={@auth_test_email == ""}
            class={[
              "p-4 rounded-lg border transition-colors text-left",
              if(@auth_test_email == "",
                do: "bg-gray-700/50 border-gray-600 opacity-50 cursor-not-allowed",
                else: "bg-amber-600/20 border-amber-600 hover:bg-amber-600/30"
              )
            ]}
          >
            <div class="flex items-center gap-2 mb-2">
              <.icon name="hero-key" class="w-5 h-5 text-amber-400" />
              <div class="font-medium text-amber-400">Password Reset</div>
            </div>
            <div class="text-sm text-gray-400">
              Password recovery request email
            </div>
          </button>

          <button
            phx-click="send_auth_email"
            phx-value-type="magic_link"
            disabled={@auth_test_email == ""}
            class={[
              "p-4 rounded-lg border transition-colors text-left",
              if(@auth_test_email == "",
                do: "bg-gray-700/50 border-gray-600 opacity-50 cursor-not-allowed",
                else: "bg-purple-600/20 border-purple-600 hover:bg-purple-600/30"
              )
            ]}
          >
            <div class="flex items-center gap-2 mb-2">
              <.icon name="hero-sparkles" class="w-5 h-5 text-purple-400" />
              <div class="font-medium text-purple-400">Magic Link</div>
            </div>
            <div class="text-sm text-gray-400">
              Passwordless sign-in magic link
            </div>
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp render_tab_content(%{active_tab: "workers"} = assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-gray-800 rounded-lg p-6">
        <h2 class="text-lg font-semibold mb-2">Run Workers</h2>
        <p class="text-gray-400 text-sm mb-4">
          Manually trigger background workers, just like the scheduled cron.
        </p>

        <div class="grid grid-cols-2 gap-4">
          <button
            phx-click="run_global_worker"
            phx-value-worker="event_retention"
            disabled={@running_worker != nil}
            class={[
              "p-4 rounded-lg border transition-colors text-left",
              if(@running_worker == "event_retention",
                do: "bg-blue-600/30 border-blue-500 animate-pulse",
                else: "bg-red-600/20 border-red-600 hover:bg-red-600/30"
              ),
              @running_worker != nil && @running_worker != "event_retention" &&
                "opacity-50 cursor-not-allowed"
            ]}
          >
            <div class="font-medium text-red-400">Event Retention Worker</div>
            <div class="text-sm text-gray-400 mt-1">
              Deletes expired events based on TTL
            </div>
            <div class="text-xs text-gray-500 mt-2">Scheduled: Daily at 02:00 UTC</div>
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp render_tab_content(assigns) do
    ~H"""
    <div class="bg-gray-800 rounded-lg p-12 text-center">
      <p class="text-gray-400">Select a tab above</p>
    </div>
    """
  end

  # ============================================================================
  # Event Handlers
  # ============================================================================

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  def handle_event("clear_result", _params, socket) do
    {:noreply, assign(socket, :result, nil)}
  end

  def handle_event("update_auth_email", %{"auth_test_email" => email}, socket) do
    {:noreply, assign(socket, :auth_test_email, email)}
  end

  def handle_event("noop", _params, socket) do
    {:noreply, socket}
  end

  def handle_event("send_auth_email", %{"type" => type}, socket) do
    email = socket.assigns.auth_test_email
    result = send_auth_test_email(email, type)
    {:noreply, assign(socket, :result, result)}
  end

  def handle_event("run_global_worker", %{"worker" => worker}, socket) do
    socket = assign(socket, :running_worker, worker)
    pid = self()

    Task.start(fn ->
      result = run_worker(worker)
      send(pid, {:worker_complete, result})
    end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:worker_complete, result}, socket) do
    {:noreply,
     socket
     |> assign(:running_worker, nil)
     |> assign(:result, result)}
  end

  # ============================================================================
  # Auth Email Helpers
  # ============================================================================

  defp send_auth_test_email(email, "confirmation") do
    mock_user = %{email: email}
    mock_token = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)

    try do
      SendNewUserConfirmationEmail.send(mock_user, mock_token, %{})

      %{
        success: true,
        message: "Confirmation email sent!",
        details: "Sent to: #{email}\nCheck /dev/mailbox to view the email."
      }
    rescue
      e ->
        %{
          success: false,
          message: "Failed to send confirmation email",
          details: Exception.message(e)
        }
    end
  end

  defp send_auth_test_email(email, "password_reset") do
    mock_user = %{email: email}
    mock_token = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)

    try do
      SendPasswordResetEmail.send(mock_user, mock_token, %{})

      %{
        success: true,
        message: "Password reset email sent!",
        details: "Sent to: #{email}\nCheck /dev/mailbox to view the email."
      }
    rescue
      e ->
        %{
          success: false,
          message: "Failed to send password reset email",
          details: Exception.message(e)
        }
    end
  end

  defp send_auth_test_email(email, "magic_link") do
    mock_token = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)

    try do
      SendMagicLinkEmail.send(email, mock_token, %{})

      %{
        success: true,
        message: "Magic link email sent!",
        details: "Sent to: #{email}\nCheck /dev/mailbox to view the email."
      }
    rescue
      e ->
        %{
          success: false,
          message: "Failed to send magic link email",
          details: Exception.message(e)
        }
    end
  end

  # ============================================================================
  # Worker Helpers
  # ============================================================================

  defp run_worker("event_retention") do
    start_time = System.monotonic_time(:millisecond)

    try do
      :ok = EventRetentionWorker.perform(%Oban.Job{})
      duration = System.monotonic_time(:millisecond) - start_time

      %{
        success: true,
        message: "Event Retention Worker completed successfully",
        details: "Duration: #{duration}ms\nCheck logs for deleted event counts."
      }
    rescue
      e ->
        %{success: false, message: "Event Retention Worker failed", details: Exception.message(e)}
    end
  end
end
