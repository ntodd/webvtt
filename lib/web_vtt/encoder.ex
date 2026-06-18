defmodule WebVTT.Encoder do
  @moduledoc false

  # Serializes a `%WebVTT{}` document into a conformant WebVTT string. Cue
  # payloads are rendered from the node tree, settings at their default are
  # omitted, and timestamps use the canonical long form. Blocks are separated by
  # a single blank line and the output ends with a line terminator.

  alias WebVTT.{Cue, CueSettings, CueText, Note, Region, Style, Timestamp}

  @spec encode(WebVTT.t()) :: binary
  def encode(%WebVTT{} = document) do
    document |> to_iodata() |> IO.iodata_to_binary()
  end

  @spec to_iodata(WebVTT.t()) :: iodata
  def to_iodata(%WebVTT{header: header, blocks: blocks}) do
    parts = [["WEBVTT", encode_header(header)] | Enum.map(blocks, &encode_block/1)]
    [Enum.intersperse(parts, "\n\n"), "\n"]
  end

  defp encode_header(nil), do: []
  defp encode_header(header), do: [" ", header]

  defp encode_block(%Cue{} = cue) do
    payload = CueText.encode(cue.tree)
    body = if payload == "", do: encode_timing(cue), else: [encode_timing(cue), "\n", payload]

    if cue.id, do: [cue.id, "\n", body], else: body
  end

  defp encode_block(%Note{text: ""}), do: "NOTE"

  defp encode_block(%Note{text: text}) do
    if String.contains?(text, "\n"), do: ["NOTE\n", text], else: ["NOTE ", text]
  end

  defp encode_block(%Style{css: ""}), do: "STYLE"
  defp encode_block(%Style{css: css}), do: ["STYLE\n", css]

  defp encode_block(%Region{} = region), do: Region.encode(region)

  defp encode_timing(%Cue{} = cue) do
    timing = [Timestamp.format(cue.start_time), " --> ", Timestamp.format(cue.end_time)]

    case CueSettings.encode(cue.settings) do
      "" -> timing
      settings -> [timing, " ", settings]
    end
  end
end
