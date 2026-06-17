# ExMidi

> **Note:** This library is under active development and the API may change. Not yet ready for production use.

Batteries-included Elixir MIDI.

`ExMidi` provides a unified API for MIDI message construction, binary encode/decode, and Standard MIDI File read/write.

## Message terms

All MIDI messages are represented as `{:midi, payload}` tuples:

```elixir
{:midi, {:note_on, [channel: 1, pitch: 60, velocity: 100]}}
```

## Usage

```elixir
alias ExMidi.MidiMsg
alias ExMidi.MidiBin

msg = MidiMsg.note_on(1, 60, 100)
encoded = MidiBin.encode(msg)
# <<144, 60, 100>>

decoded = MidiBin.decode(encoded)
# {:midi, {:note_on, [channel: 1, pitch: 60, velocity: 100]}}
```

## Modules

- `ExMidi.MidiMsg` — message constructors
- `ExMidi.MidiBin` — binary encode/decode
- `ExMidi.MidiFile` — Standard MIDI File read/write
- `ExMidi.MidiUtil` — utility functions
- `ExMidi.MidiLib` — version information

## Installation

Add `ex_midi` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:ex_midi, "~> 0.1.0"}
  ]
end
```

## License

Apache-2.0
