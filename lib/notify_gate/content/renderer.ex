defmodule NotifyGate.Content.Renderer do
  @moduledoc """
  Renders and truncates content for different channel formats.
  """

  @doc """
  Renders a template with the given format and assigns.
  """
  def render(template, _format, assigns) do
    try do
      # Simple variable substitution
      content =
        Enum.reduce(assigns, template, fn {key, value}, acc ->
          String.replace(acc, "{{#{key}}}", to_string(value))
        end)

      {:ok, content}
    rescue
      e ->
        {:error, {:render_error, e}}
    end
  end

  @doc """
  Truncates markdown content to the specified length.
  """
  def truncate_markdown(content, max_length) when is_binary(content) do
    # Strip any HTML first
    plain = strip_html(content)
    truncate_text(plain, max_length)
  end

  @doc """
  Truncates HTML content to the specified visible character length.
  """
  def truncate_html(content, max_length) when is_binary(content) do
    # Count visible characters approximately
    visible = strip_html(content)

    if String.length(visible) > max_length do
      # Simple truncation - in production would use a proper HTML parser
      truncated = String.slice(content, 0, max_length)
      truncated <> "… <em>(truncated)</em>"
    else
      content
    end
  end

  @doc """
  Truncates plain text content.
  """
  def truncate_text(content, max_length) when is_binary(content) do
    if String.length(content) > max_length do
      String.slice(content, 0, max_length) <> "… (truncated)"
    else
      content
    end
  end

  # Helper to strip HTML tags
  defp strip_html(content) do
    content
    |> String.replace(~r/<[^>]*>/, "")
    |> String.replace(~r/&[a-z]+;/, " ")
  end
end
