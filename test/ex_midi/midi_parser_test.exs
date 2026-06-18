defmodule ExMidi.MidiParserTest do
  use ExUnit.Case

  alias ExMidi.MidiParser

  test "parse note_on" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [144, 60, 100])
    assert MidiParser.pending(parser) == 1

    {msg, parser} = MidiParser.parse(parser)
    assert msg == {:midi, {:note_on, [channel: 1, pitch: 60, velocity: 100]}}
    assert MidiParser.pending(parser) == 0
  end

  test "parse note_off" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [128, 60, 64])
    {msg, _} = MidiParser.parse(parser)
    assert msg == {:midi, {:note_off, [channel: 1, pitch: 60, velocity: 64]}}
  end

  test "parse running status" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [144, 60, 100, 0x50, 90])
    {msg1, parser} = MidiParser.parse(parser)
    assert msg1 == {:midi, {:note_on, [channel: 1, pitch: 60, velocity: 100]}}
    assert MidiParser.pending(parser) == 1
    {msg2, _} = MidiParser.parse(parser)
    assert msg2 == {:midi, {:note_on, [channel: 1, pitch: 80, velocity: 90]}}
  end

  test "parse realtime messages" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [248, 144, 60, 100, 250])
    {msg1, parser} = MidiParser.parse(parser)
    {msg2, parser} = MidiParser.parse(parser)
    {msg3, _} = MidiParser.parse(parser)
    assert msg1 == {:midi, {:realtime, :clock}}
    assert msg2 == {:midi, {:note_on, [channel: 1, pitch: 60, velocity: 100]}}
    assert msg3 == {:midi, {:realtime, :start}}
  end

  test "parse control change" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [176, 7, 100])
    {msg, _} = MidiParser.parse(parser)
    assert msg == {:midi, {:cc, [channel: 1, control: 7, value: 100]}}
  end

  test "parse program change" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [192, 5])
    {msg, _} = MidiParser.parse(parser)
    assert msg == {:midi, {:program_change, [channel: 1, program: 5]}}
  end

  test "parse pitch bend" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [224, 0, 64])
    {msg, _} = MidiParser.parse(parser)
    assert msg == {:midi, {:pitch_bend, [channel: 1, value: 8192]}}
  end

  test "parse meta track end" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [0xFF, 0x2F, 0x00])
    {msg, _} = MidiParser.parse(parser)
    assert msg == {:midi, {:track_end, []}}
  end

  test "parse meta text" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [0xFF, 0x01, 0x05, ?h, ?e, ?l, ?l, ?o])
    {msg, _} = MidiParser.parse(parser)
    assert msg == {:midi, {:text, ~c"hello"}}
  end

  test "parse meta tempo" do
    parser = MidiParser.new()
    # 500000 microseconds per quarter note = 0x07A120
    parser = MidiParser.feed_bytes(parser, [0xFF, 0x51, 0x03, 0x07, 0xA1, 0x20])
    {msg, _} = MidiParser.parse(parser)
    assert msg == {:midi, {:tempo_bpm, 500_000}}
  end

  test "parse sysex" do
    parser = MidiParser.new()

    parser =
      MidiParser.feed_bytes(parser, [
        0xF0,
        0x41,
        0x10,
        0x42,
        0x12,
        0x40,
        0x00,
        0x7F,
        0x00,
        0x41,
        0xF7
      ])

    {msg, _} = MidiParser.parse(parser)

    assert {:midi, {:sys_ex, [0xF0, 0x41, 0x10, 0x42, 0x12, 0x40, 0x00, 0x7F, 0x00, 0x41, 0xF7]}} =
             msg
  end

  test "flush returns all pending messages" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [144, 60, 100, 128, 60, 64])
    {msgs, parser} = MidiParser.flush(parser)
    assert length(msgs) == 2
    assert MidiParser.pending(parser) == 0
  end

  test "byte-by-byte feeding" do
    parser = MidiParser.new()
    parser = MidiParser.feed_byte(parser, 144)
    assert MidiParser.pending(parser) == 0
    parser = MidiParser.feed_byte(parser, 60)
    assert MidiParser.pending(parser) == 0
    parser = MidiParser.feed_byte(parser, 100)
    assert MidiParser.pending(parser) == 1
    {msg, _} = MidiParser.parse(parser)
    assert msg == {:midi, {:note_on, [channel: 1, pitch: 60, velocity: 100]}}
  end

  test "note_on velocity 0 is note_off" do
    parser = MidiParser.new()
    parser = MidiParser.feed_bytes(parser, [144, 60, 0])
    {msg, _} = MidiParser.parse(parser)
    assert msg == {:midi, {:note_off, [channel: 1, pitch: 60, velocity: 64]}}
  end
end
