defmodule ExMidi.MidiMsg do
  @moduledoc """
  MIDI message constructors.

  All functions return `{:midi, payload}` tuples that serve as the lingua franca
  for MIDI message representation. These terms can be encoded to binary with
  `ExMidi.MidiBin.encode/1` and decoded from binary with `ExMidi.MidiBin.decode/1`.
  """

  @midi :midi

  # ── Batch ────────────────────────────────────────────────

  @doc "Create a batch message from a list of `{:midi, _}` messages."
  def batch(msgs) do
    batch(msgs, id: :crypto.strong_rand_bytes(16))
  end

  def batch(msgs, metadata) do
    batch_payload = for {@midi, payload} <- msgs, do: payload
    {@midi, {:batch, metadata ++ [messages: batch_payload]}}
  end

  # ── Meta Messages ───────────────────────────────────────

  @doc "Create a copyright meta message."
  def copyright(text), do: {@midi, {:copyright, text}}

  @doc "Create a cue point meta message."
  def cuepoint(text), do: {@midi, {:cuepoint, text}}

  @doc "Create a device port meta message."
  def device(port), do: {@midi, {:device, port}}

  @doc "Create an instrument name meta message."
  def instrument(name), do: {@midi, {:instrument, name}}

  @doc "Create a key signature meta message."
  def keysig(key, is_major, accidental_count, is_flat) do
    {@midi, {:keysig, [key: key, is_major: is_major, num: accidental_count, is_flat: is_flat]}}
  end

  @doc "Create a lyric meta message."
  def lyric(text), do: {@midi, {:lyric, text}}

  @doc "Create a marker meta message."
  def marker(text), do: {@midi, {:marker, text}}

  @doc "Create a time signature meta message (numerator/denominator)."
  def meter(numerator, denominator) do
    {@midi, {:meter, [numerator: numerator, denominator: denominator]}}
  end

  @doc "Create a program meta message."
  def program(text), do: {@midi, {:program, text}}

  @doc "Create a sequence number meta message."
  def sequence_number(n), do: {@midi, {:sequence_number, n}}

  @doc "Create a sequencer-specific data meta message."
  def sequencer_data(bytes) when is_binary(bytes), do: {@midi, {:sequencer_data, bytes}}

  @doc "Create a SMPTE meta message."
  def smpte(hour, minute, second, frame, fractional_frame) do
    {@midi,
     {:smpte,
      [
        hour: hour,
        minute: minute,
        second: second,
        frame: frame,
        fractional_frame: fractional_frame
      ]}}
  end

  @doc "Create a tempo meta message from BPM."
  def tempo_bpm(bpm) when is_number(bpm), do: {@midi, {:tempo_bpm, bpm}}

  @doc "Create a text meta message."
  def text(text), do: {@midi, {:text, text}}

  @doc "Create a time signature meta message."
  def time_sig(numerator, denominator, clocks_per_click, demi_semi_quaver_per_quarter) do
    {@midi,
     {:time_sig,
      [
        numerator: numerator,
        denominator: denominator,
        cpc: clocks_per_click,
        dsqpq: demi_semi_quaver_per_quarter
      ]}}
  end

  @doc "Create a track/sequence name meta message."
  def track_sequence_name(text), do: {@midi, {:track_sequence_name, text}}

  @doc "Create an undefined meta message."
  def undefined(bytes) when is_binary(bytes), do: {@midi, {:undefined, bytes}}

  # ── Channel Voice Messages ──────────────────────────────

  @doc "Create an aftertouch (channel pressure) message."
  def aftertouch(pressure), do: {@midi, {:aftertouch, pressure}}

  def aftertouch(channel, pressure),
    do: {@midi, {:aftertouch, [channel: channel, pressure: pressure]}}

  @doc "Create a note off message."
  def note_off(pitch), do: {@midi, {:note_off, pitch}}
  def note_off(pitch, velocity), do: {@midi, {:note_off, [pitch: pitch, velocity: velocity]}}

  def note_off(channel, pitch, velocity),
    do: {@midi, {:note_off, [channel: channel, pitch: pitch, velocity: velocity]}}

  @doc "Create a note on message."
  def note_on(pitch, velocity), do: {@midi, {:note_on, [pitch: pitch, velocity: velocity]}}

  def note_on(channel, pitch, velocity),
    do: {@midi, {:note_on, [channel: channel, pitch: pitch, velocity: velocity]}}

  @doc "Create a pitch bend message."
  def pitch_bend(value), do: {@midi, {:pitch_bend, value}}
  def pitch_bend(channel, value), do: {@midi, {:pitch_bend, [channel: channel, value: value]}}

  def pitch_bend(channel, msb, lsb),
    do: {@midi, {:pitch_bend, [channel: channel, msb: msb, lsb: lsb]}}

  @doc "Create a polyphonic aftertouch message."
  def poly_aftertouch(pitch, pressure),
    do: {@midi, {:poly_aftertouch, [pitch: pitch, pressure: pressure]}}

  def poly_aftertouch(channel, pitch, pressure),
    do: {@midi, {:poly_aftertouch, [channel: channel, pitch: pitch, pressure: pressure]}}

  # ── Control Change Messages ─────────────────────────────

  @doc "Create a control change (CC) message."
  def cc(control, value), do: {@midi, {:cc, [control: control, value: value]}}

  def cc(channel, control, value),
    do: {@midi, {:cc, [channel: channel, control: control, value: value]}}

  @doc "Create a program change message."
  def program_change(program), do: {@midi, {:program_change, program}}

  def program_change(channel, program),
    do: {@midi, {:program_change, [channel: channel, program: program]}}

  # ── Real-Time Messages ──────────────────────────────────

  @doc "MIDI clock (24 per quarter note)."
  def rt_clock, do: {@midi, {:realtime, :clock}}

  @doc "MIDI continue."
  def rt_continue, do: {@midi, {:realtime, :continue}}

  @doc "MIDI reset."
  def rt_reset, do: {@midi, {:realtime, :reset}}

  @doc "MIDI start."
  def rt_start, do: {@midi, {:realtime, :start}}

  @doc "MIDI stop."
  def rt_stop, do: {@midi, {:realtime, :stop}}

  @doc "MIDI tick."
  def rt_tick, do: {@midi, {:realtime, :tick}}

  # ── System Exclusive ────────────────────────────────────

  @doc "Create a system exclusive message."
  def sys_ex(data) when is_binary(data), do: {@midi, {:sys_ex, data}}
end
