defmodule ExMidiSyxTest do
  use ExUnit.Case, async: false

  alias ExMidi.MidiSyx

  test "write/read binary syx file roundtrip" do
    path = Path.join(System.tmp_dir!(), "ex_midi_syx_test_#{System.unique_integer([:positive])}.syx")

    try do
      messages = [
        {:midi, {:sys_ex, [0xF0, 0x41, 0x10, 0x42, 0xF7]}},
        {:midi, {:sys_ex, [0xF0, 0x41, 0x10, 0x43, 0xF7]}}
      ]

      assert :ok = MidiSyx.write_file(path, messages)
      result = MidiSyx.read_file(path)
      assert length(result) == 2
    after
      File.rm(path)
    end
  end

  test "write/read plaintext syx file roundtrip" do
    path = Path.join(System.tmp_dir!(), "ex_midi_syx_test_#{System.unique_integer([:positive])}.syx")

    try do
      messages = [
        {:midi, {:sys_ex, [0xF0, 0x41, 0x10, 0xF7]}}
      ]

      assert :ok = MidiSyx.write_file(path, messages, plaintext: true)
      result = MidiSyx.read_file(path)
      assert length(result) == 1
    after
      File.rm(path)
    end
  end

  test "read empty file returns empty list" do
    path = Path.join(System.tmp_dir!(), "ex_midi_syx_test_#{System.unique_integer([:positive])}.syx")

    try do
      File.write!(path, "")
      assert [] = MidiSyx.read_file(path)
    after
      File.rm(path)
    end
  end
end
