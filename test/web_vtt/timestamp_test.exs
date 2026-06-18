defmodule WebVTT.TimestampTest do
  use ExUnit.Case, async: true

  alias WebVTT.Timestamp

  doctest WebVTT.Timestamp

  describe "parse/1 long form hh:mm:ss.ttt" do
    test "zero" do
      assert Timestamp.parse("00:00:00.000") == {:ok, 0}
    end

    test "one second" do
      assert Timestamp.parse("00:00:01.000") == {:ok, 1000}
    end

    test "one minute" do
      assert Timestamp.parse("00:01:00.000") == {:ok, 60_000}
    end

    test "one hour" do
      assert Timestamp.parse("01:00:00.000") == {:ok, 3_600_000}
    end

    test "milliseconds" do
      assert Timestamp.parse("00:00:00.500") == {:ok, 500}
    end

    test "hours may exceed two digits" do
      assert Timestamp.parse("100:00:00.000") == {:ok, 360_000_000}
      assert Timestamp.parse("123:45:06.789") == {:ok, 445_506_789}
    end
  end

  describe "parse/1 short form mm:ss.ttt" do
    test "zero" do
      assert Timestamp.parse("00:00.000") == {:ok, 0}
    end

    test "half second" do
      assert Timestamp.parse("00:00.500") == {:ok, 500}
    end

    test "minutes and seconds" do
      assert Timestamp.parse("01:02.500") == {:ok, 62_500}
    end

    test "maximum short form" do
      assert Timestamp.parse("59:59.999") == {:ok, 3_599_999}
    end
  end

  describe "parse/1 errors" do
    test "empty string" do
      assert Timestamp.parse("") == {:error, :invalid_timestamp}
    end

    test "seconds out of range (short form)" do
      assert Timestamp.parse("00:60.000") == {:error, :invalid_timestamp}
    end

    test "seconds out of range (long form)" do
      assert Timestamp.parse("00:00:60.000") == {:error, :invalid_timestamp}
    end

    test "minutes out of range (long form)" do
      assert Timestamp.parse("00:60:00.000") == {:error, :invalid_timestamp}
    end

    test "first group > 59 forces hours mode and then needs a seconds group" do
      assert Timestamp.parse("60:00.000") == {:error, :invalid_timestamp}
    end

    test "single-digit first group forces hours mode and then needs a seconds group" do
      assert Timestamp.parse("1:23.456") == {:error, :invalid_timestamp}
      assert Timestamp.parse("1:00.000") == {:error, :invalid_timestamp}
    end

    test "minutes must be exactly two digits" do
      assert Timestamp.parse("00:0:00.000") == {:error, :invalid_timestamp}
    end

    test "fraction must be exactly three digits" do
      assert Timestamp.parse("00:00:00.50") == {:error, :invalid_timestamp}
      assert Timestamp.parse("00:00:00.5000") == {:error, :invalid_timestamp}
    end

    test "missing colon" do
      assert Timestamp.parse("0000.000") == {:error, :invalid_timestamp}
    end

    test "non-digit characters" do
      assert Timestamp.parse("ab:cd.eff") == {:error, :invalid_timestamp}
    end

    test "SRT-style comma separator is rejected" do
      assert Timestamp.parse("00:00:00,000") == {:error, :invalid_timestamp}
    end

    test "trailing characters are an error" do
      assert Timestamp.parse("00:00:00.000 ") == {:error, :invalid_timestamp}
      assert Timestamp.parse("00:00:00.000x") == {:error, :invalid_timestamp}
    end

    test "leading characters are an error" do
      assert Timestamp.parse("x00:00:00.000") == {:error, :invalid_timestamp}
    end
  end

  describe "format/1" do
    test "emits canonical long form with >= 2 hour digits" do
      assert Timestamp.format(0) == "00:00:00.000"
      assert Timestamp.format(1000) == "00:00:01.000"
      assert Timestamp.format(500) == "00:00:00.500"
      assert Timestamp.format(62_500) == "00:01:02.500"
      assert Timestamp.format(3_600_000) == "01:00:00.000"
    end

    test "hours beyond two digits are not truncated" do
      assert Timestamp.format(360_000_000) == "100:00:00.000"
      assert Timestamp.format(445_506_789) == "123:45:06.789"
    end
  end

  describe "round-trip" do
    test "parse/1 inverts format/1 across a range of values" do
      for ms <- [0, 1, 500, 999, 1000, 62_500, 3_599_999, 3_600_000, 445_506_789] do
        assert Timestamp.parse(Timestamp.format(ms)) == {:ok, ms}
      end
    end
  end
end
