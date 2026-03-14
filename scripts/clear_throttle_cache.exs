#!/usr/bin/env mix run
#
# Clear the entire Cachex cache to reset all throttle logs
#
# Usage:
#   mix run scripts/clear_throttle_cache.exs
#

IO.puts("\n🔄 Clearing Cachex Cache\n")
IO.puts(String.duplicate("=", 60))

# Get cache stats before clearing
{:ok, size} = Cachex.size(:ng_cache)
IO.puts("Current cache size: #{size} entries")

# Clear the cache
case Cachex.clear(:ng_cache) do
  {:ok, _} ->
    IO.puts("✅ Cache cleared successfully!")
    IO.puts("")
    IO.puts("All throttle counters and throttle log flags have been reset.")
    IO.puts("The next throttled event will create a new EventLog entry.")
    IO.puts("")

  {:error, reason} ->
    IO.puts("❌ Failed to clear cache: #{inspect(reason)}")
    System.halt(1)
end

IO.puts(String.duplicate("=", 60))
IO.puts("")
