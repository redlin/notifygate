defmodule NotifyGate.Release do
  @moduledoc """
  Release tasks for NotifyGate.

  Used to run migrations and seeds in production releases.

  ## Usage

      # Run migrations
      bin/notify_gate eval "NotifyGate.Release.migrate()"

      # Rollback migrations
      bin/notify_gate eval "NotifyGate.Release.rollback(NotifyGate.Repo, 20231001000000)"
  """

  @app :notify_gate

  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    Application.load(@app)
  end
end
