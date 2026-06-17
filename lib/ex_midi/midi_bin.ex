defmodule ExMidi.MidiBin do
  @moduledoc """
  Binary encode and decode of MIDI messages.

  Converts between `{:midi, payload}` message terms and their binary wire format.
  """

  import Bitwise
  @midi :midi
  @mlsb_mask 127

  # ── DECODE ──────────────────────────────────────────────

  @doc "Decode a binary MIDI message into a `{:midi, payload}` tuple."
  def decode(<<1::1, 0b000::3, channel::4, 0::1, pitch::7, 0::1, velocity::7>>) do
    {@midi, {:note_off, [channel: channel + 1, pitch: pitch, velocity: velocity]}}
  end

  def decode(<<1::1, 0b001::3, channel::4, 0::1, pitch::7, 0::1, velocity::7>>) do
    {@midi, {:note_on, [channel: channel + 1, pitch: pitch, velocity: velocity]}}
  end

  def decode(<<1::1, 0b010::3, channel::4, 0::1, pitch::7, 0::1, pressure::7>>) do
    {@midi, {:poly_aftertouch, [channel: channel + 1, pitch: pitch, pressure: pressure]}}
  end

  def decode(<<1::1, 0b100::3, channel::4, 0::1, program::7>>) do
    {@midi, {:program_change, [channel: channel + 1, program: program]}}
  end

  def decode(<<1::1, 0b101::3, channel::4, 0::1, pressure::7>>) do
    {@midi, {:aftertouch, [channel: channel + 1, pressure: pressure]}}
  end

  def decode(<<1::1, 0b110::3, channel::4, 0::1, lsb::7, 0::1, msb::7>>) do
    {@midi, {:pitch_bend, [channel: channel + 1, value: (msb <<< 7) + lsb]}}
  end

  # Channel Mode Messages

  def decode(<<1::1, 0b011::3, channel::4, 0::1, 120::7, 0::1, 0::7>>) do
    {@midi, {:mode, [channel: channel + 1, control: :all_sound_off]}}
  end

  def decode(<<1::1, 0b011::3, channel::4, 0::1, 121::7, 0::1, 0::7>>) do
    {@midi, {:mode, [channel: channel + 1, control: :reset_all]}}
  end

  def decode(<<1::1, 0b011::3, channel::4, 0::1, 122::7, 0::1, 0::7>>) do
    {@midi, {:mode, [channel: channel + 1, control: :local_control_off]}}
  end

  def decode(<<1::1, 0b011::3, channel::4, 0::1, 122::7, 0::1, 127::7>>) do
    {@midi, {:mode, [channel: channel + 1, control: :local_control_on]}}
  end

  def decode(<<1::1, 0b011::3, channel::4, 0::1, 123::7, 0::1, 0::7>>) do
    {@midi, {:mode, [channel: channel + 1, control: :all_notes_off]}}
  end

  def decode(<<1::1, 0b011::3, channel::4, 0::1, 124::7, 0::1, 0::7>>) do
    {@midi, {:mode, [channel: channel + 1, control: :omni_mode_off]}}
  end

  def decode(<<1::1, 0b011::3, channel::4, 0::1, 125::7, 0::1, 0::7>>) do
    {@midi, {:mode, [channel: channel + 1, control: :omni_mode_on]}}
  end

  def decode(<<1::1, 0b011::3, channel::4, 0::1, 127::7, 0::1, 0::7>>) do
    {@midi, {:mode, [channel: channel + 1, control: :poly_mode_on]}}
  end

  # Control Change (catch-all)

  def decode(<<1::1, 0b011::3, channel::4, 0::1, control::7, 0::1, value::7>>) do
    {@midi, {:cc, [channel: channel + 1, control: control, value: value]}}
  end

  # System Common Messages

  def decode(<<1::1, 0b111::3, 0b001::4, 0::1, message_type::3, value::4>>) do
    {@midi, {:time_code_quarter_frame, message_type, value}}
  end

  def decode(<<1::1, 0b111::3, 0b010::4, 0::1, lsb::7, 0::1, msb::7>>) do
    {@midi, {:song_position_pointer, (msb <<< 7) + lsb}}
  end

  def decode(<<1::1, 0b111::3, 0b011::4, 0::1, value::7>>) do
    {@midi, {:song_select, value}}
  end

  def decode(<<1::1, 0b111::3, 0b110::4>>) do
    {@midi, :tune_request}
  end

  def decode(<<1::1, 0b111::3, 0b111::4>>) do
    {@midi, :end_of_sys_ex}
  end

  # Real-Time Messages

  def decode(<<248::8>>), do: {@midi, {:realtime, :clock}}
  def decode(<<250::8>>), do: {@midi, {:realtime, :start}}
  def decode(<<251::8>>), do: {@midi, {:realtime, :continue}}
  def decode(<<252::8>>), do: {@midi, {:realtime, :stop}}
  def decode(<<254::8>>), do: {@midi, {:realtime, :active_sensing}}
  def decode(<<255::8>>), do: {@midi, {:realtime, :reset}}

  # System Exclusive

  def decode(<<1::1, 0b111::3, 0b000::4, 0::1, data::7>>) do
    {@midi, {:sys_ex, data}}
  end

  # Batch (list of binaries)

  def decode(bin_list) when is_list(bin_list) do
    decode_batch(bin_list, [])
  end

  # Fallback — error tuple passthrough

  def decode({:error, _} = err), do: err

  def decode(bin), do: {:unknown, bin}

  # ── ENCODE ──────────────────────────────────────────────

  @doc "Encode a `{:midi, payload}` tuple into binary."
  def encode({@midi, {:aftertouch, [channel: ch, pressure: p]}}) do
    <<1::1, 0b101::3, ch - 1::4, 0::1, p::7>>
  end

  def encode({@midi, {:aftertouch, pressure}}) do
    encode({@midi, {:aftertouch, [channel: 1, pressure: pressure]}})
  end

  def encode({@midi, {:note_off, [channel: ch, pitch: p, velocity: v]}}) do
    <<1::1, 0b000::3, ch - 1::4, 0::1, p::7, 0::1, v::7>>
  end

  def encode({@midi, {:note_off, [pitch: p, velocity: v]}}) do
    encode({@midi, {:note_off, [channel: 1, pitch: p, velocity: v]}})
  end

  def encode({@midi, {:note_off, pitch}}) do
    encode({@midi, {:note_off, [pitch: pitch, velocity: 64]}})
  end

  def encode({@midi, {:note_on, [channel: ch, pitch: p, velocity: v]}}) do
    <<1::1, 0b001::3, ch - 1::4, 0::1, p::7, 0::1, v::7>>
  end

  def encode({@midi, {:note_on, [pitch: p, velocity: v]}}) do
    encode({@midi, {:note_on, [channel: 1, pitch: p, velocity: v]}})
  end

  def encode({@midi, {:pitch_bend, [channel: ch, msb: msb, lsb: lsb]}}) do
    <<1::1, 0b110::3, ch - 1::4, 0::1, lsb::7, 0::1, msb::7>>
  end

  def encode({@midi, {:pitch_bend, [channel: ch, value: value]}}) do
    msb = (value &&& @mlsb_mask <<< 7) >>> 7
    lsb = value &&& @mlsb_mask
    encode({@midi, {:pitch_bend, [channel: ch, msb: msb, lsb: lsb]}})
  end

  def encode({@midi, {:pitch_bend, value}}) do
    encode({@midi, {:pitch_bend, [channel: 1, value: value]}})
  end

  def encode({@midi, {:poly_aftertouch, [channel: ch, pitch: p, pressure: pr]}}) do
    <<1::1, 0b010::3, ch - 1::4, 0::1, p::7, 0::1, pr::7>>
  end

  def encode({@midi, {:poly_aftertouch, [pitch: p, pressure: pr]}}) do
    encode({@midi, {:poly_aftertouch, [channel: 1, pitch: p, pressure: pr]}})
  end

  def encode({@midi, {:program_change, [channel: ch, program: prog]}}) do
    <<1::1, 0b100::3, ch - 1::4, 0::1, prog::7>>
  end

  def encode({@midi, {:program_change, [program: prog]}}) do
    encode({@midi, {:program_change, [channel: 1, program: prog]}})
  end

  def encode({@midi, {:program_change, program}}) do
    encode({@midi, {:program_change, [program: program]}})
  end

  # Channel Mode Messages

  def encode({@midi, {:mode, [channel: ch, control: :all_sound_off]}}) do
    <<1::1, 0b011::3, ch - 1::4, 0::1, 120::7, 0::1, 0::7>>
  end

  def encode({@midi, :all_sound_off}) do
    encode({@midi, {:mode, [channel: 1, control: :all_sound_off]}})
  end

  def encode({@midi, {:mode, [channel: ch, control: :reset_all]}}) do
    <<1::1, 0b011::3, ch - 1::4, 0::1, 121::7, 0::1, 0::7>>
  end

  def encode({@midi, :reset_all}) do
    encode({@midi, {:mode, [channel: 1, control: :reset_all]}})
  end

  def encode({@midi, {:mode, [channel: ch, control: :local_control_off]}}) do
    <<1::1, 0b011::3, ch - 1::4, 0::1, 122::7, 0::1, 0::7>>
  end

  def encode({@midi, :local_control_off}) do
    encode({@midi, {:mode, [channel: 1, control: :local_control_off]}})
  end

  def encode({@midi, {:mode, [channel: ch, control: :local_control_on]}}) do
    <<1::1, 0b011::3, ch - 1::4, 0::1, 122::7, 0::1, 127::7>>
  end

  def encode({@midi, :local_control_on}) do
    encode({@midi, {:mode, [channel: 1, control: :local_control_on]}})
  end

  def encode({@midi, {:mode, [channel: ch, control: :all_notes_off]}}) do
    <<1::1, 0b011::3, ch - 1::4, 0::1, 123::7, 0::1, 0::7>>
  end

  def encode({@midi, :all_notes_off}) do
    encode({@midi, {:mode, [channel: 1, control: :all_notes_off]}})
  end

  def encode({@midi, {:mode, [channel: ch, control: :omni_mode_off]}}) do
    <<1::1, 0b011::3, ch - 1::4, 0::1, 124::7, 0::1, 0::7>>
  end

  def encode({@midi, :omni_mode_off}) do
    encode({@midi, {:mode, [channel: 1, control: :omni_mode_off]}})
  end

  def encode({@midi, {:mode, [channel: ch, control: :omni_mode_on]}}) do
    <<1::1, 0b011::3, ch - 1::4, 0::1, 125::7, 0::1, 0::7>>
  end

  def encode({@midi, :omni_mode_on}) do
    encode({@midi, {:mode, [channel: 1, control: :omni_mode_on]}})
  end

  def encode({@midi, {:mode, [channel: _ch, control: :mono_mode_on]}}) do
    {:error, "not implemented"}
  end

  def encode({@midi, :mono_mode_on}) do
    encode({@midi, {:mode, [channel: 1, control: :mono_mode_on]}})
  end

  def encode({@midi, {:mode, [channel: ch, control: :poly_mode_on]}}) do
    <<1::1, 0b011::3, ch - 1::4, 0::1, 127::7, 0::1, 0::7>>
  end

  def encode({@midi, :poly_mode_on}) do
    encode({@midi, {:mode, [channel: 1, control: :poly_mode_on]}})
  end

  # Control Change

  def encode({@midi, {:cc, [channel: ch, control: ctrl, value: val]}}) do
    <<1::1, 0b011::3, ch - 1::4, 0::1, ctrl::7, 0::1, val::7>>
  end

  def encode({@midi, {:cc, [control: ctrl, value: val]}}) do
    encode({@midi, {:cc, [channel: 1, control: ctrl, value: val]}})
  end

  # System Common Messages

  def encode({@midi, {:time_code_quarter_frame, message_type, value}}) do
    <<1::1, 0b111::3, 0b001::4, 0::1, message_type::3, value::4>>
  end

  def encode({@midi, {:song_position_pointer, [msb: msb, lsb: lsb]}}) do
    <<1::1, 0b111::3, 0b010::4, 0::1, lsb::7, 0::1, msb::7>>
  end

  def encode({@midi, {:song_position_pointer, value}}) do
    msb = (value &&& @mlsb_mask <<< 7) >>> 7
    lsb = value &&& @mlsb_mask
    encode({@midi, {:song_position_pointer, [msb: msb, lsb: lsb]}})
  end

  def encode({@midi, {:song_select, value}}) do
    <<1::1, 0b111::3, 0b011::4, 0::1, value::7>>
  end

  def encode({@midi, :tune_request}) do
    <<1::1, 0b111::3, 0b110::4>>
  end

  def encode({@midi, :end_of_sys_ex}) do
    <<1::1, 0b111::3, 0b111::4>>
  end

  # Real-Time Messages

  def encode({@midi, {:realtime, :active_sensing}}), do: <<254::8>>
  def encode({@midi, {:realtime, :clock}}), do: <<248::8>>
  def encode({@midi, {:realtime, :continue}}), do: <<251::8>>
  def encode({@midi, {:realtime, :reset}}), do: <<255::8>>
  def encode({@midi, {:realtime, :start}}), do: <<250::8>>
  def encode({@midi, {:realtime, :stop}}), do: <<252::8>>

  # System Exclusive

  def encode({@midi, {:sys_ex, data}}) do
    <<1::1, 0b111::3, 0b000::4, 0::1, data::7>>
  end

  # Batch

  def encode({@midi, {:batch, batch}}) do
    encode_batch(batch, [])
  end

  # Fallback

  def encode({@midi, _}), do: {:error, "unsupported MIDI data"}
  def encode(_), do: {:error, "non-MIDI message"}

  # ── Private ─────────────────────────────────────────────

  defp decode_batch([], acc), do: {@midi, {:batch, acc}}

  defp decode_batch([head | tail], acc) do
    decode_batch(tail, acc ++ [decode(head)])
  end

  defp encode_batch([], acc), do: acc

  defp encode_batch([head | tail], acc) do
    case encode(head) do
      {:error, _} -> acc ++ [:error]
      encoded -> encode_batch(tail, acc ++ [encoded])
    end
  end
end
