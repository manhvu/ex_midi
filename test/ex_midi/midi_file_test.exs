defmodule ExMidi.MidiFileTest do
  use ExUnit.Case, async: false

  alias ExMidi.MidiFile

  test "write/read roundtrip" do
    path = Path.join(System.tmp_dir!(), "ex_midi_test_#{System.unique_integer([:positive])}.mid")

    try do
      midi =
        {:midi_file, 1, 480,
         [
           {:track,
            [
              {:on, 0, [0, 60, 100]},
              {:off, 100, [0, 60, 0]},
              {:track_end, 0, []}
            ]},
           {:track,
            [
              {:controller, 0, [0, 7, 100]},
              {:track_end, 0, []}
            ]}
         ]}

      assert :ok = MidiFile.write(midi, path)
      assert {:midi_file, 1, 480, tracks} = MidiFile.read(path)
      assert length(tracks) == 2

      [track1, track2] = tracks
      assert {:track, events1} = track1
      assert Enum.any?(events1, &match?({:on, 0, [0, 60, 100]}, &1))
      assert Enum.any?(events1, &match?({:off, 100, [0, 60, 0]}, &1))
      assert Enum.any?(events1, &match?({:track_end, 0, []}, &1))

      assert {:track, events2} = track2
      assert Enum.any?(events2, &match?({:controller, 0, [0, 7, 100]}, &1))
    after
      File.rm(path)
    end
  end

  test "format 0 write/read" do
    path = Path.join(System.tmp_dir!(), "ex_midi_test_#{System.unique_integer([:positive])}.mid")

    try do
      midi =
        {:midi_file, 0, 96,
         [
           {:track,
            [
              {:on, 0, [0, 60, 100]},
              {:off, 48, [0, 60, 0]},
              {:track_end, 0, []}
            ]}
         ]}

      assert :ok = MidiFile.write(midi, path)
      assert {:midi_file, 0, 96, [_track]} = MidiFile.read(path)
    after
      File.rm(path)
    end
  end

  test "tracks/1 returns tracks" do
    midi =
      {:midi_file, 1, 480, [{:track, [{:track_end, 0, []}]}, {:track, [{:track_end, 0, []}]}]}

    assert length(MidiFile.tracks(midi)) == 2
  end

  test "format/1 returns format" do
    assert MidiFile.format({:midi_file, 2, 480, []}) == 2
  end

  test "division/1 returns division" do
    assert MidiFile.division({:midi_file, 0, 96, []}) == 96
  end

  test "track_length/1 returns longest track length" do
    midi =
      {:midi_file, 1, 480,
       [
         {:track, [{:on, 0, [0, 60, 100]}, {:off, 100, [0, 60, 0]}, {:track_end, 0, []}]},
         {:track, [{:on, 0, [0, 64, 80]}, {:off, 200, [0, 64, 0]}, {:track_end, 0, []}]}
       ]}

    assert MidiFile.track_length(midi) == 200
  end

  test "play/1 yields messages from all tracks" do
    midi =
      {:midi_file, 1, 480,
       [
         {:track, [{:on, 0, [0, 60, 100]}, {:off, 100, [0, 60, 0]}, {:track_end, 0, []}]},
         {:track, [{:controller, 50, [0, 7, 100]}, {:track_end, 0, []}]}
       ]}

    messages = Enum.to_list(MidiFile.play(midi))
    assert length(messages) >= 2

    assert Enum.any?(messages, fn
             {:midi, {:note_on, [channel: 1, pitch: 60, velocity: 100, time: 0]}} -> true
             _ -> false
           end)

    assert Enum.any?(messages, fn
             {:midi, {:cc, [channel: 1, control: 7, value: 100, time: 50]}} -> true
             _ -> false
           end)
  end
end
