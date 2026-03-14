defmodule NotifyGateWeb.Plugs.RateLimitPlug do
  @moduledoc """
  Custom rate limiting plug using Hammer v7.x with ETS backend.
  Replaces the deprecated Hammer.Plug with a modern implementation.
  """

  use Hammer, backend: :ets

  import Plug.Conn
  require Logger

  @doc """
  Initialize the plug with rate limiting configuration.

  ## Options
    * `:bucket` - Rate limit bucket name (required)
    * `:scale_ms` - Time window in milliseconds (required)
    * `:limit` - Maximum number of requests in the time window (required)
    * `:by` - Method to identify unique clients, defaults to `:ip`
      - `:ip` - Use client IP address
      - `{:header, "header-name"}` - Use specific header value
      - `{:conn, fun}` - Use custom function to extract identifier from conn

  ## Example
      plug NotifyGateWeb.Plugs.RateLimitPlug,
        bucket: "api:ingest",
        scale_ms: 10_000,
        limit: 100,
        by: :ip
  """
  def init(opts) do
    bucket = Keyword.fetch!(opts, :bucket)
    scale_ms = Keyword.fetch!(opts, :scale_ms)
    limit = Keyword.fetch!(opts, :limit)
    by = Keyword.get(opts, :by, :ip)

    %{
      bucket: bucket,
      scale_ms: scale_ms,
      limit: limit,
      by: by
    }
  end

  def call(conn, config) do
    identifier = get_identifier(conn, config.by)
    bucket_key = "#{config.bucket}:#{identifier}"

    # Get current timestamp for debugging
    now = System.system_time(:millisecond)

    Logger.debug("""
    [RateLimit] Checking rate limit:
      - Bucket: #{config.bucket}
      - Identifier: #{identifier}
      - Full Key: #{bucket_key}
      - Window: #{config.scale_ms}ms
      - Limit: #{config.limit}
      - Request Path: #{conn.request_path}
      - Request Method: #{conn.method}
      - Timestamp: #{now}
    """)

    # Hammer v7.x uses hit/3 which returns {:allow, count} or {:deny, retry_after_ms}
    # Note: retry_after_ms is the time in milliseconds until the rate limit window expires
    case hit(bucket_key, config.scale_ms, config.limit) do
      {:allow, count} ->
        Logger.info(
          "[RateLimit] ✓ Request allowed - Count: #{count}/#{config.limit} in window (Path: #{conn.request_path})"
        )

        conn

      {:deny, retry_after_ms} ->
        Logger.warning(
          "[RateLimit] ✗ Rate limit exceeded for #{bucket_key} - Retry after #{retry_after_ms}ms (Path: #{conn.request_path})"
        )

        conn
        |> put_resp_content_type("application/json")
        |> send_resp(
          429,
          Jason.encode!(%{
            error: "Too Many Requests",
            message:
              "Rate limit exceeded. Maximum #{config.limit} requests per #{config.scale_ms}ms.",
            retry_after: retry_after_ms
          })
        )
        |> halt()
    end
  end

  defp get_identifier(conn, :ip) do
    conn.remote_ip
    |> Tuple.to_list()
    |> Enum.join(".")
  end

  defp get_identifier(conn, {:header, header_name}) do
    case get_req_header(conn, header_name) do
      [value | _] -> value
      [] -> "unknown"
    end
  end

  defp get_identifier(conn, {:conn, fun}) when is_function(fun, 1) do
    fun.(conn)
  end

  @doc """
  Debug helper to inspect current rate limit state for a bucket key.
  Call from IEx: NotifyGateWeb.Plugs.RateLimitPlug.inspect_bucket("api:ingest:127.0.0.1")
  """
  def inspect_bucket(bucket_key) do
    table_name = __MODULE__

    case :ets.lookup(table_name, bucket_key) do
      [] ->
        IO.puts("No entries found for key: #{bucket_key}")

      entries ->
        IO.puts("\nEntries for key: #{bucket_key}")

        Enum.each(entries, fn entry ->
          IO.inspect(entry, label: "Entry")
        end)
    end

    # Also show all entries in the table
    IO.puts("\nAll entries in rate limit table:")

    :ets.tab2list(table_name)
    |> Enum.take(20)
    |> Enum.each(fn entry ->
      IO.inspect(entry, label: "Table Entry")
    end)
  end
end
