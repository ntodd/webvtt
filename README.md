# WebVTT

A spec-compliant [WebVTT](https://www.w3.org/TR/webvtt1/) parser and generator
for Elixir. It does two things: turn a WebVTT string into structs, and turn
those structs back into a conformant WebVTT string.

- Parses cues (identifiers, timings, and all cue settings), `STYLE`, `REGION`,
  and `NOTE` blocks, and the full cue-text node tree (`<c>`, `<i>`, `<b>`,
  `<u>`, `<ruby>`/`<rt>`, `<v>`, `<lang>`, timestamp tags, and entities).
- Parsing follows the lenient parsing algorithm (spec section 6.1): a valid
  signature never fails, and malformed cues or settings are skipped rather than
  raising.
- Generation follows the authoring grammar (section 4.1): default settings are
  omitted, special characters are escaped, and timestamps use the canonical
  `hh:mm:ss.ttt` form.
- One runtime dependency ([`nimble_parsec`](https://hex.pm/packages/nimble_parsec)),
  and compiles with zero warnings.

## Installation

Add `:webvtt` to your dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:webvtt, "~> 0.1.0"}
  ]
end
```

## Usage

### Parsing

```elixir
input = """
WEBVTT

00:00:01.000 --> 00:00:04.000 align:start
Hello, <b>world</b>!
"""

{:ok, document} = WebVTT.parse(input)

document
#=> %WebVTT{
#=>   header: nil,
#=>   blocks: [
#=>     %WebVTT.Cue{
#=>       id: nil,
#=>       start_time: 1000,
#=>       end_time: 4000,
#=>       settings: %WebVTT.CueSettings{align: :start},
#=>       payload: "Hello, <b>world</b>!",
#=>       tree: [
#=>         %WebVTT.Node{type: :text, value: "Hello, "},
#=>         %WebVTT.Node{type: :tag, name: :b, children: [
#=>           %WebVTT.Node{type: :text, value: "world"}
#=>         ]},
#=>         %WebVTT.Node{type: :text, value: "!"}
#=>       ]
#=>     }
#=>   ]
#=> }
```

Timestamps are integer milliseconds. `parse!/1` returns the document directly
and raises on a missing signature.

### Generating

```elixir
document = %WebVTT{
  blocks: [
    %WebVTT.Cue{
      start_time: 1000,
      end_time: 4000,
      tree: [%WebVTT.Node{type: :text, value: "Hello, world!"}]
    }
  ]
}

WebVTT.encode(document)
#=> "WEBVTT\n\n00:00:01.000 --> 00:00:04.000\nHello, world!\n"
```

`to_iodata/1` returns iodata if you want to avoid building the final binary.

### Round-tripping

`encode/1` produces normalized output, so re-parsing and re-encoding is stable.
Parsing then encoding cleans up non-canonical input (short timestamps, default
settings, mixed line endings, a leading BOM):

```elixir
"WEBVTT\r\n\r\n00:01.000 --> 00:02.000 align:center\r\nHi\r\n"
|> WebVTT.parse!()
|> WebVTT.encode()
#=> "WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHi\n"
```

## Data model

A `%WebVTT{}` document has an optional `header` and an ordered list of `blocks`.
Each block is one of:

| Struct          | Fields |
| --------------- | ------ |
| `WebVTT.Cue`    | `id`, `start_time`, `end_time` (ms), `settings`, `payload`, `tree` |
| `WebVTT.Note`   | `text` |
| `WebVTT.Style`  | `css` (raw) |
| `WebVTT.Region` | `id`, `width`, `lines`, `region_anchor`, `viewport_anchor`, `scroll` |

Cue settings live in `WebVTT.CueSettings` (each field `nil` when at its default),
and cue text is a tree of `WebVTT.Node` structs.

## Scope and limitations

This library only parses and generates WebVTT. It does not render cues, apply
CSS, convert other subtitle formats, or handle HLS `X-TIMESTAMP-MAP`. CSS inside
`STYLE` blocks is kept as raw text. Character-reference decoding covers the
WebVTT-relevant named entities (`&amp;`, `&lt;`, `&gt;`, `&nbsp;`, `&lrm;`,
`&rlm;`, `&quot;`, `&apos;`) plus numeric references; other HTML named entities
are left literal.

## Development

```sh
mix deps.get
mix test
```

The project compiles with `warnings_as_errors`, so the test run also enforces a
clean build.

## License

MIT. See [LICENSE](LICENSE).
