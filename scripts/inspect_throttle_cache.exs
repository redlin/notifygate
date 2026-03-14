#!/usr/bin/env mix run
#
# Inspect throttle cache state to debug logging issues
#
# Usage:
#   mix run scripts/inspect_throttle_cache.exs [throttle_key]
#

alias NotifyGate.Runtime.Limiters

IO.puts("\n🔍 Inspecting Throttle Cache State\n")
IO.puts(String.duplicate("=", 60))

# Get cache size
{:ok, size} = Cachex.size(:ng_cache)
IO.puts("Total cache entries: #{size}")
IO.puts("")

# List all keys in cache
case Cachex.keys(:ng_cache) do
  {:ok, keys} ->
    IO.puts("Cache keys (#{length(keys)}):")

    throttle_keys = Enum.filter(keys, fn key ->
      case key do
        {:throttle_logged, _} -> true
        {:throttle_burst, _} -> true
        _ -> false
      end
    end)

    if Enum.empty?(throttle_keys) do
      IO.puts("  (no throttle-related keys found)")
    else
      IO.puts("\nThrottle-related keys:")
      for key <- throttle_keys do
        case Cachex.get(:ng_cache, key) do
          {:ok, value} ->
            # Get TTL
            {:ok, ttl} = Cachex.ttl(:ng_cache, key)
            ttl_seconds = if ttl, do: div(ttl, 1000), else: "no expiry"

            case key do
              {:throttle_logged, throttle_key} ->
                IO.puts("\n  📝 Logged Flag:")
                IO.puts("     Key: #{throttle_key}")
                IO.puts("     Value: #{inspect(value)}")
                IO.puts("     TTL: #{ttl_seconds}s remaining")

              {:throttle_burst, throttle_key} ->
                IO.puts("\n  📊 Counter:")
                IO.puts("     Key: #{throttle_key}")
                IO.puts("     Count: #{value}")
                IO.puts("     TTL: #{ttl_seconds}s remaining")
            end

          {:ok, nil} ->
            IO.puts("  #{inspect(key)}: (nil)")

          {:error, reason} ->
            IO.puts("  #{inspect(key)}: ERROR - #{inspect(reason)}")
        end
      end
    end

  {:error, reason} ->
    IO.puts("❌ Failed to get cache keys: #{inspect(reason)}")
end

IO.puts("\n" <> String.duplicate("=", 60))

# Check specific throttle key if provided
case System.argv() do
  [throttle_key] ->
    IO.puts("\n🔎 Checking specific key: #{throttle_key}\n")

    # Check logged flag
    logged_key = {:throttle_logged, throttle_key}
    case Cachex.get(:ng_cache, logged_key) do
      {:ok, nil} ->
        IO.puts("  Logged flag: NOT SET (will log next throttle)")

      {:ok, value} ->
        {:ok, ttl} = Cachex.ttl(:ng_cache, logged_key)
        ttl_seconds = if ttl, do: div(ttl, 1000), else: "no expiry"
        IO.puts("  Logged flag: #{inspect(value)} (TTL: #{ttl_seconds}s)")

      {:error, reason} ->
        IO.puts("  Logged flag: ERROR - #{inspect(reason)}")
    end

    # Check burst counter
    burst_key = {:throttle_burst, throttle_key}
    case Cachex.get(:ng_cache, burst_key) do
      {:ok, nil} ->
        IO.puts("  Burst counter: 0 (no throttles yet)")

      {:ok, count} ->
        {:ok, ttl} = Cachex.ttl(:ng_cache, burst_key)
        ttl_seconds = if ttl, do: div(ttl, 1000), else: "no expiry"
        IO.puts("  Burst counter: #{count} (TTL: #{ttl_seconds}s)")

      {:error, reason} ->
        IO.puts("  Burst counter: ERROR - #{inspect(reason)}")
    end

  _ ->
    IO.puts("\nTip: Run with a throttle key to inspect specific entry:")
    IO.puts("  mix run scripts/inspect_throttle_cache.exs \"throttle:workspace-id:event_type:payment.failed\"")
end

IO.puts("")
