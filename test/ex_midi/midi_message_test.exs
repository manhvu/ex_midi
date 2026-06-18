defmodule ExMidiMessageTest do
  use ExUnit.Case

  alias ExMidi.MidiMessage

  describe "new/2" do
    test "creates note_on with correct fields" do
      msg = MidiMessage.new(:note_on, channel: 1, note: 60, velocity: 100)
      assert msg.type == :note_on
      assert msg.channel == 0
      assert msg.note == 60
      assert msg.velocity == 100
    end

    test "stores channel as 0-based internally" do
      msg = MidiMessage.new(:note_on, channel: 5, note: 60, velocity: 100)
      assert msg.channel == 4
    end

    test "defaults" do
      msg = MidiMessage.new(:note_on)
      assert msg.channel == 0
      assert msg.note == 0
      assert msg.velocity == 64
      assert msg.time == 0
    end

    test "creates cc message" do
      msg = MidiMessage.new(:cc, channel: 1, control: 7, value: 100)
      assert msg.type == :cc
      assert msg.control == 7
      assert msg.value == 100
    end

    test "raises for unknown type" do
      assert_raise ArgumentError, fn ->
        MidiMessage.new(:unknown_type)
      end
    end
  end

  describe "to_bytes/1" do
    test "encodes note_on" do
      msg = MidiMessage.new(:note_on, channel: 1, note: 60, velocity: 100)
      assert MidiMessage.to_bytes(msg) == <<144, 60, 100>>
    end

    test "encodes note_off" do
      msg = MidiMessage.new(:note_off, channel: 1, note: 60, velocity: 64)
      assert MidiMessage.to_bytes(msg) == <<128, 60, 64>>
    end

    test "encodes cc" do
      msg = MidiMessage.new(:cc, channel: 1, control: 7, value: 100)
      assert MidiMessage.to_bytes(msg) == <<176, 7, 100>>
    end

    test "encodes program_change" do
      msg = MidiMessage.new(:program_change, channel: 1, program: 5)
      assert MidiMessage.to_bytes(msg) == <<192, 5>>
    end

    test "encodes pitch_bend" do
      msg = MidiMessage.new(:pitch_bend, channel: 1, pitch: 0)
      assert MidiMessage.to_bytes(msg) == <<224, 0, 64>>
    end

    test "encodes sysex" do
      msg = MidiMessage.new(:sysex, data: [0x41, 0x10])
      assert MidiMessage.to_bytes(msg) == <<0xF0, 0x41, 0x10, 0xF7>>
    end

    test "encodes realtime" do
      assert MidiMessage.to_bytes(MidiMessage.new(:clock)) == <<0xF8>>
      assert MidiMessage.to_bytes(MidiMessage.new(:rt_start)) == <<0xFA>>
      assert MidiMessage.to_bytes(MidiMessage.new(:continue)) == <<0xFB>>
      assert MidiMessage.to_bytes(MidiMessage.new(:rt_stop)) == <<0xFC>>
      assert MidiMessage.to_bytes(MidiMessage.new(:active_sensing)) == <<0xFE>>
      assert MidiMessage.to_bytes(MidiMessage.new(:rt_reset)) == <<0xFF>>
    end
  end

  describe "to_hex/1" do
    test "encodes note_on to hex" do
      msg = MidiMessage.new(:note_on, channel: 1, note: 60, velocity: 100)
      assert MidiMessage.to_hex(msg) == "90 3C 64"
    end
  end

  describe "to_string/1" do
    test "formats note_on with channel" do
      msg = MidiMessage.new(:note_on, channel: 2, note: 60, velocity: 100)
      str = MidiMessage.to_string(msg)
      assert str =~ "note_on"
      assert str =~ "channel=2"
    end
  end

  describe "to_map/1" do
    test "returns map" do
      msg = MidiMessage.new(:note_on, channel: 1, note: 60, velocity: 100)
      map = MidiMessage.to_map(msg)
      assert map.type == :note_on
      assert map.channel == 0
      assert map.note == 60
    end
  end

  describe "from_bytes/2" do
    test "parses note_on" do
      msg = MidiMessage.from_bytes(<<144, 60, 100>>)
      assert msg.type == :note_on
      assert msg.channel == 0
    end

    test "parses note_off" do
      msg = MidiMessage.from_bytes(<<128, 60, 64>>)
      assert msg.type == :note_off
    end

    test "raises for invalid bytes" do
      assert_raise ArgumentError, fn ->
        MidiMessage.from_bytes(<<1, 2, 3, 4>>)
      end
    end
  end

  describe "from_hex/2" do
    test "parses hex string" do
      msg = MidiMessage.from_hex("90 3C 64")
      assert msg.type == :note_on
    end
  end

  describe "copy/2" do
    test "copies with channel override" do
      msg = MidiMessage.new(:note_on, channel: 1, note: 60, velocity: 100)
      msg2 = MidiMessage.copy(msg, channel: 2)
      assert msg2.channel == 1
      assert msg2.note == 60
    end

    test "copies with note override" do
      msg = MidiMessage.new(:note_on, channel: 1, note: 60, velocity: 100)
      msg2 = MidiMessage.copy(msg, note: 64)
      assert msg2.note == 64
      assert msg2.channel == 0
    end
  end

  describe "is_cc/2" do
    test "returns true for cc" do
      msg = MidiMessage.new(:cc, control: 7, value: 100)
      assert MidiMessage.is_cc(msg, nil)
      assert MidiMessage.is_cc(msg, 7)
      refute MidiMessage.is_cc(msg, 8)
    end

    test "returns false for non-cc" do
      msg = MidiMessage.new(:note_on, note: 60, velocity: 100)
      refute MidiMessage.is_cc(msg, nil)
    end
  end

  describe "is_realtime/1" do
    test "returns true for realtime" do
      assert MidiMessage.is_realtime(MidiMessage.new(:clock))
      assert MidiMessage.is_realtime(MidiMessage.new(:rt_start))
    end

    test "returns false for non-realtime" do
      refute MidiMessage.is_realtime(MidiMessage.new(:note_on, note: 60, velocity: 100))
    end
  end
end
