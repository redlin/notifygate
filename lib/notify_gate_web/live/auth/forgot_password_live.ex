defmodule NotifyGateWeb.Auth.ForgotPasswordLive do
  use NotifyGateWeb, :live_view

  on_mount {NotifyGateWeb.LiveUserAuth, :live_no_user}

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Forgot Password")
     |> assign(:form, to_form(%{"email" => ""}))
     |> assign(:email_sent, false)
     |> assign(:errors, %{})}
  end

  def handle_event("submit", %{"email" => email}, socket) do
    errors = validate_email(email)

    if errors == %{} do
      # Request password reset - always shows success to prevent email enumeration
      NotifyGate.Accounts.User
      |> Ash.ActionInput.for_action(:request_password_reset_token, %{email: email})
      |> Ash.ActionInput.set_context(%{private: %{ash_authentication?: true}})
      |> Ash.run_action()

      {:noreply,
       socket
       |> assign(:email_sent, true)
       |> assign(:form, to_form(%{"email" => email}))
       |> assign(:errors, %{})}
    else
      {:noreply, assign(socket, :errors, errors)}
    end
  end

  defp validate_email(email) do
    cond do
      email == "" or is_nil(email) ->
        %{email: "Email is required"}

      not String.match?(email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/) ->
        %{email: "Please enter a valid email address"}

      true ->
        %{}
    end
  end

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

        <%!-- Forgot Password Card --%>
        <div class="bg-[var(--secondary)] backdrop-blur-xl rounded-2xl p-8 shadow-2xl ring-1 ring-base-content/10">
          <h2 class="text-2xl font-bold text-center mb-2 text-[var(--text-primary)]">
            Reset your password
          </h2>
          <p class="text-center text-[var(--text-secondary)] mb-8">
            Enter your email and we'll send you a reset link
          </p>

          <%= if @email_sent do %>
            <%!-- Success Message --%>
            <div class="bg-accent/10 border border-accent/30 rounded-xl p-4 mb-6">
              <div class="flex items-start gap-3">
                <svg
                  class="w-6 h-6 text-accent flex-shrink-0 mt-0.5"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
                <div>
                  <h3 class="font-semibold text-accent mb-1">Check your email</h3>
                  <p class="text-sm text-[var(--text-primary)]">
                    If an account exists with <span class="font-semibold"><%= @form[:email].value %></span>, you'll receive a password reset link shortly.
                  </p>
                </div>
              </div>
            </div>

            <.link
              navigate={~p"/login"}
              class="w-full block text-center py-3 px-5 rounded-xl font-semibold btn-gradient text-[#0d1220] glow hover:opacity-90 transition-all"
            >
              Back to Sign In
            </.link>
          <% else %>
            <%!-- Forgot Password Form --%>
            <.form for={@form} phx-submit="submit" class="space-y-4">
              <div>
                <label for="email" class="block text-sm font-semibold mb-2 text-[var(--text-primary)]">
                  Email
                </label>
                <input
                  type="text"
                  name="email"
                  id="email"
                  value={@form[:email].value}
                  autocomplete="email"
                  class={[
                    "w-full px-4 py-3 rounded-xl bg-base-100/50 border transition-all text-[var(--text-primary)]",
                    if(@errors[:email],
                      do: "border-error focus:border-error focus:ring-2 focus:ring-error/20",
                      else:
                        "border-base-content/10 focus:border-[var(--accent)] focus:ring-2 focus:ring-[var(--accent)]/20"
                    ),
                    "focus:outline-none"
                  ]}
                  placeholder="you@example.com"
                  autofocus
                />
                <%= if @errors[:email] do %>
                  <p class="mt-2 text-sm text-error">{@errors[:email]}</p>
                <% end %>
              </div>

              <button
                type="submit"
                class="w-full py-3 px-5 rounded-xl font-semibold btn-gradient text-[#0d1220] glow hover:opacity-90 transition-all"
              >
                Send Reset Link
              </button>
            </.form>
          <% end %>

          <%!-- Back to Login Link --%>
          <p class="text-center mt-6 text-sm text-[var(--text-secondary)]">
            Remember your password?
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
