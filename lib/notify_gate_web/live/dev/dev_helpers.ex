defmodule NotifyGateWeb.Dev.DevHelpers do
  @moduledoc """
  Shared helper functions for dev console pages.
  """

  @doc """
  Format integer with thousand separators.
  """
  def format_number(n) when is_integer(n) do
    n
    |> Integer.to_string()
    |> String.reverse()
    |> String.graphemes()
    |> Enum.chunk_every(3)
    |> Enum.join(",")
    |> String.reverse()
  end

  def format_number(_), do: "0"

  @doc """
  Format datetime for display.
  """
  def format_datetime(nil), do: "Not set"

  def format_datetime(dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M UTC")
  end
end
