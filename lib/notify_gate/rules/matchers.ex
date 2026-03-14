defmodule NotifyGate.Rules.Matchers do
  @moduledoc """
  Handles rule matching logic for scope and match conditions.
  """

  require Logger

  @doc """
  Check if rule applies to event based on scope and match conditions.
  """
  def rule_applies?(rule, event) do
    scope_match = scope_matches?(rule.scope, event)
    match_satisfy = match_conditions_satisfy?(rule.match, event)

    Logger.debug(
      "Rule '#{rule.name}' - scope_match: #{scope_match}, match_satisfy: #{match_satisfy}"
    )

    scope_match and match_satisfy
  end

  @doc """
  Check if rule scope matches event.
  Scope is hierarchical: tenant_id → project → module
  """
  def scope_matches?(scope, _event) when scope == %{}, do: true

  def scope_matches?(scope, event) do
    # tenant_id check
    tenant_match =
      case scope["tenant_id"] do
        nil -> true
        tenant_id -> event.tenant_id == tenant_id
      end

    # project check
    project_match =
      case scope["project"] do
        nil -> true
        project -> event.project == project
      end

    # module check
    module_match =
      case scope["module"] do
        nil -> true
        mod -> event.module == mod
      end

    tenant_match and project_match and module_match
  end

  @doc """
  Check if match conditions are satisfied.
  Supports: level, tags_any, tags_all, event_type (or legacy event_key),
           dedup_key_prefix, title_regex, metadata_match, environment
  """
  def match_conditions_satisfy?(match, _event) when match == %{}, do: true

  def match_conditions_satisfy?(match, event) do
    Enum.all?(match, fn {condition, value} ->
      case condition do
        "level" ->
          event.level in parse_atoms(value)

        "tags_any" ->
          Enum.any?(value, fn tag -> tag in event.tags end)

        "tags_all" ->
          Enum.all?(value, fn tag -> tag in event.tags end)

        # New naming (preferred)
        "event_type" ->
          event.type in value

        # Legacy naming (deprecated, for backward compatibility)
        "event_key" ->
          event.type in value

        "dedup_key_prefix" ->
          event.dedup_key &&
            Enum.any?(value, fn prefix -> String.starts_with?(event.dedup_key, prefix) end)

        "title_regex" ->
          case Regex.compile(value) do
            {:ok, regex} -> Regex.match?(regex, event.title)
            {:error, _} -> false
          end

        "metadata_match" ->
          Enum.all?(value, fn {key, val} ->
            Map.get(event.metadata, key) == val
          end)

        "environment" ->
          event.environment in value

        _ ->
          Logger.warning("Unknown match condition: #{condition}")
          true
      end
    end)
  end

  defp parse_atoms(list) when is_list(list) do
    Enum.map(list, fn
      atom when is_atom(atom) -> atom
      str when is_binary(str) -> String.to_existing_atom(str)
    end)
  end
end
