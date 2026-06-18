defmodule WebVTT.TimingLineTest do
  use ExUnit.Case, async: true

  alias WebVTT.{CueSettings, TimingLine}

  describe "parse/1 timestamps" do
    test "long form start and end" do
      assert TimingLine.parse("00:00:00.000 --> 00:00:01.000") ==
               {:ok, %{start_time: 0, end_time: 1000, settings: %CueSettings{}}}
    end

    test "short form start and end" do
      assert TimingLine.parse("00:30.000 --> 01:00.000") ==
               {:ok, %{start_time: 30_000, end_time: 60_000, settings: %CueSettings{}}}
    end

    test "tabs around the arrow" do
      assert {:ok, %{start_time: 0, end_time: 1000}} =
               TimingLine.parse("00:00:00.000\t-->\t00:00:01.000")
    end

    test "multiple spaces around the arrow" do
      assert {:ok, %{start_time: 0, end_time: 1000}} =
               TimingLine.parse("00:00:00.000   -->   00:00:01.000")
    end

    test "leniently accepts no whitespace around the arrow" do
      assert {:ok, %{start_time: 0, end_time: 1000}} =
               TimingLine.parse("00:00:00.000-->00:00:01.000")
    end

    test "trailing whitespace with no settings" do
      assert {:ok, %{start_time: 0, end_time: 1000, settings: %CueSettings{}}} =
               TimingLine.parse("00:00:00.000 --> 00:00:01.000   ")
    end

    test "parses out-of-order timings without failing" do
      assert {:ok, %{start_time: 1000, end_time: 0}} =
               TimingLine.parse("00:00:01.000 --> 00:00:00.000")
    end
  end

  describe "parse/1 settings" do
    test "settings after the end timestamp" do
      assert {:ok, %{start_time: 0, end_time: 1000, settings: settings}} =
               TimingLine.parse("00:00:00.000 --> 00:00:01.000 align:start line:0")

      assert settings == %CueSettings{align: :start, line: {:line, 0}}
    end

    test "leniently accepts settings with no leading whitespace" do
      assert {:ok, %{settings: %CueSettings{align: :start}}} =
               TimingLine.parse("00:00:00.000 --> 00:00:01.000align:start")
    end
  end

  describe "parse/1 errors" do
    test "invalid start timestamp" do
      assert TimingLine.parse("xx --> 00:00:01.000") == {:error, :invalid_timing}
    end

    test "invalid end timestamp" do
      assert TimingLine.parse("00:00:00.000 --> yy") == {:error, :invalid_timing}
    end

    test "missing arrow" do
      assert TimingLine.parse("00:00:00.000 00:00:01.000") == {:error, :invalid_timing}
    end

    test "missing end timestamp" do
      assert TimingLine.parse("00:00:00.000 --> ") == {:error, :invalid_timing}
    end

    test "empty string" do
      assert TimingLine.parse("") == {:error, :invalid_timing}
    end

    test "out-of-range component fails the whole timing line" do
      assert TimingLine.parse("00:00:60.000 --> 00:00:01.000") == {:error, :invalid_timing}
    end
  end
end
