defmodule WebVTT.Region do
  @moduledoc """
  A WebVTT region definition, with all settings defaulted per the spec.

  Parsing accepts a region settings list (the text following the `REGION`
  keyword, which may span multiple lines); encoding emits a full region block,
  omitting any setting at its default.
  """

  alias WebVTT.Percentage

  @type anchor :: {number, number}

  @type t :: %__MODULE__{
          id: binary,
          width: number,
          lines: non_neg_integer,
          region_anchor: anchor,
          viewport_anchor: anchor,
          scroll: :none | :up
        }

  defstruct id: "",
            width: 100,
            lines: 3,
            region_anchor: {0, 100},
            viewport_anchor: {0, 100},
            scroll: :none

  @doc """
  Parses a region settings list into a `%WebVTT.Region{}`.

  Settings may be separated by spaces, tabs, or line terminators; unrecognized
  or malformed settings are skipped, leaving their defaults.
  """
  @spec parse(binary) :: t
  def parse(text) when is_binary(text) do
    text
    |> String.split([" ", "\t", "\n", "\r", "\f"], trim: true)
    |> Enum.reduce(%__MODULE__{}, &apply_token/2)
  end

  defp apply_token(token, region) do
    case String.split(token, ":", parts: 2) do
      [name, value] when name != "" and value != "" -> apply_setting(region, name, value)
      _ -> region
    end
  end

  defp apply_setting(region, "id", value), do: %{region | id: value}
  defp apply_setting(region, "width", value), do: put_percent(region, :width, value)
  defp apply_setting(region, "lines", value), do: put_lines(region, value)
  defp apply_setting(region, "regionanchor", value), do: put_anchor(region, :region_anchor, value)

  defp apply_setting(region, "viewportanchor", value),
    do: put_anchor(region, :viewport_anchor, value)

  defp apply_setting(region, "scroll", "up"), do: %{region | scroll: :up}
  defp apply_setting(region, _name, _value), do: region

  defp put_percent(region, key, value) do
    case Percentage.parse_token(value) do
      {:ok, number} -> Map.put(region, key, number)
      :error -> region
    end
  end

  defp put_lines(region, value) do
    if Regex.match?(~r/^\d+$/, value) do
      %{region | lines: String.to_integer(value)}
    else
      region
    end
  end

  defp put_anchor(region, key, value) do
    with [x, y] <- String.split(value, ",", parts: 2),
         {:ok, xv} <- Percentage.parse_token(x),
         {:ok, yv} <- Percentage.parse_token(y) do
      Map.put(region, key, {xv, yv})
    else
      _ -> region
    end
  end

  @doc """
  Encodes a region into a `REGION` block, omitting settings at their defaults.
  """
  @spec encode(t) :: binary
  def encode(%__MODULE__{} = region) do
    settings =
      [
        encode_id(region.id),
        encode_width(region.width),
        encode_lines(region.lines),
        encode_anchor("regionanchor", region.region_anchor),
        encode_anchor("viewportanchor", region.viewport_anchor),
        encode_scroll(region.scroll)
      ]
      |> Enum.reject(&is_nil/1)
      |> Enum.join(" ")

    "REGION\n" <> settings
  end

  defp encode_id(""), do: nil
  defp encode_id(id), do: "id:" <> id

  defp encode_width(width) when width == 100, do: nil
  defp encode_width(width), do: "width:#{Percentage.format(width)}%"

  defp encode_lines(3), do: nil
  defp encode_lines(lines), do: "lines:#{lines}"

  defp encode_anchor("regionanchor", {0, 100}), do: nil
  defp encode_anchor("viewportanchor", {0, 100}), do: nil

  defp encode_anchor(name, {x, y}),
    do: "#{name}:#{Percentage.format(x)}%,#{Percentage.format(y)}%"

  defp encode_scroll(:none), do: nil
  defp encode_scroll(:up), do: "scroll:up"
end
