defmodule WebVTT.TimingLine do
  @moduledoc """
  Parses a cue timing line: `start --> end` followed by optional cue settings.

  NimbleParsec tokenizes the structural pieces (the timestamp runs, the arrow,
  and the settings remainder); timestamp values are validated by
  `WebVTT.Timestamp` and settings by `WebVTT.CueSettings`. Whitespace around the
  arrow is optional, matching the lenient parsing algorithm.
  """

  import NimbleParsec

  alias WebVTT.{CueSettings, Timestamp}

  whitespace = ascii_char([?\s, ?\t])
  timestamp = utf8_string([?0..?9, ?:, ?.], min: 1)

  timing =
    unwrap_and_tag(timestamp, :start)
    |> ignore(repeat(whitespace))
    |> ignore(string("-->"))
    |> ignore(repeat(whitespace))
    |> unwrap_and_tag(timestamp, :end)
    |> ignore(repeat(whitespace))
    |> optional(unwrap_and_tag(utf8_string([not: ?\n], min: 1), :settings))
    |> eos()

  defparsecp(:timing, timing)

  @doc """
  Parses a timing line into
  `{:ok, %{start_time: ms, end_time: ms, settings: settings}}` or
  `{:error, :invalid_timing}`.
  """
  @spec parse(binary) ::
          {:ok,
           %{start_time: non_neg_integer, end_time: non_neg_integer, settings: CueSettings.t()}}
          | {:error, :invalid_timing}
  def parse(line) when is_binary(line) do
    case timing(line) do
      {:ok, parts, "", _context, _position, _offset} -> build(parts)
      _ -> {:error, :invalid_timing}
    end
  end

  defp build(parts) do
    with {:ok, start_ms} <- Timestamp.parse(Keyword.fetch!(parts, :start)),
         {:ok, end_ms} <- Timestamp.parse(Keyword.fetch!(parts, :end)) do
      settings = parts |> Keyword.get(:settings, "") |> CueSettings.parse()
      {:ok, %{start_time: start_ms, end_time: end_ms, settings: settings}}
    else
      _ -> {:error, :invalid_timing}
    end
  end
end
