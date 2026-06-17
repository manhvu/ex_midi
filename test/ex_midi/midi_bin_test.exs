defmodule ExMidi.MidiBinTest do
  use ExUnit.Case

  @midi :midi
  @error :error

  alias ExMidi.{MidiMsg, MidiBin}

  describe "encode/decode round-trip" do
    test "note_on with channel" do
      msg = MidiMsg.note_on(1, 60, 100)
      encoded = MidiBin.encode(msg)
      assert encoded == <<144, 60, 100>>
      assert MidiBin.decode(encoded) == msg
    end

    test "note_off with channel" do
      msg = MidiMsg.note_off(1, 60, 64)
      encoded = MidiBin.encode(msg)
      assert encoded == <<128, 60, 64>>
      assert MidiBin.decode(encoded) == msg
    end

    test "note_on without channel defaults to 1" do
      msg = MidiMsg.note_on(60, 100)
      encoded = MidiBin.encode(msg)
      assert encoded == <<144, 60, 100>>
    end

    test "cc with channel" do
      msg = MidiMsg.cc(1, 7, 100)
      encoded = MidiBin.encode(msg)
      assert encoded == <<176, 7, 100>>
      assert MidiBin.decode(encoded) == msg
    end

    test "program_change with channel" do
      msg = MidiMsg.program_change(1, 5)
      encoded = MidiBin.encode(msg)
      assert encoded == <<192, 5>>
      assert MidiBin.decode(encoded) == msg
    end

    test "pitch_bend with channel and value" do
      msg = MidiMsg.pitch_bend(1, 8192)
      encoded = MidiBin.encode(msg)
      assert MidiBin.decode(encoded) == msg
    end

    test "aftertouch with channel" do
      msg = MidiMsg.aftertouch(1, 100)
      encoded = MidiBin.encode(msg)
      assert MidiBin.decode(encoded) == msg
    end

    test "poly_aftertouch with channel" do
      msg = MidiMsg.poly_aftertouch(1, 60, 100)
      encoded = MidiBin.encode(msg)
      assert MidiBin.decode(encoded) == msg
    end

    test "real-time messages" do
      for {msg, expected} <- [
            {MidiMsg.rt_clock(), <<248>>},
            {MidiMsg.rt_start(), <<250>>},
            {MidiMsg.rt_continue(), <<251>>},
            {MidiMsg.rt_stop(), <<252>>}
          ] do
        encoded = MidiBin.encode(msg)
        assert encoded == expected
        assert MidiBin.decode(encoded) == msg
      end
    end
  end

  describe "encode" do
    test "returns error for non-midi message" do
      assert MidiBin.encode(:foo) == {:error, "non-MIDI message"}
    end

    test "returns error for unsupported midi data" do
      assert MidiBin.encode({@midi, :unknown}) == {:error, "unsupported MIDI data"}
    end
  end

  describe "decode" do
    test "returns unknown for unrecognized binary" do
      assert MidiBin.decode(<<1, 2, 3, 4>>) == {:unknown, <<1, 2, 3, 4>>}
    end

    test "passes through error tuples" do
      assert MidiBin.decode({@error, "oops"}) == {@error, "oops"}
    end
  end
end
