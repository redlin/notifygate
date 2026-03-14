defmodule NotifyGate.Rules.Evaluator do
  @moduledoc """
  Evaluates rules against events to determine matches and actions.

  ## Match Schema
  ```json
  {
    "levels": ["info","warn","error"],
    "title_includes": ["timeout","latency"],
    "tags_all": ["prod","auth"],
    "tags_any": ["billing","critical"],
    "projects": ["handmall", "admin-panel"],
    "modules": ["payments", "auth"],
    "environments": ["prod", "staging"],
    "silence": false
  }
  ```

  ## Actions Schema
  ```json
  {
    "channels": [
      {"channel_id":"uuid","template_id":"uuid","truncate":{"markdown":2000,"html":4000}},
      {"channel_id":"uuid","use_plain":true}
    ],
    "close_after_deliver": false
  }
  ```
  """

  @doc """
  Checks if an event matches a rule's criteria.

  ## Examples

      iex> rule = %{match: %{"levels" => ["info", "warn"]}}
      iex> event = %{level: :info}
      iex> NotifyGate.Rules.Evaluator.match_event?(rule, event)
      true

      iex> rule = %{match: %{"title_includes" => ["timeout"]}}
      iex> event = %{title: "Request timeout occurred"}
      iex> NotifyGate.Rules.Evaluator.match_event?(rule, event)
      true

      iex> rule = %{match: %{"tags_all" => ["prod", "auth"]}}
      iex> event = %{tags: ["prod", "auth", "api"]}
      iex> NotifyGate.Rules.Evaluator.match_event?(rule, event)
      true
  """
  def match_event?(rule, event) do
    match = rule.match || %{}

    # Check levels
    levels_match =
      if levels = match["levels"] do
        event_level = to_string(event.level || "")
        event_level in levels
      else
        true
      end

    # Check title_includes
    title_match =
      if title_includes = match["title_includes"] do
        title = String.downcase(event.title || "")

        Enum.any?(title_includes, fn pattern ->
          String.contains?(title, String.downcase(pattern))
        end)
      else
        true
      end

    # Check tags_all
    tags_all_match =
      if tags_all = match["tags_all"] do
        event_tags = event.tags || []
        Enum.all?(tags_all, fn tag -> tag in event_tags end)
      else
        true
      end

    # Check tags_any
    tags_any_match =
      if tags_any = match["tags_any"] do
        event_tags = event.tags || []
        Enum.any?(tags_any, fn tag -> tag in event_tags end)
      else
        true
      end

    # Check modules (string matching)
    module_match =
      if modules = match["modules"] do
        event.module && event.module in modules
      else
        true
      end

    # Check projects (string matching)
    project_match =
      if projects = match["projects"] do
        event.project && event.project in projects
      else
        true
      end

    # Check environments
    env_match =
      if environments = match["environments"] do
        event.environment && event.environment in environments
      else
        true
      end

    # All conditions must match
    levels_match and title_match and tags_all_match and tags_any_match and
      module_match and project_match and env_match
  end

  @doc """
  Returns the effective actions for a rule.
  """
  def effective_actions(rule, _event) do
    actions = rule.actions || %{}
    channels = actions["channels"] || []

    Enum.map(channels, fn channel_config ->
      %{
        channel_id: channel_config["channel_id"],
        template_id: channel_config["template_id"],
        use_plain: channel_config["use_plain"] || false,
        truncate: channel_config["truncate"] || %{}
      }
    end)
  end

  @doc """
  Checks if a rule should silence the event.
  """
  def should_silence?(rule) do
    match = rule.match || %{}
    match["silence"] == true
  end
end
