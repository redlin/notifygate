defmodule NotifyGateWeb.Auth.RegisterLive do
  use NotifyGateWeb, :live_view

  require Logger

  on_mount {NotifyGateWeb.LiveUserAuth, :live_no_user}

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Create Account")
     |> assign(:form, to_form(%{"email" => "", "password" => "", "password_confirmation" => ""}))
     |> assign(:errors, %{})}
  end

  def handle_event(
        "submit",
        %{
          "email" => email,
          "password" => password,
          "password_confirmation" => password_confirmation
        },
        socket
      ) do
    errors = validate_form(email, password, password_confirmation)

    if errors == %{} do
      case NotifyGate.Accounts.User
           |> Ash.Changeset.for_create(:register_with_password, %{
             email: email,
             password: password,
             password_confirmation: password_confirmation
           })
           |> Ash.Changeset.set_context(%{private: %{ash_authentication?: true}})
           |> Ash.create() do
        {:ok, _user} ->
          {:noreply,
           socket
           |> put_flash(
             :info,
             "Account created successfully! Please check your email to confirm your account."
           )
           |> redirect(to: ~p"/login")}

        {:error, changeset} ->
          server_errors = extract_changeset_errors(changeset)

          {:noreply,
           socket
           |> assign(:errors, server_errors)
           |> assign(
             :form,
             to_form(%{"email" => email, "password" => "", "password_confirmation" => ""})
           )}
      end
    else
      {:noreply, assign(socket, :errors, errors)}
    end
  end

  defp validate_form(email, password, password_confirmation) do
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

  defp extract_changeset_errors(changeset) do
    Enum.reduce(changeset.errors, %{}, fn error, acc ->
      case error do
        # Ash error struct format
        %{field: field, message: message} when is_atom(field) and is_binary(message) ->
          Map.put(acc, field, message)

        # Tuple format {field, {message, _}}
        {field, {message, _}} ->
          Map.put(acc, field, message)

        # Fallback for other formats
        _ ->
          acc
      end
    end)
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

        <%!-- Register Card --%>
        <div class="bg-[var(--secondary)] backdrop-blur-xl rounded-2xl p-8 shadow-2xl ring-1 ring-base-content/10">
          <h2 class="text-2xl font-bold text-center mb-2 text-[var(--text-primary)]">
            Create your account
          </h2>
          <p class="text-center text-[var(--text-secondary)] mb-8">Get started with NotifyGate</p>

          <%!-- Register Form --%>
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
                autocomplete="new-password"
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
                Confirm Password
              </label>
              <input
                type="password"
                name="password_confirmation"
                id="password_confirmation"
                value={@form[:password_confirmation].value}
                autocomplete="new-password"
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
              Create Account
            </button>
          </.form>

          <%!-- Login Link --%>
          <p class="text-center mt-6 text-sm text-[var(--text-secondary)]">
            Already have an account?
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
