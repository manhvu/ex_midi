defmodule ExMidi.MidiUtilTest do
  use ExUnit.Case

  alias ExMidi.MidiUtil

  test "note_names/0 returns 12 note names" do
    names = MidiUtil.note_names()
    assert length(names) == 12
    assert hd(names) == "C"
    assert List.last(names) == "B"
  end

  test "note_length/1 returns correct values" do
    assert MidiUtil.note_length(:whole) == 4.0
    assert MidiUtil.note_length(:half) == 2.0
    assert MidiUtil.note_length(:quarter) == 1.0
    assert MidiUtil.note_length(:eighth) == 0.5
    assert MidiUtil.note_length(:sixteenth) == 0.25
  end

  test "bpm_to_mpq/1 converts correctly" do
    assert MidiUtil.bpm_to_mpq(120) == 500_000.0
    assert MidiUtil.bpm_to_mpq(60) == 1_000_000.0
  end

  test "mpq_to_bpm/1 converts correctly" do
    assert MidiUtil.mpq_to_bpm(500_000) == 120.0
    assert MidiUtil.mpq_to_bpm(1_000_000) == 60.0
  end

  test "note_to_string/1 converts correctly" do
    assert MidiUtil.note_to_string(60) == "C4"
    assert MidiUtil.note_to_string(61) == "C#4"
    assert MidiUtil.note_to_string(69) == "A4"
    assert MidiUtil.note_to_string(72) == "C5"
  end

  test "quantize/2 quantizes track events" do
    track = {:track, [{:on, 100, [0, 60, 100]}, {:off, 105, [0, 60, 0]}, {:track_end, 0, []}]}
    result = MidiUtil.quantize(track, 100)
    assert {:track, _} = result
  end
end
