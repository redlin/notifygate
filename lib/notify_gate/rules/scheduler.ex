defmodule NotifyGate.Rules.Scheduler do
  @moduledoc """
  Handles rule scheduling logic including silence windows and active hours.
  """

  require Logger

  @doc """
  Check if current time is within silence window for a rule.
  Returns true if the rule should be silenced (not executed).
  """
  def in_silence_window?(rule) do
    schedule = rule.schedule

    Logger.debug("🕒 Schedule Check - Rule: #{rule.name}")
    Logger.debug("  Schedule active: #{inspect(schedule["active"])}")

    if schedule["active"] != true do
      Logger.debug("  ✅ Schedule inactive - allowing rule")
      false
    else
      result = check_silence_and_active_hours(schedule)
      Logger.debug("  #{if result, do: "❌ Rule SILENCED", else: "✅ Rule ALLOWED"}")
      result
    end
  end

  defp check_silence_and_active_hours(schedule) do
    # Get timezone from schedule, default to UTC
    timezone = schedule["timezone"] || "UTC"

    # Get current time in UTC then convert to configured timezone
    utc_now = DateTime.utc_now()

    now =
      case DateTime.shift_zone(utc_now, timezone) do
        {:ok, shifted_time} ->
          shifted_time

        {:error, reason} ->
          Logger.warning("  Invalid timezone '#{timezone}': #{inspect(reason)}, using UTC")
          utc_now
      end

    current_time_str =
      "#{String.pad_leading(to_string(now.hour), 2, "0")}:#{String.pad_leading(to_string(now.minute), 2, "0")}"

    Logger.debug("  Timezone: #{timezone}")
    Logger.debug("  Current time in #{timezone}: #{current_time_str}")

    # Check silence windows
    silence_windows = schedule["silence_windows"] || []

    in_silence =
      Enum.any?(silence_windows, fn window ->
        check_silence_window(window, now)
      end)

    Logger.debug("  In silence window: #{in_silence}")

    # Check only_when conditions
    within_active_hours =
      case schedule["only_when"] do
        nil ->
          Logger.debug("  No time restrictions (24/7)")
          true

        only_when ->
          Logger.debug("  Checking active hours: #{inspect(only_when)}")
          result = check_active_hours(only_when, now)
          Logger.debug("  Within active hours: #{result}")
          result
      end

    should_silence = in_silence or not within_active_hours

    Logger.debug(
      "  Should silence? #{should_silence} (in_silence: #{in_silence}, within_active_hours: #{within_active_hours})"
    )

    should_silence
  end

  defp check_silence_window(window, now) do
    start_dt = parse_datetime(window["start"])
    end_dt = parse_datetime(window["end"])

    DateTime.compare(now, start_dt) in [:gt, :eq] and
      DateTime.compare(now, end_dt) in [:lt, :eq]
  end

  defp check_active_hours(only_when, now) do
    cond do
      # New format: time ranges (minute precision)
      # Supports array of ranges like ["09:00-17:00", "20:00-22:00"]
      only_when["time_ranges"] && is_list(only_when["time_ranges"]) ->
        in_time_range?(now, only_when["time_ranges"])

      # Old format: hour array (backward compatibility)
      only_when["hours"] && is_list(only_when["hours"]) ->
        now.hour in only_when["hours"]

      # No restrictions
      true ->
        true
    end
  end

  defp in_time_range?(now, ranges) do
    current_time = {now.hour, now.minute}

    current_str =
      "#{String.pad_leading(to_string(now.hour), 2, "0")}:#{String.pad_leading(to_string(now.minute), 2, "0")}"

    Logger.debug("    Checking time ranges: #{inspect(ranges)}")
    Logger.debug("    Current time: #{current_str} -> #{inspect(current_time)}")

    result =
      Enum.any?(ranges, fn range ->
        case parse_time_range(range) do
          {:ok, start_time, end_time} ->
            is_within = current_time >= start_time and current_time <= end_time

            Logger.debug(
              "    Range #{range}: start=#{inspect(start_time)}, end=#{inspect(end_time)}, within=#{is_within}"
            )

            is_within

          {:error, reason} ->
            Logger.warning("    Invalid time range format: #{range} (#{reason})")
            false
        end
      end)

    Logger.debug("    Final result: #{if result, do: "WITHIN range", else: "OUTSIDE range"}")
    result
  end

  defp parse_time_range(range) when is_binary(range) do
    case String.split(range, "-") do
      [start_str, end_str] ->
        with {:ok, start_time} <- parse_time(String.trim(start_str)),
             {:ok, end_time} <- parse_time(String.trim(end_str)) do
          {:ok, start_time, end_time}
        else
          _ -> {:error, :invalid_format}
        end

      _ ->
        {:error, :invalid_format}
    end
  end

  defp parse_time(time_str) do
    case String.split(time_str, ":") do
      [hour_str, minute_str] ->
        with {hour, ""} <- Integer.parse(hour_str),
             {minute, ""} <- Integer.parse(minute_str),
             true <- hour >= 0 and hour <= 23,
             true <- minute >= 0 and minute <= 59 do
          {:ok, {hour, minute}}
        else
          _ -> {:error, :invalid_time}
        end

      _ ->
        {:error, :invalid_format}
    end
  end

  defp parse_datetime(datetime_str) do
    case DateTime.from_iso8601(datetime_str) do
      {:ok, dt, _offset} -> dt
      {:error, _} -> DateTime.utc_now()
    end
  end
end
