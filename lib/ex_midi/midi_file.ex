defmodule ExMidi.MidiFile do
  @moduledoc """
  Standard MIDI File (SMF) reader and writer.

  Supports Format 0, 1, and 2 MIDI files with full meta message support.

  ## Data structures

  - File: `{:midi_file, type, division, tracks}`
  - Track: `{:track, events}`
  - Event: `{name, delta_time, values}` where values is a list or a string

  ## Examples

      iex> midi = ExMidi.MidiFile.read("song.mid")
      iex> for track <- ExMidi.MidiFile.tracks(midi) do
      ...>   for event <- track do
      ...>     IO.inspect(event)
      ...>   end
      ...> end

  Inspired by mido's `MidiFile` with `play/1` support:

      iex> midi = ExMidi.MidiFile.read("song.mid")
      iex> for msg <- ExMidi.MidiFile.play(midi) do
      ...>   IO.inspect(msg)
      ...> end
  """

  import Bitwise

  @status_nibble_off 0x8
  @status_nibble_on 0x9
  @status_nibble_poly_press 0xA
  @status_nibble_controller 0xB
  @status_nibble_program_change 0xC
  @status_nibble_channel_pressure 0xD
  @status_nibble_pitch_bend 0xE

  @status_sysex 0xF0
  @status_meta_event 0xFF

  @meta_seq_num 0x00
  @meta_text 0x01
  @meta_copyright 0x02
  @meta_seq_name 0x03
  @meta_instrument 0x04
  @meta_lyric 0x05
  @meta_marker 0x06
  @meta_cue 0x07
  @meta_midi_chan_prefix 0x20
  @meta_track_end 0x2F
  @meta_set_tempo 0x51
  @meta_smpte 0x54
  @meta_time_sig 0x58
  @meta_key_sig 0x59
  @meta_sequencer_specific 0x7F

  @doc "Read a MIDI file from the given path."
  def read(path) do
    case File.open(path, [:read, :binary, :raw]) do
      {:ok, f} ->
        file_pos = look_for_chunk(f, 0, "MThd")
        {:ok, header_bin} = :file.pread(f, file_pos, 10)
        <<_::32, format::16, num_tracks::16, division::16>> = header_bin
        tracks = read_tracks(f, num_tracks, file_pos + 10, [])
        :file.close(f)
        {:midi_file, format, division, tracks}

      error ->
        {path, error}
    end
  end

  @doc "Write a MIDI file to the given path."
  def write({:midi_file, format, division, tracks}, path) do
    num_tracks = length(tracks)
    header_bin = header_io_list(format, division, num_tracks)
    track_bins = Enum.map(tracks, &track_io_list/1)
    :ok = File.write(path, [header_bin | track_bins])
  end

  @doc "Return the tracks of a MIDI file."
  def tracks({:midi_file, _, _, tracks}), do: tracks

  @doc "Return the format type (0, 1, or 2) of a MIDI file."
  def format({:midi_file, format, _, _}), do: format

  @doc "Return the time division of a MIDI file."
  def division({:midi_file, _, division, _}), do: division

  @doc """
  Iterate through all messages in the file, merging tracks and yielding
  messages with absolute time. Similar to mido's `MidiFile.play()`.

  Yields `{:midi, payload}` tuples.
  """
  def play({:midi_file, _format, _division, tracks}) do
    Stream.resource(
      fn -> init_playback(tracks) end,
      fn state -> play_next(state) end,
      fn _ -> :ok end
    )
  end

  @doc "Return the length of the longest track in ticks."
  def track_length({:midi_file, _, _, tracks}) do
    Enum.map(tracks, fn {:track, events} ->
      Enum.reduce(events, 0, fn {_, dt, _}, acc -> acc + dt end)
    end)
    |> Enum.max(fn -> 0 end)
  end

  # ── Playback ────────────────────────────────────────────

  defp init_playback(tracks) do
    track_positions =
      Enum.map(tracks, fn {:track, events} ->
        {events, 0, 0}
      end)

    {track_positions, 0, false}
  end

  defp play_next({_track_positions, _abs_time, true}), do: {:halt, nil}

  defp play_next({track_positions, abs_time, false}) do
    # Find the next event across all tracks
    {best_idx, best_dt} =
      track_positions
      |> Enum.with_index()
      |> Enum.map(fn {{events, pos, _}, idx} ->
        case Enum.drop(events, pos) do
          [{dt, _, _} | _] -> {idx, dt}
          [] -> {idx, :infinity}
        end
      end)
      |> Enum.min_by(fn {_, dt} -> dt end, fn -> nil end)

    if best_dt == :infinity do
      {:halt, {track_positions, abs_time, true}}
    else
      {events, pos, _} = Enum.at(track_positions, best_idx)
      {name, dt, values} = Enum.at(events, pos)
      new_abs_time = abs_time + dt

      # Update the track position
      new_track_positions =
        List.replace_at(track_positions, best_idx, {events, pos + 1, new_abs_time})

      msg = build_playback_message(name, dt, values)
      {[msg], {new_track_positions, new_abs_time, false}}
    end
  end

  defp build_playback_message(:on, dt, [chan, note, vel]) do
    {:midi, {:note_on, [channel: chan + 1, pitch: note, velocity: vel, time: dt]}}
  end

  defp build_playback_message(:off, dt, [chan, note, vel]) do
    {:midi, {:note_off, [channel: chan + 1, pitch: note, velocity: vel, time: dt]}}
  end

  defp build_playback_message(:controller, dt, [chan, ctrl, val]) do
    {:midi, {:cc, [channel: chan + 1, control: ctrl, value: val, time: dt]}}
  end

  defp build_playback_message(:program, dt, [chan, prog]) do
    {:midi, {:program_change, [channel: chan + 1, program: prog, time: dt]}}
  end

  defp build_playback_message(:chan_press, dt, [chan, amount]) do
    {:midi, {:aftertouch, [channel: chan + 1, pressure: amount, time: dt]}}
  end

  defp build_playback_message(:poly_press, dt, [chan, note, amount]) do
    {:midi, {:poly_aftertouch, [channel: chan + 1, pitch: note, pressure: amount, time: dt]}}
  end

  defp build_playback_message(:pitch_bend, dt, [chan, value]) do
    {:midi, {:pitch_bend, [channel: chan + 1, value: value, time: dt]}}
  end

  defp build_playback_message(:tempo, dt, [mpq]) do
    {:midi, {:tempo_bpm, mpq, time: dt}}
  end

  defp build_playback_message(name, dt, values) do
    {:midi, {name, values ++ [time: dt]}}
  end

  # ── Private: Reading ────────────────────────────────────

  defp look_for_chunk(f, file_pos, cookie) do
    case :file.pread(f, file_pos, byte_size(cookie)) do
      {:ok, ^cookie} -> file_pos + byte_size(cookie)
      {:ok, _} -> look_for_chunk(f, file_pos + 1, cookie)
    end
  end

  defp read_tracks(_f, 0, _file_pos, tracks), do: Enum.reverse(tracks)

  defp read_tracks(f, num_tracks, file_pos, tracks) do
    [track, next_pos] = read_track(f, file_pos)
    read_tracks(f, num_tracks - 1, next_pos, [track | tracks])
  end

  defp read_track(f, file_pos) do
    track_start = look_for_chunk(f, file_pos, "MTrk")
    {:ok, <<bytes_to_read::32>>} = :file.pread(f, track_start, 4)

    Process.put(:status, 0)
    Process.put(:chan, -1)

    events = event_list(f, track_start + 4, bytes_to_read, [])
    [{:track, events}, track_start + 4 + bytes_to_read]
  end

  defp event_list(_f, _file_pos, 0, events), do: Enum.reverse(events)

  defp event_list(f, file_pos, bytes_to_read, events) do
    {:ok, var_len_bin} = :file.pread(f, file_pos, 4)
    [delta_time, var_len_bytes_used] = read_var_len(var_len_bin)
    {:ok, <<b0, b1, b2>>} = :file.pread(f, file_pos + var_len_bytes_used, 3)

    {event, event_bytes_read} =
      read_event(f, file_pos + var_len_bytes_used, delta_time, b0, b1, b2)

    bytes_read = var_len_bytes_used + event_bytes_read
    event_list(f, file_pos + bytes_read, bytes_to_read - bytes_read, [event | events])
  end

  # Note off (status byte 0x8n)
  defp read_event(_f, _file_pos, dt, status, note, vel)
       when Bitwise.bsr(status, 4) == @status_nibble_off do
    chan = Bitwise.band(status, 0xF)
    Process.put(:status, @status_nibble_off)
    Process.put(:chan, chan)
    {{:off, dt, [chan, note, vel]}, 3}
  end

  # Note on (status byte 0x9n)
  defp read_event(_f, _file_pos, dt, status, note, vel)
       when Bitwise.bsr(status, 4) == @status_nibble_on do
    chan = Bitwise.band(status, 0xF)
    Process.put(:status, @status_nibble_on)
    Process.put(:chan, chan)

    if vel == 0 do
      {{:off, dt, [chan, note, 64]}, 3}
    else
      {{:on, dt, [chan, note, vel]}, 3}
    end
  end

  # Poly pressure (status byte 0xAn)
  defp read_event(_f, _file_pos, dt, status, note, amount)
       when Bitwise.bsr(status, 4) == @status_nibble_poly_press do
    chan = Bitwise.band(status, 0xF)
    Process.put(:status, @status_nibble_poly_press)
    Process.put(:chan, chan)
    {{:poly_press, dt, [chan, note, amount]}, 3}
  end

  # Controller (status byte 0xBn)
  defp read_event(_f, _file_pos, dt, status, controller, value)
       when Bitwise.bsr(status, 4) == @status_nibble_controller do
    chan = Bitwise.band(status, 0xF)
    Process.put(:status, @status_nibble_controller)
    Process.put(:chan, chan)
    {{:controller, dt, [chan, controller, value]}, 3}
  end

  # Program change (status byte 0xCn)
  defp read_event(_f, _file_pos, dt, status, program, _extra)
       when Bitwise.bsr(status, 4) == @status_nibble_program_change do
    chan = Bitwise.band(status, 0xF)
    Process.put(:status, @status_nibble_program_change)
    Process.put(:chan, chan)
    {{:program, dt, [chan, program]}, 2}
  end

  # Channel pressure (status byte 0xDn)
  defp read_event(_f, _file_pos, dt, status, amount, _extra)
       when Bitwise.bsr(status, 4) == @status_nibble_channel_pressure do
    chan = Bitwise.band(status, 0xF)
    Process.put(:status, @status_nibble_channel_pressure)
    Process.put(:chan, chan)
    {{:chan_press, dt, [chan, amount]}, 2}
  end

  # Pitch bend (status byte 0xEn)
  defp read_event(_f, _file_pos, dt, status, lsb_byte, msb_byte)
       when Bitwise.bsr(status, 4) == @status_nibble_pitch_bend do
    chan = Bitwise.band(status, 0xF)
    Process.put(:status, @status_nibble_pitch_bend)
    Process.put(:chan, chan)
    lsb = Bitwise.band(lsb_byte, 0x7F)
    msb = Bitwise.band(msb_byte, 0x7F)
    value = (msb <<< 7) + lsb
    {{:pitch_bend, dt, [chan, value]}, 3}
  end

  # Meta events (status byte 0xFF)
  defp read_event(f, file_pos, dt, @status_meta_event, type, _len_indicator) do
    Process.put(:status, @status_meta_event)
    Process.put(:chan, 0)

    {:ok, len_bin} = :file.pread(f, file_pos + 2, 4)
    [length, len_bytes_used] = read_var_len(len_bin)
    length_before_data = len_bytes_used + 2
    {:ok, data} = pread_bytes(f, file_pos + length_before_data, length)
    total_length = length_before_data + length

    event =
      case type do
        @meta_seq_num ->
          {:seq_num, dt, [data]}

        @meta_text ->
          {:text, dt, :binary.bin_to_list(data)}

        @meta_copyright ->
          {:copyright, dt, :binary.bin_to_list(data)}

        @meta_seq_name ->
          {:seq_name, dt, :binary.bin_to_list(data)}

        @meta_instrument ->
          {:instrument, dt, :binary.bin_to_list(data)}

        @meta_lyric ->
          {:lyric, dt, :binary.bin_to_list(data)}

        @meta_marker ->
          {:marker, dt, :binary.bin_to_list(data)}

        @meta_cue ->
          {:cue, dt, :binary.bin_to_list(data)}

        @meta_midi_chan_prefix ->
          {:midi_chan_prefix, dt, [data]}

        @meta_set_tempo ->
          <<b0, b1, b2>> = data
          {:tempo, dt, [(b0 <<< 16) + (b1 <<< 8) + b2]}

        @meta_smpte ->
          {:smpte, dt, [data]}

        @meta_time_sig ->
          {:time_signature, dt, [data]}

        @meta_key_sig ->
          {:key_signature, dt, [data]}

        @meta_sequencer_specific ->
          {:sequencer_specific, dt, [data]}

        @meta_track_end ->
          {:track_end, dt, []}

        _ ->
          {:unknown_meta, dt, [type, data]}
      end

    {event, total_length}
  end

  # SysEx (status byte 0xF0)
  defp read_event(f, file_pos, dt, @status_sysex, _b1, _b2) do
    Process.put(:status, @status_sysex)
    Process.put(:chan, 0)

    {:ok, len_bin} = :file.pread(f, file_pos + 1, 4)
    [length, len_bytes_used] = read_var_len(len_bin)
    {:ok, data} = pread_bytes(f, file_pos + len_bytes_used, length)
    {{:sysex, dt, [data]}, len_bytes_used + length}
  end

  # Running status (data byte < 0x80)
  defp read_event(f, file_pos, dt, b0, b1, _b2) when b0 < 128 do
    status = Process.get(:status)
    chan = Process.get(:chan)
    status_byte = <<status::4, chan::4>>
    <<sb::8>> = status_byte
    {event, num_bytes} = read_event(f, file_pos, dt, sb, b0, b1)
    {event, num_bytes - 1}
  end

  # Unknown
  defp read_event(_f, _file_pos, dt, unknown, _b1, _b2) do
    Process.put(:status, 0)
    Process.put(:chan, 0)
    {{:unknown_status, dt, [unknown]}, 3}
  end

  defp pread_bytes(_f, _file_pos, 0), do: {:ok, <<>>}
  defp pread_bytes(f, file_pos, length), do: :file.pread(f, file_pos, length)

  defp read_var_len(<<0::1, b0::7, _::24>>), do: [b0, 1]
  defp read_var_len(<<0::1, b0::7>>), do: [b0, 1]
  defp read_var_len(<<1::1, b0::7, 0::1, b1::7, _::16>>), do: [(b0 <<< 7) + b1, 2]

  defp read_var_len(<<1::1, b0::7, 1::1, b1::7, 0::1, b2::7, _::8>>),
    do: [(b0 <<< 14) + (b1 <<< 7) + b2, 3]

  defp read_var_len(<<1::1, b0::7, 1::1, b1::7, 1::1, b2::7, 0::1, b3::7>>) do
    [(b0 <<< 21) + (b1 <<< 14) + (b2 <<< 7) + b3, 4]
  end

  defp read_var_len(<<1::1, b0::7, 1::1, b1::7, 1::1, b2::7, 1::1, b3::7>>) do
    [(b0 <<< 21) + (b1 <<< 14) + (b2 <<< 7) + b3, 4]
  end

  # ── Private: Writing ────────────────────────────────────

  defp header_io_list(format, division, num_tracks) do
    [
      "MThd",
      <<0, 0, 0, 6>>,
      <<format::16>>,
      <<num_tracks::16>>,
      <<division::16>>
    ]
  end

  defp track_io_list({:track, events}) do
    Process.put(:status, 0)
    Process.put(:chan, 0)

    event_bin = Enum.map(events, &event_io_list/1)
    chunk_size = io_list_size(event_bin)

    [
      "MTrk",
      <<Bitwise.bsr(chunk_size, 24) &&& 255, Bitwise.bsr(chunk_size, 16) &&& 255,
        Bitwise.bsr(chunk_size, 8) &&& 255, chunk_size &&& 255>>,
      event_bin
    ]
  end

  defp io_list_size(list) do
    list
    |> List.flatten()
    |> Enum.reduce(0, fn
      e, acc when is_binary(e) -> acc + byte_size(e)
      _, acc -> acc + 1
    end)
  end

  defp event_io_list({:off, dt, [chan, note, vel]}) do
    running_status = Process.get(:status)
    running_chan = Process.get(:chan)

    {status_byte, out_vel} =
      if running_chan == chan and
           (running_status == @status_nibble_off or
              (running_status == @status_nibble_on and vel == 64)) do
        {[], 0}
      else
        Process.put(:status, @status_nibble_off)
        Process.put(:chan, chan)
        {<<(@status_nibble_off <<< 4) + chan>>, vel}
      end

    [var_len(dt), status_byte, note, out_vel]
  end

  defp event_io_list({:on, dt, [chan, note, vel]}) do
    [var_len(dt), running_status(@status_nibble_on, chan), note, vel]
  end

  defp event_io_list({:poly_press, dt, [chan, note, amount]}) do
    [var_len(dt), running_status(@status_nibble_poly_press, chan), note, amount]
  end

  defp event_io_list({:controller, dt, [chan, controller, value]}) do
    [var_len(dt), running_status(@status_nibble_controller, chan), controller, value]
  end

  defp event_io_list({:program, dt, [chan, program]}) do
    [var_len(dt), running_status(@status_nibble_program_change, chan), program]
  end

  defp event_io_list({:chan_press, dt, [chan, amount]}) do
    [var_len(dt), running_status(@status_nibble_channel_pressure, chan), amount]
  end

  defp event_io_list({:pitch_bend, dt, [chan, value]}) do
    lsb = Bitwise.band(value, 0x7F)
    msb = Bitwise.bsr(value, 7) &&& 0x7F
    [var_len(dt), running_status(@status_nibble_pitch_bend, chan), <<0::1, lsb::7, 0::1, msb::7>>]
  end

  defp event_io_list({:track_end, dt, _values}) do
    Process.put(:status, @status_meta_event)
    [var_len(dt), @status_meta_event, @meta_track_end, 0]
  end

  defp event_io_list({:track_end, dt}) do
    Process.put(:status, @status_meta_event)
    [var_len(dt), @status_meta_event, @meta_track_end, 0]
  end

  defp event_io_list({:seq_num, dt, [data]}), do: meta_io_list(dt, @meta_seq_num, data)
  defp event_io_list({:text, dt, data}), do: meta_io_list(dt, @meta_text, data)
  defp event_io_list({:copyright, dt, data}), do: meta_io_list(dt, @meta_copyright, data)

  defp event_io_list({:seq_name, dt, data}) do
    Process.put(:status, @status_meta_event)
    meta_io_list(dt, @meta_seq_name, data)
  end

  defp event_io_list({:instrument, dt, data}), do: meta_io_list(dt, @meta_instrument, data)
  defp event_io_list({:lyric, dt, data}), do: meta_io_list(dt, @meta_lyric, data)
  defp event_io_list({:marker, dt, data}), do: meta_io_list(dt, @meta_marker, data)
  defp event_io_list({:cue, dt, data}), do: meta_io_list(dt, @meta_cue, data)

  defp event_io_list({:midi_chan_prefix, dt, [data]}),
    do: meta_io_list(dt, @meta_midi_chan_prefix, data)

  defp event_io_list({:tempo, dt, [data]}) do
    Process.put(:status, @status_meta_event)

    [
      var_len(dt),
      @status_meta_event,
      @meta_set_tempo,
      var_len(3),
      <<Bitwise.bsr(data, 16) &&& 255, Bitwise.bsr(data, 8) &&& 255, data &&& 255>>
    ]
  end

  defp event_io_list({:smpte, dt, [data]}), do: meta_io_list(dt, @meta_smpte, data)
  defp event_io_list({:time_signature, dt, [data]}), do: meta_io_list(dt, @meta_time_sig, data)
  defp event_io_list({:key_signature, dt, [data]}), do: meta_io_list(dt, @meta_key_sig, data)

  defp event_io_list({:sequencer_specific, dt, [data]}),
    do: meta_io_list(dt, @meta_sequencer_specific, data)

  defp event_io_list({:unknown_meta, dt, [type, data]}), do: meta_io_list(dt, type, data)

  defp meta_io_list(dt, type, data) when is_binary(data) do
    Process.put(:status, @status_meta_event)
    [var_len(dt), @status_meta_event, type, var_len(byte_size(data)), data]
  end

  defp meta_io_list(dt, type, data) do
    Process.put(:status, @status_meta_event)
    [var_len(dt), @status_meta_event, type, var_len(length(data)), data]
  end

  defp running_status(high_nibble, chan) do
    running_status = Process.get(:status)
    running_chan = Process.get(:chan)

    if running_status == high_nibble and running_chan == chan do
      []
    else
      Process.put(:status, high_nibble)
      Process.put(:chan, chan)
      <<(high_nibble <<< 4) + chan>>
    end
  end

  defp var_len(i) when i < 128, do: <<0::1, i::7>>
  defp var_len(i) when i < 16384, do: <<1::1, Bitwise.bsr(i, 7)::7, 0::1, i::7>>

  defp var_len(i) when i < 2_097_152 do
    <<1::1, Bitwise.bsr(i, 14)::7, 1::1, Bitwise.bsr(i, 7)::7, 0::1, i::7>>
  end

  defp var_len(i) when i < 268_435_456 do
    <<1::1, Bitwise.bsr(i, 21)::7, 1::1, Bitwise.bsr(i, 14)::7, 1::1, Bitwise.bsr(i, 7)::7, 0::1,
      i::7>>
  end

  defp var_len(i) do
    raise "Value #{i} is too big for a variable length number"
  end
end
