defmodule WebVTT.Percentage do
  @moduledoc false

  # A WebVTT percentage: one or more digits, an optional fractional part, and a
  # value in the range 0..100. Stored as a number (integer when whole).

  @doc """
  Parses the numeric part of a percentage (without the trailing `%`).
  """
  @spec parse(binary) :: {:ok, number} | :error
  def parse(string) do
    cond do
      Regex.match?(~r/^\d+$/, string) -> in_range(String.to_integer(string))
      Regex.match?(~r/^\d+\.\d+$/, string) -> in_range(String.to_float(string))
      true -> :error
    end
  end

  @doc """
  Parses a percentage token that must end in `%`.
  """
  @spec parse_token(binary) :: {:ok, number} | :error
  def parse_token(token) do
    if String.ends_with?(token, "%") do
      token |> String.trim_trailing("%") |> parse()
    else
      :error
    end
  end

  @doc """
  Formats a percentage number, omitting an unnecessary fractional part.
  """
  @spec format(number) :: binary
  def format(n) when is_integer(n), do: Integer.to_string(n)

  def format(n) when is_float(n) do
    if n == trunc(n) do
      Integer.to_string(trunc(n))
    else
      n |> Float.to_string() |> String.trim_trailing("0") |> String.trim_trailing(".")
    end
  end

  defp in_range(value) when value >= 0 and value <= 100, do: {:ok, value}
  defp in_range(_value), do: :error
end
