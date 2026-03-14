defmodule NotifyGate.Repo.Migrations.FixRuleScopeColumnType do
  use Ecto.Migration

  def up do
    # Change scope from text to jsonb with explicit casting
    execute "ALTER TABLE rules ALTER COLUMN scope TYPE jsonb USING scope::jsonb"
    execute "ALTER TABLE rules ALTER COLUMN scope SET DEFAULT '{}'::jsonb"

    # Add new columns (skip if already exist)
    alter table(:rules) do
      add_if_not_exists :schedule, :map, null: false, default: %{}
      add_if_not_exists :stop_on_match, :boolean, null: false, default: false
    end
  end

  def down do
    alter table(:rules) do
      remove_if_exists :stop_on_match, :boolean
      remove_if_exists :schedule, :map
    end

    execute "ALTER TABLE rules ALTER COLUMN scope TYPE text"
    execute "ALTER TABLE rules ALTER COLUMN scope SET DEFAULT ''"
  end
end
