defmodule NotifyGate.Channels.Sender do
  @moduledoc """
  Behaviour for channel senders.
  """

  @callback send(map()) :: {:ok, map()} | {:error, term()}
end
