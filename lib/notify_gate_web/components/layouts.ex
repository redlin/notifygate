defmodule NotifyGateWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use NotifyGateWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders the NotifyGate logo icon.

  ## Examples

      <.logo_icon size="sm" />
      <.logo_icon size="md" />
      <.logo_icon size="lg" />
  """
  attr :size, :string, default: "md", values: ["sm", "md", "lg"]
  attr :class, :string, default: nil

  def logo_icon(assigns) do
    {container_class, svg_size} =
      case assigns.size do
        "sm" -> {"h-10 w-10", "28"}
        "md" -> {"h-12 w-12", "32"}
        "lg" -> {"h-14 w-14", "36"}
      end

    assigns =
      assigns
      |> assign(:container_class, container_class)
      |> assign(:svg_size, svg_size)

    ~H"""
    <span class={[
      "inline-flex items-center justify-center rounded-xl bg-[var(--secondary)] ring-1 ring-base-content/10 glow",
      @container_class,
      @class
    ]}>
      <svg width={@svg_size} height={@svg_size} viewBox="2 3 20 18" fill="none" aria-hidden="true">
        <rect
          x="3.5"
          y="4"
          width="17"
          height="16"
          rx="3"
          stroke="currentColor"
          stroke-width="1.6"
        />
        <path
          d="M12 8a3 3 0 0 0-3 3v2.2l-.9 1.5a.8.8 0 0 0 .68 1.2h6.44a.8.8 0 0 0 .68-1.2l-.91-1.5V11a3 3 0 0 0-3-3Z"
          fill="var(--accent)"
        />
        <circle cx="17.5" cy="7" r="2" fill="var(--alert)" />
      </svg>
    </span>
    """
  end

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="navbar px-4 sm:px-6 lg:px-8">
      <div class="flex-1">
        <a href="/" class="flex-1 flex w-fit items-center gap-2">
          <img src={~p"/images/logo.svg"} width="36" />
          <span class="text-sm font-semibold">v{Application.spec(:phoenix, :vsn)}</span>
        </a>
      </div>
      <div class="flex-none">
        <ul class="flex flex-column px-1 space-x-4 items-center">
          <li>
            <a href="https://phoenixframework.org/" class="btn btn-ghost">Website</a>
          </li>
          <li>
            <a href="https://github.com/phoenixframework/phoenix" class="btn btn-ghost">GitHub</a>
          </li>
          <li>
            <.theme_toggle />
          </li>
          <li>
            <a href="https://hexdocs.pm/phoenix/overview.html" class="btn btn-primary">
              Get Started <span aria-hidden="true">&rarr;</span>
            </a>
          </li>
        </ul>
      </div>
    </header>

    <main class="px-4 py-20 sm:px-6 lg:px-8">
      <div class="mx-auto max-w-2xl space-y-4">
        {render_slot(@inner_block)}
      </div>
    </main>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />
      <.flash kind={:warning} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Renders the public-facing header with navigation and theme toggle.
  Used on marketing pages like home and documentation.
  """
  attr :github_url, :string, default: "https://github.com/your-org/notifygate"

  def public_header(assigns) do
    ~H"""
    <header class="sticky top-0 z-50 backdrop-blur bg-base-100/60 border-b border-base-content/5">
      <div class="mx-auto max-w-7xl px-4 py-4 flex items-center justify-between">
        <a href="/" class="flex items-center gap-3">
          <.logo_icon size="md" />
          <span class="font-semibold text-xl tracking-tight">NotifyGate</span>
        </a>
        <nav class="hidden md:flex items-center gap-7 text-[var(--text-secondary)]">
          <a class="hover:text-(--text-primary) transition-colors" href="/">
            Home
          </a>
          <a class="hover:text-(--text-primary) transition-colors" href="/integration">
            Docs
          </a>
          <a
            class="hover:text-(--text-primary) transition-colors"
            href={@github_url}
            target="_blank"
            rel="noopener noreferrer"
          >
            GitHub
          </a>
        </nav>
        <div class="hidden md:flex items-center gap-3">
          <.theme_toggle />
          <a href="/login" class="px-4 py-2 rounded-lg btn-gradient text-[#0d1220] font-semibold">
            Sign In
          </a>
        </div>
        <div class="md:hidden flex items-center gap-2">
          <.theme_toggle />
          <button
            id="menuBtn"
            class="p-2 rounded-lg border border-base-content/10"
            aria-label="Open menu"
          >
            <svg width="22" height="22" viewBox="0 0 24 24" fill="none">
              <path
                d="M4 7h16M4 12h16M4 17h16"
                stroke="currentColor"
                stroke-width="1.6"
                stroke-linecap="round"
              />
            </svg>
          </button>
        </div>
      </div>
      <div id="mobileMenu" class="md:hidden hidden border-t border-base-content/10">
        <div class="px-4 py-3 space-y-2 bg-base-200/60">
          <a class="block py-2" href="/">Home</a>
          <a class="block py-2" href="/integration">Docs</a>
          <a class="block py-2" href={@github_url} target="_blank" rel="noopener noreferrer">
            GitHub
          </a>
          <div class="pt-2">
            <a
              href="/login"
              class="block w-full text-center px-3 py-2 rounded-lg btn-gradient text-[#0d1220] font-semibold"
            >
              Sign In
            </a>
          </div>
        </div>
      </div>
    </header>
    <script>
      const btn = document.getElementById('menuBtn');
      const menu = document.getElementById('mobileMenu');
      if (btn && menu) {
        btn.addEventListener('click', () => menu.classList.toggle('hidden'));
      }
    </script>
    """
  end

  @doc """
  Renders the public-facing footer.
  Used on marketing pages like home and documentation.
  """
  attr :github_url, :string, default: "https://github.com/your-org/notifygate"

  def public_footer(assigns) do
    ~H"""
    <footer class="border-t border-base-content/10 bg-base-200/40">
      <div class="mx-auto max-w-7xl px-4 py-8 flex flex-col md:flex-row gap-4 md:items-center md:justify-between">
        <a href="/" class="flex items-center gap-3">
          <.logo_icon size="sm" />
          <span class="font-semibold tracking-tight">NotifyGate</span>
        </a>
        <p class="text-(--text-secondary) text-sm">
          MIT License · © {Date.utc_today().year} NotifyGate contributors
        </p>
        <div class="flex gap-5 text-sm items-center text-(--text-secondary)">
          <a class="hover:text-(--text-primary) transition-colors" href="/integration">Docs</a>
          <a
            class="hover:text-(--text-primary) transition-colors"
            href={@github_url}
            target="_blank"
            rel="noopener noreferrer"
          >
            GitHub
          </a>
        </div>
      </div>
    </footer>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
