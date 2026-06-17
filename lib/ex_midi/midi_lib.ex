defmodule ExMidi.MidiLib do
  @moduledoc """
  Library version information.
  """

  @version "0.1.0"

  @doc "Returns the current library version."
  def version, do: @version

  @doc "Returns all version information."
  def versions do
    [
      {:ex_midi, @version},
      {:erlang, :erlang.system_info(:otp_release) |> to_string()},
      {:elixir, System.version()}
    ]
  end
end
