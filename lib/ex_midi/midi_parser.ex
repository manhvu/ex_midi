defmodule ExMidi.MidiParser do
  @moduledoc false
  import Bitwise
  defstruct status: 0, bytes: [], len: 0, messages: []
  @so 0x8
  @sn 0x9
  @sp 0xA
  @sc 0xB
  @spg 0xC
  @sch 0xD
  @spb 0xE
  @ss 0xF0
  @sm 0xFF
  @rt [0xF8, 0xFA, 0xFB, 0xFC, 0xFE]
  @ls %{@so => 3, @sn => 3, @sp => 3, @sc => 3, @spg => 2, @sch => 2, @spb => 3}

  def new, do: %__MODULE__{}

  def feed_byte(p, b) when b in 0..255 do
    if b in @rt, do: %{p | messages: p.messages ++ [rr(b)]}, else: fd(p, b)
  end

  def feed_bytes(p, bs), do: Enum.reduce(bs, p, &feed_byte(&2, &1))
  def parse(%{messages: [m | r]} = p), do: {m, %{p | messages: r}}
  def parse(_), do: nil
  def flush(%{messages: ms} = p), do: {Enum.reverse(ms), %{p | messages: []}}
  def pending(%{messages: ms}), do: length(ms)

  defp fd(%{status: @sm} = p, b) do
    bs = p.bytes ++ [b]

    case mlen(bs) do
      :pending ->
        %{p | bytes: bs}

      l when length(bs) >= l ->
        %{p | status: 0, bytes: [], len: 0, messages: p.messages ++ [dm(bs)]}

      _ ->
        %{p | bytes: bs}
    end
  end

  defp fd(%{status: @ss} = p, b) do
    if b == 0xF7,
      do: %{
        p
        | status: 0,
          bytes: [],
          len: 0,
          messages: p.messages ++ [{:midi, {:sys_ex, p.bytes ++ [0xF7]}}]
      },
      else: %{p | bytes: p.bytes ++ [b]}
  end

  defp fd(%{len: l} = p, b) when l > 0 do
    bs = p.bytes ++ [b]

    if length(bs) == l do
      sb = hd(p.bytes)
      msg = bm(sb, bs)
      fl = if l == 3, do: 3, else: if(l == 2, do: 2, else: 0)

      if fl > 0,
        do: %{p | bytes: [sb], len: fl, messages: p.messages ++ [msg]},
        else: %{p | status: 0, bytes: [], len: 0, messages: p.messages ++ [msg]}
    else
      %{p | bytes: bs}
    end
  end

  defp fd(p, b) when b >= 128 do
    cond do
      b == 0xFF ->
        %{p | status: @sm, bytes: [b], len: :meta}

      b >= 0x80 and b < 0xF0 ->
        h = bsr(b, 4)
        l = Map.get(@ls, h, 0)

        if l > 0,
          do: %{p | status: h, bytes: [b], len: l},
          else: %{p | status: 0, bytes: [], len: 0}

      b == @ss ->
        %{p | status: @ss, bytes: [b], len: :infinity}

      true ->
        %{p | status: 0, bytes: [], len: 0}
    end
  end

  defp fd(p, _), do: p

  defp mlen(b) when length(b) < 3, do: :pending
  defp mlen([0xFF, _, l | _]), do: 3 + l

  defp bm(sb, bs) do
    h = bsr(sb, 4)
    c = Bitwise.band(sb, 0xF)
    d = :binary.list_to_bin(Enum.drop(bs, 1))

    case h do
      @so ->
        <<n, v>> = d
        {:midi, {:note_off, [channel: c + 1, pitch: n, velocity: v]}}

      @sn ->
        <<n, v>> = d

        if v == 0,
          do: {:midi, {:note_off, [channel: c + 1, pitch: n, velocity: 64]}},
          else: {:midi, {:note_on, [channel: c + 1, pitch: n, velocity: v]}}

      @sp ->
        <<n, a>> = d
        {:midi, {:poly_aftertouch, [channel: c + 1, pitch: n, pressure: a]}}

      @sc ->
        <<c2, v>> = d
        {:midi, {:cc, [channel: c + 1, control: c2, value: v]}}

      @spg ->
        <<p>> = d
        {:midi, {:program_change, [channel: c + 1, program: p]}}

      @sch ->
        <<a>> = d
        {:midi, {:aftertouch, [channel: c + 1, pressure: a]}}

      @spb ->
        <<l, m>> = d
        {:midi, {:pitch_bend, [channel: c + 1, value: (m <<< 7) + l]}}

      _ ->
        {:midi, {:unknown, bs}}
    end
  end

  defp rr(0xF8), do: {:midi, {:realtime, :clock}}
  defp rr(0xFA), do: {:midi, {:realtime, :start}}
  defp rr(0xFB), do: {:midi, {:realtime, :continue}}
  defp rr(0xFC), do: {:midi, {:realtime, :stop}}
  defp rr(0xFE), do: {:midi, {:realtime, :active_sensing}}

  defp dm(bs) do
    <<0xFF, t, l>> = :binary.list_to_bin(Enum.take(bs, 3))
    d = :binary.list_to_bin(Enum.take(Enum.drop(bs, 3), l))

    case t do
      0x00 ->
        {:midi, {:sequence_number, d}}

      0x01 ->
        {:midi, {:text, :binary.bin_to_list(d)}}

      0x02 ->
        {:midi, {:copyright, :binary.bin_to_list(d)}}

      0x03 ->
        {:midi, {:track_sequence_name, :binary.bin_to_list(d)}}

      0x04 ->
        {:midi, {:instrument, :binary.bin_to_list(d)}}

      0x05 ->
        {:midi, {:lyric, :binary.bin_to_list(d)}}

      0x06 ->
        {:midi, {:marker, :binary.bin_to_list(d)}}

      0x07 ->
        {:midi, {:cuepoint, :binary.bin_to_list(d)}}

      0x20 ->
        {:midi, {:midi_chan_prefix, d}}

      0x2F ->
        {:midi, {:track_end, []}}

      0x51 ->
        <<b0, b1, b2>> = d
        {:midi, {:tempo_bpm, (b0 <<< 16) + (b1 <<< 8) + b2}}

      0x54 ->
        {:midi, {:smpte, d}}

      0x58 ->
        {:midi, {:time_sig, d}}

      0x59 ->
        {:midi, {:keysig, d}}

      0x7F ->
        {:midi, {:sequencer_data, d}}

      _ ->
        {:midi, {:unknown_meta, [t, d]}}
    end
  end
end
