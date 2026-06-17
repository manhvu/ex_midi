defmodule ExMidi.MidiSyx do
  import Bitwise

  @moduledoc """
  Read and write SYX (System Exclusive) file format.

  Handles both binary and plain text (hex) formats.
  """

  @midi :midi

  @doc "Read sysex messages from a SYX file."
  def read_file(path) do
    case File.read(path) do
      {:ok, data} ->
        if byte_size(data) == 0 do
          []
        else
          parser = ExMidi.MidiParser.new()

          parser =
            if binary_part(data, 0, 1) == <<0xF0>> do
              # Binary format
              ExMidi.MidiParser.feed_bytes(parser, :binary.bin_to_list(data))
            else
              # Text format — parse hex
              text = to_string(data)
              hex_string = String.replace(text, ~r/\s/, "")
              bytes =
                for <<h::binary-size(2) <- hex_string>> do
                  {val, _} = Integer.parse(h, 16)
                  val
                end
              ExMidi.MidiParser.feed_bytes(parser, bytes)
            end

          {messages, _} = ExMidi.MidiParser.flush(parser)
          for {@midi, {:sys_ex, _}} = msg <- messages, do: msg
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "Write sysex messages to a SYX file."
  def write_file(path, messages, opts \\ []) do
    plaintext = Keyword.get(opts, :plaintext, false)
    sysex_msgs = for {@midi, {:sys_ex, data}} <- messages, do: data

    if plaintext do
      content =
        Enum.map_join(sysex_msgs, "\n", fn data ->
          data |> Enum.map_join(" ", &String.pad_leading("#{&1}", 2, "0"))
        end)

      File.write(path, content <> "\n")
    else
      content = Enum.map(sysex_msgs, fn data -> Enum.reduce(data, <<>>, fn b, acc -> acc <> <<(b &&& 0x7F)>> end) end)
      File.write(path, content)
    end
  end
end
