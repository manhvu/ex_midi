defmodule ExMidi.MidiParser do
  @moduledoc """
  Streaming MIDI byte stream parser.

  Parses a stream of MIDI bytes and produces `{:midi, payload}` tuples.
  Data can be fed byte-by-byte or in chunks.

  ## Examples

      iex> parser = ExMidi.MidiParser.new()
      iex> parser = ExMidi.MidiParser.feed_bytes(parser, [144, 60, 100])
      iex> ExMidi.MidiParser.parse(parser)
      {{:midi, {:note_on, [channel: 1, pitch: 60, velocity: 100]}}, %ExMidi.MidiParser{}}
  """

  import Bitwise

  @midi :midi

  defstruct status: 0,
            bytes: [],
            len: 0,
            messages: []

  @type t :: %__MODULE__{
          status: non_neg_integer(),
          bytes: list(),
          len: non_neg_integer(),
          messages: list()
        }

  # Status byte constants (high nibble for channel messages)
  @status_off 0x8
  @status_on 0x9
  @status_poly_press 0xA
  @status_controller 0xB
  @status_program_change 0xC
  @status_channel_pressure 0xD
  @status_pitch_bend 0xE
  @status_sysex 0xF0
  @status_meta 0xFF

  @realtime_messages [0xF8, 0xFA, 0xFB, 0xFC, 0xFE]

  @message_lengths %{
    @status_off => 3,
    @status_on => 3,
    @status_poly_press => 3,
    @status_controller => 3,
    @status_program_change => 2,
    @status_channel_pressure => 2,
    @status_pitch_bend => 3
  }

  @doc "Create a new parser."
  @spec new() :: t()
  def new, do: %__MODULE__{}

  @doc "Feed a single byte to the parser."
  @spec feed_byte(t(), 0..255) :: t()
  def feed_byte(parser, byte) when byte in 0..255 do
    if byte >= 128 do
      feed_status_byte(parser, byte)
    else
      feed_data_byte(parser, byte)
    end
  end

  @doc "Feed multiple bytes to the parser."
  @spec feed_bytes(t(), [0..255]) :: t()
  def feed_bytes(parser, bytes) do
    Enum.reduce(bytes, parser, &feed_byte(&2, &1))
  end

  @doc "Parse and return the next message, or nil if none available."
  @spec parse(t()) :: {tuple(), t()} | nil
  def parse(%__MODULE__{messages: [msg | rest]} = parser) do
    {msg, %{parser | messages: rest}}
  end

  def parse(%__MODULE__{messages: []}), do: nil

  @doc "Return all pending messages."
  @spec flush(t()) :: {[tuple()], t()}
  def flush(%__MODULE__{messages: msgs} = parser) do
    {Enum.reverse(msgs), %{parser | messages: []}}
  end

  @doc "Return the number of pending messages."
  @spec pending(t()) :: non_neg_integer()
  def pending(%__MODULE__{messages: msgs}), do: length(msgs)

  # ── Private ─────────────────────────────────────────────

  defp feed_status_byte(parser, status) do
    cond do
      status == 0xF7 ->
        # SysEx end
        if parser.status == @status_sysex do
          bytes = parser.bytes ++ [0xF7]
          msg = {@midi, {:sys_ex, bytes}}
          %{parser | status: 0, bytes: [], len: 0, messages: parser.messages ++ [msg]}
        else
          %{parser | status: 0}
        end

      status in @realtime_messages ->
        # Realtime messages are immediate
        msg = decode_realtime(status)
        %{parser | messages: parser.messages ++ [msg]}

      status == 0xFF ->
        # Meta event start
        %{parser | status: @status_meta, bytes: [0xFF], len: :meta}

      status >= 0x80 and status < 0xF0 ->
        # Channel message
        high = bsr(status, 4)
        len = Map.get(@message_lengths, high, 0)

        if len > 0 do
          %{parser | status: high, bytes: [status], len: len}
        else
          %{parser | status: 0, bytes: [], len: 0}
        end

      status == @status_sysex ->
        %{parser | status: @status_sysex, bytes: [0xF0], len: :infinity}

      true ->
        %{parser | status: 0, bytes: [], len: 0}
    end
  end

  defp feed_data_byte(parser, byte) do
    cond do
      parser.status == @status_meta ->
        handle_meta_data(parser, byte)

      parser.status == @status_sysex ->
        %{parser | bytes: parser.bytes ++ [byte]}

      parser.status > 0 and parser.len != :infinity and parser.len != :meta ->
        bytes = parser.bytes ++ [byte]

        if length(bytes) == parser.len do
          msg = build_message(Enum.at(bytes, 0), bytes)
          %{parser | status: 0, bytes: [], len: 0, messages: parser.messages ++ [msg]}
        else
          %{parser | bytes: bytes}
        end

      true ->
        parser
    end
  end

  defp handle_meta_data(parser, byte) do
    bytes = parser.bytes ++ [byte]
    meta_len = meta_event_length(bytes)

    cond do
      meta_len == :pending ->
        %{parser | bytes: bytes}

      length(bytes) >= meta_len ->
        msg = decode_meta(bytes)
        %{parser | status: 0, bytes: [], len: 0, messages: parser.messages ++ [msg]}

      true ->
        %{parser | bytes: bytes}
    end
  end

  defp meta_event_length(bytes) when length(bytes) < 3, do: :pending
  defp meta_event_length([0xFF, _type, len_byte | _rest]), do: 3 + len_byte

  defp build_message(status_byte, bytes) when is_list(bytes) do
    high = bsr(status_byte, 4)
    chan = Bitwise.band(status_byte, 0xF)
    data = :binary.list_to_bin(Enum.drop(bytes, 1))

    case high do
      @status_off ->
        <<note, vel>> = data
        {@midi, {:note_off, [channel: chan + 1, pitch: note, velocity: vel]}}

      @status_on ->
        <<note, vel>> = data
        if vel == 0 do
          {@midi, {:note_off, [channel: chan + 1, pitch: note, velocity: 64]}}
        else
          {@midi, {:note_on, [channel: chan + 1, pitch: note, velocity: vel]}}
        end

      @status_poly_press ->
        <<note, amount>> = data
        {@midi, {:poly_aftertouch, [channel: chan + 1, pitch: note, pressure: amount]}}

      @status_controller ->
        <<ctrl, val>> = data
        {@midi, {:cc, [channel: chan + 1, control: ctrl, value: val]}}

      @status_program_change ->
        <<prog>> = data
        {@midi, {:program_change, [channel: chan + 1, program: prog]}}

      @status_channel_pressure ->
        <<amount>> = data
        {@midi, {:aftertouch, [channel: chan + 1, pressure: amount]}}

      @status_pitch_bend ->
        <<lsb, msb>> = data
        value = (msb <<< 7) + lsb
        {@midi, {:pitch_bend, [channel: chan + 1, value: value]}}

      _ ->
        {@midi, {:unknown, bytes}}
    end
  end

  defp decode_realtime(0xF8), do: {@midi, {:realtime, :clock}}
  defp decode_realtime(0xFA), do: {@midi, {:realtime, :start}}
  defp decode_realtime(0xFB), do: {@midi, {:realtime, :continue}}
  defp decode_realtime(0xFC), do: {@midi, {:realtime, :stop}}
  defp decode_realtime(0xFE), do: {@midi, {:realtime, :active_sensing}}

  defp decode_meta(bytes) when is_list(bytes) do
    <<0xFF, type, len>> = :binary.list_to_bin(Enum.take(bytes, 3))
    data = :binary.list_to_bin(Enum.drop(bytes, 3) |> Enum.take(len))

    case type do
      0x00 -> {@midi, {:sequence_number, data}}
      0x01 -> {@midi, {:text, :binary.bin_to_list(data)}}
      0x02 -> {@midi, {:copyright, :binary.bin_to_list(data)}}
      0x03 -> {@midi, {:track_sequence_name, :binary.bin_to_list(data)}}
      0x04 -> {@midi, {:instrument, :binary.bin_to_list(data)}}
      0x05 -> {@midi, {:lyric, :binary.bin_to_list(data)}}
      0x06 -> {@midi, {:marker, :binary.bin_to_list(data)}}
      0x07 -> {@midi, {:cuepoint, :binary.bin_to_list(data)}}
      0x20 -> {@midi, {:midi_chan_prefix, data}}
      0x2F -> {@midi, {:track_end, []}}
      0x51 -> <<b0, b1, b2>> = data; {@midi, {:tempo_bpm, (b0 <<< 16) + (b1 <<< 8) + b2}}
      0x54 -> {@midi, {:smpte, data}}
      0x58 -> {@midi, {:time_sig, data}}
      0x59 -> {@midi, {:keysig, data}}
      0x7F -> {@midi, {:sequencer_data, data}}
      _ -> {@midi, {:unknown_meta, [type, data]}}
    end
  end
end
