defmodule NotifyGate.JsonLogFormatter do
  @moduledoc """
  JSON log formatter for structured logging in production.

  Outputs logs as single-line JSON objects for easy parsing by log aggregation
  tools like Datadog, Grafana Loki, ELK stack, etc.

  Example output:
      {"time":"2025-11-30T14:30:45.123Z","level":"info","msg":"GET /health","metadata":{"request_id":"abc123"}}
  """

  @doc """
  Formats a log entry as JSON.
  """
  def format(level, message, timestamp, metadata) do
    json =
      %{
        time: format_timestamp(timestamp),
        level: level,
        msg: IO.iodata_to_binary(message)
      }
      |> maybe_add_metadata(metadata)
      |> Jason.encode!()

    [json, "\n"]
  rescue
    _ -> "#{inspect({level, message, metadata})}\n"
  end

  defp maybe_add_metadata(map, []), do: map

  defp maybe_add_metadata(map, metadata) do
    # Filter out non-serializable values and convert to map
    cleaned =
      metadata
      |> Enum.reject(fn {_k, v} ->
        is_pid(v) or is_port(v) or is_reference(v) or is_function(v)
      end)
      |> Map.new(fn {k, v} -> {k, serialize_value(v)} end)

    if map_size(cleaned) > 0 do
      Map.put(map, :metadata, cleaned)
    else
      map
    end
  end

  defp serialize_value(v) when is_binary(v), do: v
  defp serialize_value(v) when is_atom(v), do: v
  defp serialize_value(v) when is_number(v), do: v
  defp serialize_value(v) when is_list(v), do: Enum.map(v, &serialize_value/1)

  defp serialize_value(v) when is_map(v),
    do: Map.new(v, fn {k, val} -> {k, serialize_value(val)} end)

  defp serialize_value(v), do: inspect(v)

  defp format_timestamp({date, {h, m, s, ms}}) do
    {year, month, day} = date

    [
      Integer.to_string(year),
      "-",
      pad(month),
      "-",
      pad(day),
      "T",
      pad(h),
      ":",
      pad(m),
      ":",
      pad(s),
      ".",
      pad(ms, 3),
      "Z"
    ]
    |> IO.iodata_to_binary()
  end

  defp pad(int, count \\ 2) do
    int
    |> Integer.to_string()
    |> String.pad_leading(count, "0")
  end
end
