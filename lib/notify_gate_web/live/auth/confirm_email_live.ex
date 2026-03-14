defmodule NotifyGateWeb.Auth.ConfirmEmailLive do
  @moduledoc """
  Custom LiveView for email confirmation page.
  Matches the app's design language instead of using AshAuthentication's default.
  """
  use NotifyGateWeb, :live_view

  require Logger
  require Ash.Query

  on_mount {NotifyGateWeb.LiveUserAuth, :live_no_user}

  def mount(%{"token" => token}, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Confirm Email")
     |> assign(:token, token)
     |> assign(:confirming, false)
     |> assign(:confirmed, false)
     |> assign(:error, nil)}
  end

  def handle_event("confirm", _params, socket) do
    socket = assign(socket, :confirming, true)

    # Get the confirmation strategy
    case AshAuthentication.Info.strategy(NotifyGate.Accounts.User, :confirm_new_user) do
      {:ok, strategy} ->
        # Execute the confirmation action
        case AshAuthentication.Strategy.action(strategy, :confirm, %{
               "confirm" => socket.assigns.token
             }) do
          {:ok, user} ->
            Logger.info("Email confirmed successfully for user: #{user.email}")

            {:noreply,
             socket
             |> assign(:confirming, false)
             |> assign(:confirmed, true)
             |> put_flash(:info, "Email confirmed successfully! You can now sign in.")
             |> redirect(to: ~p"/login")}

          {:error, error} ->
            Logger.warning("Email confirmation failed: #{inspect(error)}")
            error_message = extract_error_message(error)

            {:noreply,
             socket
             |> assign(:confirming, false)
             |> assign(:error, error_message)}
        end

      {:error, _} ->
        {:noreply,
         socket
         |> assign(:confirming, false)
         |> assign(:error, "Confirmation is not configured properly.")}
    end
  end

  defp extract_error_message(%Ash.Error.Invalid{errors: errors}) do
    errors
    |> Enum.map(&extract_single_error/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.join(", ")
    |> case do
      "" -> "Invalid or expired confirmation token"
      msg -> msg
    end
  end

  defp extract_error_message(%{message: message}) when is_binary(message), do: message
  defp extract_error_message(error) when is_binary(error), do: error
  defp extract_error_message(_), do: "Invalid or expired confirmation token"

  defp extract_single_error(%{message: msg}) when is_binary(msg), do: msg
  defp extract_single_error(%Ash.Error.Query.InvalidQuery{message: msg}), do: msg
  defp extract_single_error(_), do: nil

  def render(assigns) do
    ~H"""
    <div class="min-h-screen flex items-center justify-center px-4 py-12 bg-[var(--primary)] relative overflow-hidden">
      <%!-- Background gradients matching home page --%>
      <div
        class="absolute inset-0 pointer-events-none"
        style="background: radial-gradient(800px 400px at 70% -10%, rgba(98,114,255,.35) 0%, transparent 60%), radial-gradient(700px 380px at 20% 10%, rgba(0,196,154,.25) 0%, transparent 60%);"
      >
      </div>

      <div class="w-full max-w-md relative z-10">
        <%!-- Logo matching home page --%>
        <.link navigate={~p"/"} class="flex items-center justify-center mb-8 group">
          <div class="bg-[var(--secondary)] p-4 rounded-xl ring-1 ring-base-content/10 glow mr-3">
            <div class="relative w-8 h-8">
              <svg viewBox="0 0 24 24" fill="none" class="w-8 h-8 text-[var(--accent)]">
                <path
                  d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9"
                  stroke="currentColor"
                  stroke-width="2"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                />
              </svg>
              <div class="absolute -top-1 -right-1 w-3 h-3 bg-[var(--accent)] rounded-full animate-pulse">
              </div>
            </div>
          </div>
          <h1 class="text-3xl font-bold text-[var(--text-primary)] transition-opacity group-hover:opacity-80">
            NotifyGate
          </h1>
        </.link>

        <%!-- Confirm Email Card --%>
        <div class="bg-[var(--secondary)] backdrop-blur-xl rounded-2xl p-8 shadow-2xl ring-1 ring-base-content/10">
          <%= if @error do %>
            <%!-- Error State --%>
            <div class="text-center">
              <div class="w-16 h-16 mx-auto mb-4 rounded-full bg-red-500/20 flex items-center justify-center">
                <.icon name="hero-x-circle" class="w-8 h-8 text-red-400" />
              </div>
              <h2 class="text-2xl font-bold mb-2 text-[var(--text-primary)]">
                Confirmation Failed
              </h2>
              <p class="text-[var(--text-secondary)] mb-6">
                {@error}
              </p>
              <.link
                navigate={~p"/login"}
                class="inline-block w-full py-3 px-5 rounded-xl font-semibold btn-gradient text-[#0d1220] glow hover:opacity-90 transition-all text-center"
              >
                Back to Sign In
              </.link>
            </div>
          <% else %>
            <%!-- Confirmation State --%>
            <div class="text-center">
              <div class="w-16 h-16 mx-auto mb-4 rounded-full bg-[var(--accent)]/20 flex items-center justify-center">
                <.icon name="hero-envelope" class="w-8 h-8 text-[var(--accent)]" />
              </div>
              <h2 class="text-2xl font-bold mb-2 text-[var(--text-primary)]">
                Confirm Your Email
              </h2>
              <p class="text-[var(--text-secondary)] mb-6">
                Click the button below to verify your email address and activate your account.
              </p>

              <button
                phx-click="confirm"
                disabled={@confirming}
                class={[
                  "w-full py-3 px-5 rounded-xl font-semibold btn-gradient text-[#0d1220] glow transition-all",
                  if(@confirming, do: "opacity-70 cursor-not-allowed", else: "hover:opacity-90")
                ]}
              >
                <%= if @confirming do %>
                  <span class="flex items-center justify-center gap-2">
                    <svg
                      class="animate-spin h-5 w-5"
                      xmlns="http://www.w3.org/2000/svg"
                      fill="none"
                      viewBox="0 0 24 24"
                    >
                      <circle
                        class="opacity-25"
                        cx="12"
                        cy="12"
                        r="10"
                        stroke="currentColor"
                        stroke-width="4"
                      >
                      </circle>
                      <path
                        class="opacity-75"
                        fill="currentColor"
                        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                      >
                      </path>
                    </svg>
                    Confirming...
                  </span>
                <% else %>
                  Confirm Email Address
                <% end %>
              </button>
            </div>
          <% end %>

          <%!-- Help Text --%>
          <p class="text-center mt-6 text-sm text-[var(--text-secondary)]">
            Already confirmed?
            <.link
              navigate={~p"/login"}
              class="text-[var(--accent)] hover:text-[var(--text-primary)] font-semibold ml-1 transition-colors"
            >
              Sign in
            </.link>
          </p>
        </div>
      </div>
    </div>
    """
  end
end
