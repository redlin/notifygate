defmodule NotifyGate.Runtime.Limiters do
  @moduledoc """
  Cachex-based de-duplication, throttling, and rate limiting for events.
  """

  @cache :ng_cache

  @doc """
  Checks if an event with the given fingerprint is a duplicate within the window.

  Returns `true` if the event is a duplicate (already seen within window).

  ## Examples

      iex> workspace_id = "ws-123"
      iex> fingerprint = "abc123"
      iex> NotifyGate.Runtime.Limiters.dedup?(workspace_id, fingerprint, 60_000)
      false
      iex> NotifyGate.Runtime.Limiters.dedup?(workspace_id, fingerprint, 60_000)
      true
  """
  def dedup?(workspace_id, fingerprint, window_ms) do
    key = {:dedup, workspace_id, fingerprint}

    case Cachex.get(@cache, key) do
      {:ok, nil} ->
        # Not seen before, mark as seen
        Cachex.put(@cache, key, true, ttl: window_ms)
        false

      {:ok, _} ->
        # Already seen within window
        true

      {:error, _} ->
        # On error, allow the event through
        false
    end
  end

  @doc """
  Throttles a rule to execute only once within the window.

  Returns `true` if the rule can execute (not throttled).

  ## Examples

      iex> workspace_id = "ws-123"
      iex> rule_id = "rule-456"
      iex> NotifyGate.Runtime.Limiters.throttle_once?(workspace_id, rule_id, 30_000)
      true
      iex> NotifyGate.Runtime.Limiters.throttle_once?(workspace_id, rule_id, 30_000)
      false
  """
  def throttle_once?(workspace_id, rule_id, window_ms) do
    key = {:throttle, workspace_id, rule_id}

    case Cachex.get(@cache, key) do
      {:ok, nil} ->
        # Not executed recently, mark as executed
        Cachex.put(@cache, key, true, ttl: window_ms)
        true

      {:ok, _} ->
        # Already executed within window
        false

      {:error, _} ->
        # On error, allow execution
        true
    end
  end

  @doc """
  Throttles a key with burst counting.

  Returns `{:allow, count}` if within burst limit, `{:deny, count}` if exceeded.

  ## Examples

      iex> NotifyGate.Runtime.Limiters.throttle("event:123", 60_000, 3)
      {:allow, 1}
      iex> NotifyGate.Runtime.Limiters.throttle("event:123", 60_000, 3)
      {:allow, 2}
      iex> NotifyGate.Runtime.Limiters.throttle("event:123", 60_000, 3)
      {:allow, 3}
      iex> NotifyGate.Runtime.Limiters.throttle("event:123", 60_000, 3)
      {:deny, 4}
  """
  def throttle(key, window_ms, burst) do
    cache_key = {:throttle_burst, key}

    case Cachex.incr(@cache, cache_key, 1) do
      {:ok, 1} ->
        # First hit, set TTL
        Cachex.expire(@cache, cache_key, window_ms)
        {:allow, 1}

      {:ok, count} when count <= burst ->
        # Within burst limit
        {:allow, count}

      {:ok, count} ->
        # Burst limit exceeded
        {:deny, count}

      {:error, _} ->
        # On error, allow
        {:allow, 1}
    end
  end

  @doc """
  Generic rate limiting counter with TTL.

  Returns `true` if the limit is exceeded.

  ## Examples

      iex> workspace_id = "ws-123"
      iex> scope = :api_key
      iex> ref_id = "key-789"
      iex> NotifyGate.Runtime.Limiters.hit?(workspace_id, scope, ref_id, 10, 60_000)
      false
      iex> for _ <- 1..10, do: NotifyGate.Runtime.Limiters.hit?(workspace_id, scope, ref_id, 10, 60_000)
      iex> NotifyGate.Runtime.Limiters.hit?(workspace_id, scope, ref_id, 10, 60_000)
      true
  """
  def hit?(workspace_id, scope, ref_id, limit, window_ms) do
    key = {:rate_limit, workspace_id, scope, ref_id}

    case Cachex.incr(@cache, key, 1) do
      {:ok, 1} ->
        # First hit, set TTL
        Cachex.expire(@cache, key, window_ms)
        false

      {:ok, count} when count > limit ->
        # Limit exceeded
        true

      {:ok, _count} ->
        # Within limit
        false

      {:error, _} ->
        # On error, don't block
        false
    end
  end

  @doc """
  Resets a rate limit counter for testing purposes.
  """
  def reset(workspace_id, scope, ref_id) do
    key = {:rate_limit, workspace_id, scope, ref_id}
    Cachex.del(@cache, key)
  end

  @doc """
  Resets a throttle counter.

  Useful for testing or emergency manual override.

  ## Examples

      iex> NotifyGate.Runtime.Limiters.reset_throttle("throttle:ws-123:event_type:payment.failed")
      {:ok, true}
  """
  def reset_throttle(throttle_key) do
    cache_key = {:throttle_burst, throttle_key}
    Cachex.del(@cache, cache_key)
  end

  @doc """
  Check if we should log a throttle event for the given key.

  Returns `true` only for the first throttle occurrence within a logging window.
  This prevents log spam while maintaining visibility that throttling is active.

  The logging window matches the throttle window to ensure one log per throttle cycle.

  ## Examples

      iex> NotifyGate.Runtime.Limiters.should_log_throttle?("throttle:ws-123:event_type:payment.failed", 300_000)
      true
      iex> NotifyGate.Runtime.Limiters.should_log_throttle?("throttle:ws-123:event_type:payment.failed", 300_000)
      false
  """
  def should_log_throttle?(throttle_key, log_window_ms) do
    require Logger
    log_key = {:throttle_logged, throttle_key}

    # Strategy: Use incr which is atomic. If key doesn't exist, incr creates it.
    # The FIRST incr in a window will get count=1, others get count>1.
    # When TTL expires, Cachex deletes the key, so next incr gets count=1 again.
    case Cachex.incr(@cache, log_key, 1) do
      {:ok, 1} ->
        # First hit in this window - set TTL and allow log
        Cachex.expire(@cache, log_key, log_window_ms)

        Logger.debug(
          "Throttle log flag SET for #{throttle_key}, TTL: #{log_window_ms}ms (count: 1, first in window)"
        )

        true

      {:ok, count} when count > 1 ->
        # Subsequent hit - check if TTL still exists
        case Cachex.ttl(@cache, log_key) do
          {:ok, ttl} when is_integer(ttl) and ttl > 0 ->
            # TTL is active, we're in the same window, skip log
            ttl_seconds = div(ttl, 1000)

            Logger.debug(
              "Throttle log flag active for #{throttle_key}, count: #{count}, TTL remaining: #{ttl_seconds}s - skipping log"
            )

            false

          _ ->
            # TTL is nil, 0, or negative = expired, but counter was incremented before expiry
            # This is a race: the key existed (so count > 1), but TTL expired between incr and ttl check
            # To be safe, skip logging since we already incremented the counter
            Logger.debug(
              "Throttle log flag EXISTS but TTL unclear for #{throttle_key}, count: #{count} - skipping log (race condition)"
            )

            false
        end

      {:error, reason} ->
        # On cache error, allow logging to be safe
        Logger.warning(
          "Throttle log incr error for #{throttle_key}: #{inspect(reason)} - allowing log"
        )

        true
    end
  end

  @doc """
  Reset the throttle logging flag for a given throttle key.

  Useful for testing or when you want to force a throttle log to be created
  even if one was recently logged.

  ## Examples

      iex> NotifyGate.Runtime.Limiters.reset_throttle_log("throttle:ws-123:event_type:payment.failed")
      {:ok, true}
  """
  def reset_throttle_log(throttle_key) do
    log_key = {:throttle_logged, throttle_key}
    Cachex.del(@cache, log_key)
  end

  @doc """
  Gets current count for a throttle key.

  Returns the current count and whether it's within the burst limit.

  ## Examples

      iex> NotifyGate.Runtime.Limiters.get_throttle_count("throttle:ws-123:event_type:payment.failed", 3)
      {:ok, 2, true}  # 2 events, within burst limit of 3
  """
  def get_throttle_count(throttle_key, burst) do
    cache_key = {:throttle_burst, throttle_key}

    case Cachex.get(@cache, cache_key) do
      {:ok, nil} ->
        {:ok, 0, true}

      {:ok, count} ->
        {:ok, count, count <= burst}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
