defmodule NotifyGate.Activity do
  @moduledoc """
  The Activity domain for tracking system and user activities.
  """
  use Ash.Domain

  resources do
    resource NotifyGate.Activity.ActivityLog
  end
end
