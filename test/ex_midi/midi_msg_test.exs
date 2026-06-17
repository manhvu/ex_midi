defmodule ExMidi.MidiMsgTest do
  use ExUnit.Case

  alias ExMidi.MidiMsg

  @midi :midi

  test "note_on/2 creates message" do
    assert MidiMsg.note_on(60, 100) == {@midi, {:note_on, [pitch: 60, velocity: 100]}}
  end

  test "note_on/3 creates message with channel" do
    assert MidiMsg.note_on(1, 60, 100) ==
             {@midi, {:note_on, [channel: 1, pitch: 60, velocity: 100]}}
  end

  test "note_off/1 creates message" do
    assert MidiMsg.note_off(60) == {@midi, {:note_off, 60}}
  end

  test "note_off/2 creates message" do
    assert MidiMsg.note_off(60, 64) == {@midi, {:note_off, [pitch: 60, velocity: 64]}}
  end

  test "note_off/3 creates message with channel" do
    assert MidiMsg.note_off(1, 60, 64) ==
             {@midi, {:note_off, [channel: 1, pitch: 60, velocity: 64]}}
  end

  test "cc/2 creates message" do
    assert MidiMsg.cc(7, 100) == {@midi, {:cc, [control: 7, value: 100]}}
  end

  test "cc/3 creates message with channel" do
    assert MidiMsg.cc(1, 7, 100) == {@midi, {:cc, [channel: 1, control: 7, value: 100]}}
  end

  test "program_change/1 creates message" do
    assert MidiMsg.program_change(5) == {@midi, {:program_change, 5}}
  end

  test "program_change/2 creates message with channel" do
    assert MidiMsg.program_change(1, 5) == {@midi, {:program_change, [channel: 1, program: 5]}}
  end

  test "pitch_bend/1 creates message" do
    assert MidiMsg.pitch_bend(8192) == {@midi, {:pitch_bend, 8192}}
  end

  test "pitch_bend/2 creates message with channel" do
    assert MidiMsg.pitch_bend(1, 8192) == {@midi, {:pitch_bend, [channel: 1, value: 8192]}}
  end

  test "pitch_bend/3 creates message with msb/lsb" do
    assert MidiMsg.pitch_bend(1, 64, 0) == {@midi, {:pitch_bend, [channel: 1, msb: 64, lsb: 0]}}
  end

  test "aftertouch/1 creates message" do
    assert MidiMsg.aftertouch(100) == {@midi, {:aftertouch, 100}}
  end

  test "aftertouch/2 creates message with channel" do
    assert MidiMsg.aftertouch(1, 100) == {@midi, {:aftertouch, [channel: 1, pressure: 100]}}
  end

  test "poly_aftertouch/2 creates message" do
    assert MidiMsg.poly_aftertouch(60, 100) ==
             {@midi, {:poly_aftertouch, [pitch: 60, pressure: 100]}}
  end

  test "poly_aftertouch/3 creates message with channel" do
    assert MidiMsg.poly_aftertouch(1, 60, 100) ==
             {@midi, {:poly_aftertouch, [channel: 1, pitch: 60, pressure: 100]}}
  end

  test "real-time messages" do
    assert MidiMsg.rt_clock() == {@midi, {:realtime, :clock}}
    assert MidiMsg.rt_start() == {@midi, {:realtime, :start}}
    assert MidiMsg.rt_stop() == {@midi, {:realtime, :stop}}
    assert MidiMsg.rt_continue() == {@midi, {:realtime, :continue}}
    assert MidiMsg.rt_reset() == {@midi, {:realtime, :reset}}
    assert MidiMsg.rt_tick() == {@midi, {:realtime, :tick}}
  end

  test "meta messages" do
    assert MidiMsg.copyright("2024") == {@midi, {:copyright, "2024"}}
    assert MidiMsg.text("hello") == {@midi, {:text, "hello"}}
    assert MidiMsg.tempo_bpm(120.0) == {@midi, {:tempo_bpm, 120.0}}
    assert MidiMsg.meter(4, 4) == {@midi, {:meter, [numerator: 4, denominator: 4]}}
    assert MidiMsg.track_sequence_name("Track 1") == {@midi, {:track_sequence_name, "Track 1"}}
  end

  test "sys_ex/1 creates message" do
    assert MidiMsg.sys_ex(<<0x7E, 0x7F, 0x09, 0x01>>) ==
             {@midi, {:sys_ex, <<0x7E, 0x7F, 0x09, 0x01>>}}
  end

  test "batch/1 creates batch message" do
    msgs = [MidiMsg.note_on(60, 100), MidiMsg.note_off(60, 0)]
    {@midi, {:batch, metadata}} = MidiMsg.batch(msgs)
    assert Keyword.has_key?(metadata, :id)
    assert Keyword.has_key?(metadata, :messages)
  end
end
