defmodule WebVTT.Parser do
  @moduledoc false

  # File-level parsing: input normalization, signature validation, splitting the
  # body into blocks, and classifying/assembling each block into a struct.
  #
  # Follows the lenient WebVTT parsing algorithm (spec section 6.1): once a valid
  # signature is seen, parsing does not fail; malformed blocks are skipped.

  alias WebVTT.{Cue, CueText, Note, Region, Style, TimingLine}

  @bom "﻿"
  @replacement "�"

  @doc """
  Applies the WebVTT input normalization: strip a leading BOM, replace NUL with
  U+FFFD, and collapse CRLF and lone CR line endings to LF.
  """
  @spec normalize(binary) :: binary
  def normalize(input) when is_binary(input) do
    input
    |> strip_bom()
    |> String.replace("\0", @replacement)
    |> String.replace("\r\n", "\n")
    |> String.replace("\r", "\n")
  end

  defp strip_bom(@bom <> rest), do: rest
  defp strip_bom(input), do: input

  @doc """
  Normalizes input, validates the WEBVTT signature, and splits the body into
  blocks.

  Returns `{:ok, %{header: header, blocks: blocks}}` where `header` is the
  optional same-line signature text (or `nil`) and `blocks` is a list of blocks,
  each a non-empty list of lines. Returns `{:error, :missing_signature}` when the
  signature line is absent or malformed.
  """
  @spec split(binary) ::
          {:ok, %{header: binary | nil, blocks: [[binary]]}} | {:error, :missing_signature}
  def split(input) when is_binary(input) do
    [signature | rest_lines] = input |> normalize() |> String.split("\n")

    case parse_signature(signature) do
      {:ok, header} -> {:ok, %{header: header, blocks: split_blocks(rest_lines)}}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Parses a WebVTT string into a `%WebVTT{}` document.
  """
  @spec parse(binary) :: {:ok, WebVTT.t()} | {:error, :missing_signature}
  def parse(input) when is_binary(input) do
    case split(input) do
      {:ok, %{header: header, blocks: blocks}} ->
        {built, _seen_cue?} = Enum.reduce(blocks, {[], false}, &classify/2)
        {:ok, %WebVTT{header: header, blocks: Enum.reverse(built)}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp classify(lines, {acc, seen_cue?}) do
    cond do
      note?(lines) ->
        {[build_note(lines) | acc], seen_cue?}

      not seen_cue? and keyword?(lines, "STYLE") ->
        {[build_style(lines) | acc], seen_cue?}

      not seen_cue? and keyword?(lines, "REGION") ->
        {[build_region(lines) | acc], seen_cue?}

      arrow?(lines) ->
        case build_cue(lines) do
          {:ok, cue} -> {[cue | acc], true}
          :error -> {acc, true}
        end

      true ->
        {acc, seen_cue?}
    end
  end

  defp note?([first | _]), do: first == "NOTE" or String.starts_with?(first, ["NOTE ", "NOTE\t"])

  defp keyword?([first | _], keyword), do: String.trim_trailing(first) == keyword

  defp arrow?(lines), do: Enum.any?(lines, &String.contains?(&1, "-->"))

  defp build_note([first | rest]) do
    head =
      case first do
        "NOTE" -> ""
        "NOTE " <> text -> text
        "NOTE\t" <> text -> text
        other -> other
      end

    text =
      case {head, rest} do
        {"", []} -> ""
        {"", lines} -> Enum.join(lines, "\n")
        {head, []} -> head
        {head, lines} -> Enum.join([head | lines], "\n")
      end

    %Note{text: text}
  end

  defp build_style([_keyword | css_lines]), do: %Style{css: Enum.join(css_lines, "\n")}

  defp build_region([_keyword | settings_lines]),
    do: Region.parse(Enum.join(settings_lines, "\n"))

  defp build_cue(lines) do
    {id, timing_line, payload_lines} = split_cue(lines)

    case timing_line && TimingLine.parse(timing_line) do
      {:ok, %{start_time: start_time, end_time: end_time, settings: settings}} ->
        payload = Enum.join(payload_lines, "\n")

        {:ok,
         %Cue{
           id: id,
           start_time: start_time,
           end_time: end_time,
           settings: settings,
           payload: payload,
           tree: CueText.parse(payload)
         }}

      _ ->
        :error
    end
  end

  defp split_cue([first | rest]) do
    cond do
      String.contains?(first, "-->") -> {nil, first, rest}
      rest != [] and String.contains?(hd(rest), "-->") -> {first, hd(rest), tl(rest)}
      true -> {nil, nil, []}
    end
  end

  defp parse_signature("WEBVTT"), do: {:ok, nil}

  defp parse_signature("WEBVTT" <> <<sep, rest::binary>>) when sep in [?\s, ?\t] do
    {:ok, if(rest == "", do: nil, else: rest)}
  end

  defp parse_signature(_line), do: {:error, :missing_signature}

  # Group consecutive non-empty lines into blocks; runs of empty lines are
  # separators. A whitespace-only line is non-empty and stays within its block.
  defp split_blocks(lines) do
    lines
    |> Enum.chunk_by(&(&1 == ""))
    |> Enum.reject(fn [line | _] -> line == "" end)
  end
end
