defmodule WebVTT do
  @moduledoc """
  A spec-compliant WebVTT parser and generator.

  `parse/1` turns a WebVTT string into a `%WebVTT{}` document: an optional
  header and an ordered list of blocks (`WebVTT.Cue`, `WebVTT.Note`,
  `WebVTT.Style`, and `WebVTT.Region`). `encode/1` turns a document back into a
  conformant WebVTT string.
  """

  alias WebVTT.{Cue, Encoder, Note, Parser, Region, Style}

  @type block :: Cue.t() | Note.t() | Style.t() | Region.t()

  @type t :: %__MODULE__{header: binary | nil, blocks: [block]}

  defstruct header: nil, blocks: []

  @doc """
  Parses a WebVTT string into a `%WebVTT{}` document.

  Returns `{:error, :missing_signature}` if the input does not start with a valid
  WEBVTT signature line. Otherwise parsing is lenient: malformed cues and
  settings are skipped rather than failing the whole document.
  """
  @spec parse(binary) :: {:ok, t} | {:error, :missing_signature}
  defdelegate parse(binary), to: Parser

  @doc """
  Parses a WebVTT string, returning the document or raising on error.
  """
  @spec parse!(binary) :: t
  def parse!(binary) do
    case parse(binary) do
      {:ok, document} -> document
      {:error, reason} -> raise ArgumentError, "invalid WebVTT: #{reason}"
    end
  end

  @doc """
  Encodes a `%WebVTT{}` document into a conformant WebVTT string.
  """
  @spec encode(t) :: binary
  defdelegate encode(document), to: Encoder

  @doc """
  Encodes a `%WebVTT{}` document into iodata.
  """
  @spec to_iodata(t) :: iodata
  defdelegate to_iodata(document), to: Encoder
end
