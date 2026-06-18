defmodule WebVTT.CueSettings do
  @moduledoc """
  The settings that may follow a cue's end timestamp on the timing line.

  Each field is `nil` when the setting is absent, in which case its WebVTT
  default applies (`line`/`position` auto, `size` 100%, `align` center,
  `vertical` horizontal). Parsing is lenient per the spec: an invalid individual
  setting is skipped, leaving its default, rather than failing the cue.
  """

  alias WebVTT.Percentage

  @type percentage :: number()
  @type line :: {:percent, percentage} | {:line, integer}

  @type t :: %__MODULE__{
          vertical: :rl | :lr | nil,
          line: line | nil,
          line_align: :start | :center | :end | nil,
          position: percentage | nil,
          position_align: :line_left | :center | :line_right | nil,
          size: percentage | nil,
          align: :start | :center | :end | :left | :right | nil,
          region: binary | nil
        }

  defstruct vertical: nil,
            line: nil,
            line_align: nil,
            position: nil,
            position_align: nil,
            size: nil,
            align: nil,
            region: nil

  @doc """
  Parses a cue settings list (the text after the end timestamp) into a struct.

  Always succeeds; unrecognized or malformed settings are skipped.
  """
  @spec parse(binary) :: t
  def parse(input) when is_binary(input) do
    input
    |> String.split([" ", "\t"], trim: true)
    |> Enum.reduce(%__MODULE__{}, &apply_token/2)
    |> finalize()
  end

  defp apply_token(token, settings) do
    case split_setting(token) do
      {:ok, name, value} -> apply_setting(settings, name, value)
      :error -> settings
    end
  end

  # A setting is name:value; a token with no colon, or a colon as the first or
  # last character, is skipped.
  defp split_setting(token) do
    case :binary.match(token, ":") do
      :nomatch ->
        :error

      {0, _len} ->
        :error

      {idx, _len} ->
        if idx == byte_size(token) - 1 do
          :error
        else
          name = binary_part(token, 0, idx)
          value = binary_part(token, idx + 1, byte_size(token) - idx - 1)
          {:ok, name, value}
        end
    end
  end

  defp apply_setting(settings, "vertical", value), do: put_vertical(settings, value)
  defp apply_setting(settings, "line", value), do: put_line(settings, value)
  defp apply_setting(settings, "position", value), do: put_position(settings, value)
  defp apply_setting(settings, "size", value), do: put_size(settings, value)
  defp apply_setting(settings, "align", value), do: put_align(settings, value)
  defp apply_setting(settings, "region", value), do: %{settings | region: value}
  defp apply_setting(settings, _name, _value), do: settings

  defp put_vertical(settings, "rl"), do: %{settings | vertical: :rl}
  defp put_vertical(settings, "lr"), do: %{settings | vertical: :lr}
  defp put_vertical(settings, _value), do: settings

  defp put_line(settings, value) do
    {linepos, align} = split_comma(value)

    with {:ok, line} <- parse_linepos(linepos),
         {:ok, line_align} <- parse_line_align(align) do
      %{settings | line: line, line_align: line_align}
    else
      _ -> settings
    end
  end

  defp parse_linepos(str) do
    if String.ends_with?(str, "%") do
      case Percentage.parse_token(str) do
        {:ok, v} -> {:ok, {:percent, v}}
        :error -> :error
      end
    else
      case signed_integer(str) do
        {:ok, i} -> {:ok, {:line, i}}
        :error -> :error
      end
    end
  end

  defp parse_line_align(nil), do: {:ok, nil}
  defp parse_line_align("start"), do: {:ok, :start}
  defp parse_line_align("center"), do: {:ok, :center}
  defp parse_line_align("end"), do: {:ok, :end}
  defp parse_line_align(_value), do: :error

  defp put_position(settings, value) do
    {colpos, align} = split_comma(value)

    with {:ok, pos} <- Percentage.parse_token(colpos),
         {:ok, pos_align} <- parse_position_align(align) do
      %{settings | position: pos, position_align: pos_align}
    else
      _ -> settings
    end
  end

  defp parse_position_align(nil), do: {:ok, nil}
  defp parse_position_align("line-left"), do: {:ok, :line_left}
  defp parse_position_align("center"), do: {:ok, :center}
  defp parse_position_align("line-right"), do: {:ok, :line_right}
  defp parse_position_align(_value), do: :error

  defp put_size(settings, value) do
    case Percentage.parse_token(value) do
      {:ok, size} -> %{settings | size: size}
      :error -> settings
    end
  end

  defp put_align(settings, "start"), do: %{settings | align: :start}
  defp put_align(settings, "center"), do: %{settings | align: :center}
  defp put_align(settings, "end"), do: %{settings | align: :end}
  defp put_align(settings, "left"), do: %{settings | align: :left}
  defp put_align(settings, "right"), do: %{settings | align: :right}
  defp put_align(settings, "middle"), do: %{settings | align: :center}
  defp put_align(settings, _value), do: settings

  defp split_comma(value) do
    case String.split(value, ",", parts: 2) do
      [v] -> {v, nil}
      [v, a] -> {v, a}
    end
  end

  defp signed_integer(str) do
    if Regex.match?(~r/^-?\d+$/, str), do: {:ok, String.to_integer(str)}, else: :error
  end

  # A region reference is dropped if the cue also sets vertical, a non-auto
  # line, or a non-default size.
  defp finalize(%__MODULE__{region: nil} = settings), do: settings

  defp finalize(%__MODULE__{vertical: v, line: l, size: s} = settings)
       when not is_nil(v) or not is_nil(l) or (not is_nil(s) and s != 100) do
    %{settings | region: nil}
  end

  defp finalize(settings), do: settings

  @doc """
  Encodes settings into a cue settings list string.

  Settings at their default value are omitted, and the region-drop rule is
  applied so that the output is always conformant. Returns `""` when all
  settings are at their defaults.
  """
  @spec encode(t) :: binary
  def encode(%__MODULE__{} = settings) do
    settings = finalize(settings)

    [
      encode_vertical(settings.vertical),
      encode_line(settings.line, settings.line_align),
      encode_position(settings.position, settings.position_align),
      encode_size(settings.size),
      encode_align(settings.align),
      encode_region(settings.region)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp encode_vertical(nil), do: nil
  defp encode_vertical(:rl), do: "vertical:rl"
  defp encode_vertical(:lr), do: "vertical:lr"

  defp encode_line(nil, _align), do: nil

  defp encode_line(line, align) do
    pos =
      case line do
        {:percent, n} -> "#{Percentage.format(n)}%"
        {:line, i} -> Integer.to_string(i)
      end

    case align do
      a when a in [:center, :end] -> "line:#{pos},#{a}"
      _start_or_nil -> "line:#{pos}"
    end
  end

  defp encode_position(nil, _align), do: nil
  defp encode_position(pos, nil), do: "position:#{Percentage.format(pos)}%"

  defp encode_position(pos, align) do
    "position:#{Percentage.format(pos)}%,#{position_align(align)}"
  end

  defp position_align(:line_left), do: "line-left"
  defp position_align(:center), do: "center"
  defp position_align(:line_right), do: "line-right"

  defp encode_size(nil), do: nil
  defp encode_size(size) when size == 100, do: nil
  defp encode_size(size), do: "size:#{Percentage.format(size)}%"

  defp encode_align(nil), do: nil
  defp encode_align(:center), do: nil
  defp encode_align(align), do: "align:#{align}"

  defp encode_region(nil), do: nil
  defp encode_region(region), do: "region:#{region}"
end
