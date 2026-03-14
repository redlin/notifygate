defmodule NotifyGate.Rules.Renderer do
  @moduledoc """
  Handles message rendering using templates with Mustache-style variable replacement.
  """

  @doc """
  Render a message using a template and event data.
  If template is nil, uses default format.
  """
  def render(nil, event) do
    # Default message format - matches "Detailed Alert" template preset
    # Ensure tags and links are lists (not nil)
    tags = event.tags || []
    links = event.links || []
    metadata = event.metadata || %{}

    base = """
    🚨 **[#{event.level}] #{event.title}**

    #{event.content}

    """

    # Build conditional fields
    priority_line =
      if event.priority && event.priority != :normal,
        do: "⚡ Priority: #{event.priority}\n",
        else: ""

    environment_line =
      if event.environment && event.environment != "",
        do: "🌍 Environment: #{event.environment}\n",
        else: ""

    project_line =
      if event.project && event.project != "", do: "📦 Project: #{event.project}\n", else: ""

    module_line =
      if event.module && event.module != "", do: "🔧 Module: #{event.module}\n", else: ""

    type_line = if event.type && event.type != "", do: "📑 Type: #{event.type}\n", else: ""

    source_line =
      if event.source && event.source != "", do: "📍 Source: #{event.source}\n", else: ""

    dedup_key_line =
      if event.dedup_key && event.dedup_key != "",
        do: "\n🔑 Dedup Key: #{event.dedup_key}\n",
        else: ""

    correlation_id_line =
      if event.correlation_id && event.correlation_id != "",
        do: "🔗 Correlation ID: #{event.correlation_id}\n",
        else: ""

    trace_id_line =
      if event.trace_id && event.trace_id != "", do: "🔍 Trace ID: #{event.trace_id}\n", else: ""

    span_id_line =
      if event.span_id && event.span_id != "", do: "📊 Span ID: #{event.span_id}\n", else: ""

    tags_line = if tags != [], do: "\n🏷️ Tags: #{Enum.join(tags, ", ")}\n", else: ""

    links_section =
      if links != [] do
        formatted_links = format_all_links(links)
        "🔗 Links:\n#{formatted_links}\n"
      else
        ""
      end

    metadata_section =
      if metadata != %{} do
        formatted_metadata = format_all_metadata(metadata)
        "📋 Metadata:\n#{formatted_metadata}\n"
      else
        ""
      end

    # Combine all parts
    (base <>
       priority_line <>
       environment_line <>
       project_line <>
       module_line <>
       type_line <>
       source_line <>
       dedup_key_line <>
       correlation_id_line <>
       trace_id_line <>
       span_id_line <>
       tags_line <>
       links_section <>
       metadata_section)
    |> String.trim()
  end

  def render(template, event) do
    # Mustache-style variable replacement with conditional sections
    body = template.body

    # Ensure tags and links are lists (not nil)
    tags = event.tags || []
    links = event.links || []
    metadata = event.metadata || %{}

    body
    # Handle conditional sections first
    |> render_conditional_section("tags", tags, fn t ->
      Enum.join(t, ", ")
    end)
    |> render_conditional_section("links", links, fn l ->
      format_all_links(l)
    end)
    |> render_conditional_section("metadata", metadata, fn m ->
      format_all_metadata(m)
    end)
    |> render_conditional_metadata(metadata)
    # Handle optional field conditional sections
    |> render_conditional_field("priority", event.priority)
    |> render_conditional_field("environment", event.environment)
    |> render_conditional_field("project", event.project)
    |> render_conditional_field("module", event.module)
    |> render_conditional_field("type", event.type)
    |> render_conditional_field("source", event.source)
    |> render_conditional_field("dedup_key", event.dedup_key)
    |> render_conditional_field("correlation_id", event.correlation_id)
    |> render_conditional_field("trace_id", event.trace_id)
    |> render_conditional_field("span_id", event.span_id)
    # Then replace simple variables
    |> String.replace("{{title}}", event.title || "")
    |> String.replace("{{content}}", event.content || "")
    |> String.replace("{{level}}", to_string(event.level))
    |> String.replace("{{project}}", event.project || "")
    |> String.replace("{{module}}", event.module || "")
    |> String.replace("{{tags}}", Enum.join(tags, ", "))
    |> String.replace("{{environment}}", event.environment || "")
    |> String.replace("{{type}}", event.type || "")
    |> String.replace("{{source}}", event.source || "")
    |> String.replace("{{count}}", to_string(event.count))
    |> String.replace("{{priority}}", to_string(event.priority || :normal))
    |> String.replace("{{status}}", to_string(event.status || :open))
    |> String.replace("{{correlation_id}}", event.correlation_id || "")
    |> String.replace("{{trace_id}}", event.trace_id || "")
    |> String.replace("{{span_id}}", event.span_id || "")
    |> String.replace("{{dedup_key}}", event.dedup_key || "")
    # Replace {{links}} with all formatted links
    |> String.replace("{{links}}", format_all_links(links))
    # Replace {{metadata}} with all formatted metadata
    |> String.replace("{{metadata}}", format_all_metadata(metadata))
    |> render_links(links)
    |> render_metadata(metadata)
    # Smart cleanup: remove lines that only contain labels/emojis but no actual values
    |> clean_empty_lines()
  end

  defp render_conditional_section(body, section_name, value, _render_fn)
       when value == [] or value == %{} or is_nil(value) do
    # Remove the entire section including content if value is empty/nil
    regex = ~r/\{\{##{section_name}\}\}.*?\{\{\/#{section_name}\}\}/s
    Regex.replace(regex, body, "")
  end

  defp render_conditional_section(body, section_name, value, render_fn) do
    # Keep the section and render variables inside
    regex = ~r/\{\{##{section_name}\}\}(.*?)\{\{\/#{section_name}\}\}/s

    Regex.replace(regex, body, fn _, inner_content ->
      String.replace(inner_content, "{{#{section_name}}}", render_fn.(value))
    end)
  end

  defp render_conditional_field(body, field_name, value)
       when is_nil(value) or value == "" or value == :normal do
    # Remove the entire section if value is nil, empty, or normal (default priority)
    regex = ~r/\{\{##{field_name}\}\}.*?\{\{\/#{field_name}\}\}/s
    Regex.replace(regex, body, "")
  end

  defp render_conditional_field(body, field_name, value) do
    # Keep the section and render the value inside
    regex = ~r/\{\{##{field_name}\}\}(.*?)\{\{\/#{field_name}\}\}/s

    Regex.replace(regex, body, fn _, inner_content ->
      String.replace(inner_content, "{{#{field_name}}}", to_string(value))
    end)
  end

  defp render_conditional_metadata(body, metadata) when metadata == %{} do
    # Remove all metadata conditional sections if metadata is empty
    Regex.replace(~r/\{\{#metadata\.\w+\}\}.*?\{\{\/metadata\.\w+\}\}/s, body, "")
  end

  defp render_conditional_metadata(body, metadata) do
    # Handle each metadata.key conditional section
    Enum.reduce(metadata, body, fn {key, value}, acc ->
      section_name = "metadata.#{key}"

      regex =
        ~r/\{\{##{Regex.escape(section_name)}\}\}(.*?)\{\{\/#{Regex.escape(section_name)}\}\}/s

      Regex.replace(regex, acc, fn _, inner_content ->
        String.replace(inner_content, "{{#{section_name}}}", to_string(value))
      end)
    end)
    # Remove any remaining empty metadata sections
    |> then(&Regex.replace(~r/\{\{#metadata\.\w+\}\}.*?\{\{\/metadata\.\w+\}\}/s, &1, ""))
  end

  defp render_links(body, links) do
    Enum.reduce(Enum.with_index(links), body, fn {link, idx}, acc ->
      # Support both text/href (old format) and title/url (new schema format)
      text = link["text"] || link["title"] || ""
      href = link["href"] || link["url"] || ""

      acc
      |> String.replace("{{links.#{idx}.text}}", text)
      |> String.replace("{{links.#{idx}.title}}", text)
      |> String.replace("{{links.#{idx}.href}}", href)
      |> String.replace("{{links.#{idx}.url}}", href)
    end)
  end

  defp render_metadata(body, metadata) do
    Enum.reduce(metadata, body, fn {key, value}, acc ->
      String.replace(acc, "{{metadata.#{key}}}", to_string(value))
    end)
  end

  defp format_all_links([]), do: ""

  defp format_all_links(links) do
    links
    |> Enum.with_index(1)
    |> Enum.map(fn {link, idx} ->
      # Support both text/href (old format) and title/url (new schema format)
      text = link["text"] || link["title"] || "Link #{idx}"
      href = link["href"] || link["url"] || ""

      if href != "" do
        "[#{text}](#{href})"
      else
        text
      end
    end)
    |> Enum.join("\n")
  end

  defp format_all_metadata(metadata) when metadata == %{}, do: ""

  defp format_all_metadata(metadata) do
    case Jason.encode(metadata, pretty: true) do
      {:ok, json} -> json
      {:error, _} -> inspect(metadata, pretty: true)
    end
  end

  defp clean_empty_lines(text) when is_binary(text) do
    text
    |> String.split("\n", trim: false)
    |> Enum.map(&String.trim_trailing/1)
    |> Enum.reject(fn line ->
      # Only remove lines that contain ONLY labels/emojis without actual values
      # Keep truly empty lines (intentional blank lines for spacing)

      if line == "" do
        # This is an intentional blank line, keep it
        false
      else
        # Check if line has only labels/emojis but no actual content
        stripped =
          line
          # Remove all emojis (Unicode ranges for emojis)
          |> then(
            &Regex.replace(~r/[\x{1F300}-\x{1F9FF}\x{2600}-\x{26FF}\x{2700}-\x{27BF}]/u, &1, "")
          )
          # Remove common separators and punctuation
          |> then(&Regex.replace(~r/[|:：\-_*\[\]()]/u, &1, ""))
          # Remove common label words in both Chinese and English (case insensitive)
          |> then(
            &Regex.replace(
              ~r/(?:项目|模块|标签|查看详情|Project|Module|Tags|View Details|SKU|Count|Level|Severity|Service|Affected|Title|Content)/iu,
              &1,
              ""
            )
          )
          # Remove any remaining whitespace
          |> String.trim()

        # If nothing substantial remains, this line should be removed
        stripped == ""
      end
    end)
    |> Enum.join("\n")
    # Clean up excessive blank lines (3+ blank lines become 2)
    |> then(&Regex.replace(~r/\n\n\n+/, &1, "\n\n"))
    |> String.trim()
  end

  defp clean_empty_lines(text), do: text
end
