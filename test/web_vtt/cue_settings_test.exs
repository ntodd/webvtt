defmodule WebVTT.CueSettingsTest do
  use ExUnit.Case, async: true

  alias WebVTT.CueSettings

  describe "parse/1 empty" do
    test "empty string yields all defaults" do
      assert CueSettings.parse("") == %CueSettings{}
    end

    test "whitespace only yields all defaults" do
      assert CueSettings.parse("  \t ") == %CueSettings{}
    end
  end

  describe "parse/1 vertical" do
    test "rl and lr" do
      assert %CueSettings{vertical: :rl} = CueSettings.parse("vertical:rl")
      assert %CueSettings{vertical: :lr} = CueSettings.parse("vertical:lr")
    end

    test "is case-sensitive and skips bad values" do
      assert %CueSettings{vertical: nil} = CueSettings.parse("vertical:RL")
      assert %CueSettings{vertical: nil} = CueSettings.parse("vertical:bogus")
    end
  end

  describe "parse/1 line" do
    test "percentage sets a percent line position" do
      assert %CueSettings{line: {:percent, 50}} = CueSettings.parse("line:50%")
    end

    test "fractional percentage" do
      assert %CueSettings{line: {:percent, 12.5}} = CueSettings.parse("line:12.5%")
    end

    test "bare integer is a line number" do
      assert %CueSettings{line: {:line, 0}} = CueSettings.parse("line:0")
      assert %CueSettings{line: {:line, -1}} = CueSettings.parse("line:-1")
    end

    test "optional alignment after a comma" do
      assert %CueSettings{line: {:percent, 50}, line_align: :center} =
               CueSettings.parse("line:50%,center")

      assert %CueSettings{line: {:line, 5}, line_align: :start} =
               CueSettings.parse("line:5,start")
    end

    test "negative percentage is invalid and skips the whole setting" do
      assert %CueSettings{line: nil} = CueSettings.parse("line:-50%")
    end

    test "an unrecognized alignment skips the whole setting (no partial apply)" do
      assert %CueSettings{line: nil, line_align: nil} = CueSettings.parse("line:5,bogus")
    end
  end

  describe "parse/1 position" do
    test "requires a trailing percent" do
      assert %CueSettings{position: 50} = CueSettings.parse("position:50%")
      assert %CueSettings{position: nil} = CueSettings.parse("position:50")
    end

    test "optional alignment after a comma" do
      assert %CueSettings{position: 50, position_align: :line_left} =
               CueSettings.parse("position:50%,line-left")

      assert %CueSettings{position: 90, position_align: :line_right} =
               CueSettings.parse("position:90%,line-right")
    end

    test "an unrecognized alignment skips the whole setting" do
      assert %CueSettings{position: nil, position_align: nil} =
               CueSettings.parse("position:50%,bogus")
    end
  end

  describe "parse/1 size" do
    test "valid percentages" do
      assert %CueSettings{size: 100} = CueSettings.parse("size:100%")
      assert %CueSettings{size: 50} = CueSettings.parse("size:50%")
    end

    test "out of range is skipped" do
      assert %CueSettings{size: nil} = CueSettings.parse("size:120%")
    end

    test "bare integer without percent is skipped" do
      assert %CueSettings{size: nil} = CueSettings.parse("size:50")
    end
  end

  describe "parse/1 align" do
    test "all keywords" do
      assert %CueSettings{align: :start} = CueSettings.parse("align:start")
      assert %CueSettings{align: :center} = CueSettings.parse("align:center")
      assert %CueSettings{align: :end} = CueSettings.parse("align:end")
      assert %CueSettings{align: :left} = CueSettings.parse("align:left")
      assert %CueSettings{align: :right} = CueSettings.parse("align:right")
    end

    test "legacy middle maps to center" do
      assert %CueSettings{align: :center} = CueSettings.parse("align:middle")
    end

    test "unknown value is skipped" do
      assert %CueSettings{align: nil} = CueSettings.parse("align:bogus")
    end
  end

  describe "parse/1 region and tokenization" do
    test "region reference" do
      assert %CueSettings{region: "fred"} = CueSettings.parse("region:fred")
    end

    test "multiple settings, space and tab separated" do
      assert %CueSettings{align: :start, line: {:line, 0}, position: 50} =
               CueSettings.parse("align:start\tline:0 position:50%")
    end

    test "tokens without a usable colon are skipped" do
      assert CueSettings.parse("novalue") == %CueSettings{}
      assert CueSettings.parse(":rl") == %CueSettings{}
      assert CueSettings.parse("vertical:") == %CueSettings{}
    end

    test "unknown setting names are skipped" do
      assert CueSettings.parse("foo:bar") == %CueSettings{}
    end

    test "duplicate settings: last one wins" do
      assert %CueSettings{align: :end} = CueSettings.parse("align:start align:end")
    end
  end

  describe "parse/1 region drop finalization" do
    test "region dropped when vertical is set" do
      assert %CueSettings{region: nil, vertical: :rl} = CueSettings.parse("region:r vertical:rl")
    end

    test "region dropped when line is set" do
      assert %CueSettings{region: nil} = CueSettings.parse("region:r line:0")
    end

    test "region dropped when size is set to a non-default value" do
      assert %CueSettings{region: nil} = CueSettings.parse("region:r size:50%")
    end

    test "region kept when size is the default 100%" do
      assert %CueSettings{region: "r", size: 100} = CueSettings.parse("region:r size:100%")
    end

    test "region kept with align only" do
      assert %CueSettings{region: "r", align: :start} = CueSettings.parse("region:r align:start")
    end

    test "region kept alone" do
      assert %CueSettings{region: "r"} = CueSettings.parse("region:r")
    end
  end

  describe "encode/1" do
    test "all defaults encode to an empty string" do
      assert CueSettings.encode(%CueSettings{}) == ""
    end

    test "vertical" do
      assert CueSettings.encode(%CueSettings{vertical: :rl}) == "vertical:rl"
    end

    test "line percentage and number" do
      assert CueSettings.encode(%CueSettings{line: {:percent, 50}}) == "line:50%"
      assert CueSettings.encode(%CueSettings{line: {:line, -1}}) == "line:-1"
    end

    test "line alignment is emitted only when non-default" do
      assert CueSettings.encode(%CueSettings{line: {:percent, 50}, line_align: :center}) ==
               "line:50%,center"

      assert CueSettings.encode(%CueSettings{line: {:line, 5}, line_align: :start}) == "line:5"
    end

    test "position with and without alignment" do
      assert CueSettings.encode(%CueSettings{position: 50}) == "position:50%"

      assert CueSettings.encode(%CueSettings{position: 50, position_align: :line_left}) ==
               "position:50%,line-left"
    end

    test "size omits the default of 100" do
      assert CueSettings.encode(%CueSettings{size: 50}) == "size:50%"
      assert CueSettings.encode(%CueSettings{size: 100}) == ""
    end

    test "align omits the default of center" do
      assert CueSettings.encode(%CueSettings{align: :start}) == "align:start"
      assert CueSettings.encode(%CueSettings{align: :center}) == ""
    end

    test "region" do
      assert CueSettings.encode(%CueSettings{region: "fred"}) == "region:fred"
    end

    test "fractional percentages render without trailing zeros" do
      assert CueSettings.encode(%CueSettings{position: 12.5}) == "position:12.5%"
      assert CueSettings.encode(%CueSettings{size: 50.0}) == "size:50%"
    end

    test "multiple settings in a stable order" do
      settings = %CueSettings{vertical: :rl, line: {:line, 0}, align: :start}
      assert CueSettings.encode(settings) == "vertical:rl line:0 align:start"
    end

    test "region is kept when no conflicting setting is present" do
      assert CueSettings.encode(%CueSettings{region: "r", align: :start}) ==
               "align:start region:r"
    end

    test "region is dropped on encode when a conflicting setting is present" do
      assert CueSettings.encode(%CueSettings{region: "r", vertical: :rl}) == "vertical:rl"
    end
  end

  describe "round-trip" do
    test "parse then encode is stable for normalized settings" do
      for input <- [
            "vertical:rl",
            "line:50%",
            "line:50%,center",
            "line:-1",
            "position:50%,line-left",
            "size:50%",
            "align:start",
            "region:fred"
          ] do
        assert input |> CueSettings.parse() |> CueSettings.encode() == input
      end
    end
  end
end
