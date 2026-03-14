defmodule NotifyGateWeb.Auth.ResetPasswordLive do
  use NotifyGateWeb, :live_view

  require Logger

  on_mount {NotifyGateWeb.LiveUserAuth, :live_no_user}

  def mount(%{"token" => token}, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Reset Password")
     |> assign(:token, token)
     |> assign(:form, to_form(%{"password" => "", "password_confirmation" => ""}))
     |> assign(:errors, %{})}
  end

  def handle_event(
        "submit",
        %{"password" => password, "password_confirmation" => password_confirmation},
        socket
      ) do
    # Validate passwords match first
    errors = validate_passwords(password, password_confirmation)

    if errors == %{} do
      # Use the password strategy to reset the password
      case AshAuthentication.Info.strategy(NotifyGate.Accounts.User, :password) do
        {:ok, strategy} ->
          # Execute the reset_password_with_token action via the strategy
          case AshAuthentication.Strategy.action(strategy, :reset, %{
                 "reset_token" => socket.assigns.token,
                 "password" => password,
                 "password_confirmation" => password_confirmation
               }) do
            {:ok, _user} ->
              Logger.info("Password reset successfully")

              {:noreply,
               socket
               |> put_flash(:info, "Password reset successfully! You can now sign in.")
               |> redirect(to: ~p"/login")}

            {:error, error} ->
              Logger.warning("Password reset failed: #{inspect(error)}")
              error_message = extract_error_message(error)

              {:noreply,
               socket
               |> put_flash(:error, error_message)
               |> assign(:form, to_form(%{"password" => "", "password_confirmation" => ""}))}
          end

        {:error, _} ->
          {:noreply,
           socket
           |> put_flash(:error, "Password reset is not configured properly.")
           |> redirect(to: ~p"/login")}
      end
    else
      {:noreply, assign(socket, :errors, errors)}
    end
  end

  defp validate_passwords(password, password_confirmation) do
    errors = %{}

    errors =
      if password == "" or is_nil(password) do
        Map.put(errors, :password, "Password is required")
      else
        if String.length(password) < 8 do
          Map.put(errors, :password, "Password must be at least 8 characters")
        else
          errors
        end
      end

    errors =
      if password_confirmation == "" or is_nil(password_confirmation) do
        Map.put(errors, :password_confirmation, "Password confirmation is required")
      else
        if password != password_confirmation do
          Map.put(errors, :password_confirmation, "Passwords do not match")
        else
          errors
        end
      end

    errors
  end

  defp extract_error_message(%Ash.Error.Invalid{errors: errors}) do
    errors
    |> Enum.map(&extract_single_error/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.join(", ")
    |> case do
      "" -> "Invalid or expired reset token"
      msg -> msg
    end
  end

  defp extract_error_message(%{message: message}) when is_binary(message), do: message
  defp extract_error_message(error) when is_binary(error), do: error
  defp extract_error_message(_), do: "Invalid or expired reset token"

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

        <%!-- Reset Password Card --%>
        <div class="bg-[var(--secondary)] backdrop-blur-xl rounded-2xl p-8 shadow-2xl ring-1 ring-base-content/10">
          <h2 class="text-2xl font-bold text-center mb-2 text-[var(--text-primary)]">
            Set new password
          </h2>
          <p class="text-center text-[var(--text-secondary)] mb-8">
            Enter your new password below
          </p>

          <%!-- Reset Password Form --%>
          <.form for={@form} phx-submit="submit" class="space-y-4">
            <div>
              <label
                for="password"
                class="block text-sm font-semibold mb-2 text-[var(--text-primary)]"
              >
                New Password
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
                placeholder="At least 8 characters"
                autofocus
              />
              <%= if @errors[:password] do %>
                <p class="mt-2 text-sm text-error">{@errors[:password]}</p>
              <% end %>
            </div>

            <div>
              <label
                for="password_confirmation"
                class="block text-sm font-semibold mb-2 text-[var(--text-primary)]"
              >
                Confirm New Password
              </label>
              <input
                type="password"
                name="password_confirmation"
                id="password_confirmation"
                value={@form[:password_confirmation].value}
                class={[
                  "w-full px-4 py-3 rounded-xl bg-base-100/50 border transition-all text-[var(--text-primary)]",
                  if(@errors[:password_confirmation],
                    do: "border-error focus:border-error focus:ring-2 focus:ring-error/20",
                    else:
                      "border-base-content/10 focus:border-[var(--accent)] focus:ring-2 focus:ring-[var(--accent)]/20"
                  ),
                  "focus:outline-none"
                ]}
                placeholder="Confirm your password"
              />
              <%= if @errors[:password_confirmation] do %>
                <p class="mt-2 text-sm text-error">{@errors[:password_confirmation]}</p>
              <% end %>
            </div>

            <button
              type="submit"
              class="w-full py-3 px-5 rounded-xl font-semibold btn-gradient text-[#0d1220] glow hover:opacity-90 transition-all"
            >
              Reset Password
            </button>
          </.form>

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
