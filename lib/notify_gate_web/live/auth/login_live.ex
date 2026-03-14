defmodule NotifyGateWeb.Auth.LoginLive do
  use NotifyGateWeb, :live_view

  on_mount {NotifyGateWeb.LiveUserAuth, :live_no_user}

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Sign In")
     |> assign(:form, to_form(%{"email" => "", "password" => ""}))
     |> assign(:loading, false)
     |> assign(:errors, %{})}
  end

  def handle_event("submit", %{"email" => email, "password" => password}, socket) do
    errors = validate_form(email, password)

    if errors == %{} do
      # Set loading state and send message to self to perform login
      # This allows LiveView to render the loading state before authentication
      send(self(), {:perform_login, email, password})

      {:noreply, socket |> assign(:loading, true) |> assign(:errors, %{})}
    else
      {:noreply, assign(socket, :errors, errors)}
    end
  end

  defp validate_form(email, password) do
    errors = %{}

    errors =
      if email == "" or is_nil(email) do
        Map.put(errors, :email, "Email is required")
      else
        if String.match?(email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/) do
          errors
        else
          Map.put(errors, :email, "Please enter a valid email address")
        end
      end

    errors =
      if password == "" or is_nil(password) do
        Map.put(errors, :password, "Password is required")
      else
        errors
      end

    errors
  end

  def handle_info({:perform_login, email, password}, socket) do
    case NotifyGate.Accounts.User
         |> Ash.Query.for_read(:sign_in_with_password, %{email: email, password: password})
         |> Ash.Query.set_context(%{private: %{ash_authentication?: true}})
         |> Ash.read_one() do
      {:ok, user} ->
        # Check if email is confirmed before allowing login
        if user.confirmed_at do
          token = user.__metadata__[:token]

          {:noreply,
           socket
           |> put_flash(:info, "Welcome back!")
           |> redirect(to: ~p"/auth/user/password/success?user_id=#{user.id}&token=#{token}")}
        else
          {:noreply,
           socket
           |> assign(:loading, false)
           |> put_flash(
             :error,
             "Please confirm your email address before signing in. Check your inbox for the confirmation link."
           )
           |> assign(:form, to_form(%{"email" => email, "password" => ""}))}
        end

      {:error, _} ->
        {:noreply,
         socket
         |> assign(:loading, false)
         |> put_flash(:error, "Invalid email or password")
         |> assign(:form, to_form(%{"email" => email, "password" => ""}))}

      nil ->
        {:noreply,
         socket
         |> assign(:loading, false)
         |> put_flash(:error, "Invalid email or password")
         |> assign(:form, to_form(%{"email" => email, "password" => ""}))}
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
          <Layouts.logo_icon size="md" class="mr-3" />
          <h1 class="text-3xl font-bold text-[var(--text-primary)] transition-opacity group-hover:opacity-80">
            NotifyGate
          </h1>
        </.link>

        <%!-- Login Card --%>
        <div class="bg-[var(--secondary)] backdrop-blur-xl rounded-2xl p-8 shadow-2xl ring-1 ring-base-content/10">
          <%!-- Flash Messages --%>
          <%= if @flash["error"] do %>
            <div class="mb-6 p-4 rounded-xl bg-error/10 border border-error/20 text-error">
              <div class="flex items-start gap-3">
                <svg
                  class="w-5 h-5 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
                <p class="flex-1">{@flash["error"]}</p>
              </div>
            </div>
          <% end %>
          <%= if @flash["info"] do %>
            <div class="mb-6 p-4 rounded-xl bg-success/10 border border-success/20 text-success">
              <div class="flex items-start gap-3">
                <svg
                  class="w-5 h-5 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
                <p class="flex-1">{@flash["info"]}</p>
              </div>
            </div>
          <% end %>

          <h2 class="text-2xl font-bold text-center mb-2 text-[var(--text-primary)]">Welcome back</h2>
          <p class="text-center text-[var(--text-secondary)] mb-8">Sign in to your account</p>

          <%!-- Login Form --%>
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
              />
              <%= if @errors[:email] do %>
                <p class="mt-2 text-sm text-error">{@errors[:email]}</p>
              <% end %>
            </div>

            <div>
              <label
                for="password"
                class="block text-sm font-semibold mb-2 text-[var(--text-primary)]"
              >
                Password
              </label>
              <input
                type="password"
                name="password"
                id="password"
                value={@form[:password].value}
                class={[
                  "w-full px-4 py-3 rounded-xl bg-base-100/50 border transition-all text-[var(--text-primary)]",
                  if(@errors[:password],
                    do: "border-error focus:border-error focus:ring-2 focus:ring-error/20",
                    else:
                      "border-base-content/10 focus:border-[var(--accent)] focus:ring-2 focus:ring-[var(--accent)]/20"
                  ),
                  "focus:outline-none"
                ]}
                placeholder="••••••••"
              />
              <%= if @errors[:password] do %>
                <p class="mt-2 text-sm text-error">{@errors[:password]}</p>
              <% end %>
            </div>

            <div class="flex items-center justify-between text-sm">
              <label class="flex items-center gap-2 cursor-pointer text-[var(--text-primary)]">
                <input type="checkbox" class="checkbox checkbox-sm checkbox-accent" />
                <span>Remember me</span>
              </label>
              <.link
                navigate={~p"/forgot-password"}
                class="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors"
              >
                Forgot password?
              </.link>
            </div>

            <button
              type="submit"
              disabled={@loading}
              class="w-full py-3 px-5 rounded-xl font-semibold btn-gradient text-[#0d1220] glow hover:opacity-90 transition-all disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center gap-2"
            >
              <%= if @loading do %>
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
                <span>Signing in...</span>
              <% else %>
                <span>Sign In</span>
              <% end %>
            </button>
          </.form>

          <%!-- Register Link --%>
          <p class="text-center mt-6 text-sm text-[var(--text-secondary)]">
            Don't have an account?
            <.link
              navigate={~p"/register"}
              class="text-[var(--accent)] hover:text-[var(--text-primary)] font-semibold ml-1 transition-colors"
            >
              Create account
            </.link>
          </p>
        </div>
      </div>
    </div>
    """
  end
end
