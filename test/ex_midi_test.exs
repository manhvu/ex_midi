defmodule ExMidiTest do
  use ExUnit.Case
  doctest ExMidi

  describe "version" do
    test "returns version string" do
      assert is_binary(ExMidi.version())
    end

    test "returns versions list" do
      versions = ExMidi.versions()
      assert is_list(versions)
      assert {:ex_midi, _} = List.keyfind(versions, :ex_midi, 0)
    end
  end
end
