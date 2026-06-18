defmodule WebVTT.Timestamp do
  @moduledoc """
  Parsing and formatting of WebVTT timestamps.

  Timestamps are represented as a non-negative integer count of milliseconds.

  Parsing implements the WebVTT "collect a WebVTT timestamp" algorithm, which
  accepts both the short form `mm:ss.ttt` and the long form `hh:mm:ss.ttt`.
  Formatting always emits the canonical long form with at least two hour digits.
  """

  @ms_per_hour 3_600_000
  @ms_per_minute 60_000
  @ms_per_second 1_000

  @doc """
  Parses a WebVTT timestamp string into integer milliseconds.

  The entire string must be a valid timestamp; leading or trailing characters
  are an error.

      iex> WebVTT.Timestamp.parse("00:00:01.000")
      {:ok, 1000}

      iex> WebVTT.Timestamp.parse("01:02.500")
      {:ok, 62500}

      iex> WebVTT.Timestamp.parse("00:60.000")
      {:error, :invalid_timestamp}
  """
  @spec parse(binary) :: {:ok, non_neg_integer} | {:error, :invalid_timestamp}
  def parse(input) when is_binary(input) do
    case collect(input) do
      {:ok, ms, ""} -> {:ok, ms}
      _ -> {:error, :invalid_timestamp}
    end
  end

  @doc """
  Collects a timestamp from the front of `input`, returning the parsed
  milliseconds and the unconsumed remainder.

  Used by the timing-line and cue-text parsers, which need to keep scanning
  after the timestamp. Returns `:error` if the front of `input` is not a valid
  timestamp.
  """
  @spec collect(binary) :: {:ok, non_neg_integer, binary} | :error
  def collect(input) when is_binary(input) do
    case take_digits(input) do
      {"", _rest} ->
        :error

      {first, rest} ->
        v1 = String.to_integer(first)
        most_sig = if byte_size(first) != 2 or v1 > 59, do: :hours, else: :minutes
        collect_rest(most_sig, v1, rest)
    end
  end

  defp collect_rest(most_sig, v1, rest) do
    with {:ok, rest1} <- expect(rest, ?:),
         {:ok, v2, rest2} <- take_exact(rest1, 2),
         {:ok, hours, minutes, seconds, rest3} <- collect_seconds(most_sig, v1, v2, rest2),
         {:ok, rest4} <- expect(rest3, ?.),
         {:ok, frac, rest5} <- take_exact(rest4, 3),
         true <- minutes <= 59 and seconds <= 59 do
      ms = hours * @ms_per_hour + minutes * @ms_per_minute + seconds * @ms_per_second + frac
      {:ok, ms, rest5}
    else
      _ -> :error
    end
  end

  # Hours mode: a third (seconds) group is required.
  defp collect_seconds(:hours, v1, v2, rest) do
    with {:ok, rest1} <- expect(rest, ?:),
         {:ok, v3, rest2} <- take_exact(rest1, 2) do
      {:ok, v1, v2, v3, rest2}
    end
  end

  # Minutes mode: if another colon follows it is actually long form (v1 is
  # hours); otherwise it is short form and the groups shift down a unit.
  defp collect_seconds(:minutes, v1, v2, <<?:, _::binary>> = rest) do
    with {:ok, rest1} <- expect(rest, ?:),
         {:ok, v3, rest2} <- take_exact(rest1, 2) do
      {:ok, v1, v2, v3, rest2}
    end
  end

  defp collect_seconds(:minutes, v1, v2, rest) do
    {:ok, 0, v1, v2, rest}
  end

  defp expect(<<c, rest::binary>>, c), do: {:ok, rest}
  defp expect(_input, _c), do: :error

  defp take_exact(input, n) do
    case take_digits(input) do
      {digits, rest} when byte_size(digits) == n -> {:ok, String.to_integer(digits), rest}
      _ -> :error
    end
  end

  defp take_digits(input), do: take_digits(input, "")

  defp take_digits(<<c, rest::binary>>, acc) when c >= ?0 and c <= ?9,
    do: take_digits(rest, <<acc::binary, c>>)

  defp take_digits(rest, acc), do: {acc, rest}

  @doc """
  Formats integer milliseconds as a canonical WebVTT timestamp.

  Always emits the long form `hh:mm:ss.ttt` with at least two hour digits.

      iex> WebVTT.Timestamp.format(62_500)
      "00:01:02.500"

      iex> WebVTT.Timestamp.format(360_000_000)
      "100:00:00.000"
  """
  @spec format(non_neg_integer) :: binary
  def format(ms) when is_integer(ms) and ms >= 0 do
    hours = div(ms, @ms_per_hour)
    minutes = ms |> rem(@ms_per_hour) |> div(@ms_per_minute)
    seconds = ms |> rem(@ms_per_minute) |> div(@ms_per_second)
    frac = rem(ms, @ms_per_second)

    "#{pad(hours, 2)}:#{pad(minutes, 2)}:#{pad(seconds, 2)}.#{pad(frac, 3)}"
  end

  defp pad(value, width) do
    value |> Integer.to_string() |> String.pad_leading(width, "0")
  end
end
