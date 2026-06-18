defmodule WebVTT.RoundTripTest do
  use ExUnit.Case, async: true

  @comprehensive """
  WEBVTT - Example

  REGION
  id:fred width:40% viewportanchor:10%,90% scroll:up

  STYLE
  ::cue { color: yellow }

  NOTE A standalone comment

  1
  00:00:00.000 --> 00:00:04.000 position:50% align:start
  Hello world

  2
  00:00:04.000 --> 00:00:08.000
  <v Bob>Hi <b>there</b></v>

  3
  00:00:08.000 --> 00:00:12.000
  Karaoke <00:00:10.000>style

  4
  00:00:12.000 --> 00:00:16.000
  Tom &amp; Jerry
  """

  test "a comprehensive document round-trips exactly" do
    assert @comprehensive |> WebVTT.parse!() |> WebVTT.encode() == @comprehensive
  end

  describe "canonical forms are stable" do
    @canonical [
      "WEBVTT\n",
      "WEBVTT - Kind: captions\n",
      "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHello\n",
      "WEBVTT\n\nintro\n00:00:00.000 --> 00:00:01.000\nHi\n",
      "WEBVTT\n\n00:00:00.000 --> 00:00:01.000 position:50% align:start\nHi\n",
      "WEBVTT\n\n00:00:00.000 --> 00:00:01.000 vertical:rl line:-1\nHi\n",
      "WEBVTT\n\nNOTE just a comment\n\n00:00:00.000 --> 00:00:01.000\nHi\n",
      "WEBVTT\n\nNOTE\nmulti\nline\n\n00:00:00.000 --> 00:00:01.000\nHi\n",
      "WEBVTT\n\nSTYLE\n::cue { color: lime }\n\n00:00:00.000 --> 00:00:01.000\nHi\n",
      "WEBVTT\n\nREGION\nid:r width:40%\n\n00:00:00.000 --> 00:00:01.000\nHi\n",
      "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nA <i>b</i> <u>c</u> <c.loud>d</c>\n",
      "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\n<lang en>hi</lang> &amp; bye\n",
      "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nfirst\nsecond\nthird\n"
    ]

    test "encode is the inverse of parse for normalized input" do
      for input <- @canonical do
        assert input |> WebVTT.parse!() |> WebVTT.encode() == input,
               "round-trip failed for: #{inspect(input)}"
      end
    end
  end

  describe "normalization is idempotent" do
    @messy [
      # CRLF line endings
      "WEBVTT\r\n\r\n00:00:00.000 --> 00:00:01.000\r\nHi\r\n",
      # leading BOM
      "﻿WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHi\n",
      # short-form timestamps
      "WEBVTT\n\n00:01.000 --> 00:02.000\nHi\n",
      # default settings that should be dropped
      "WEBVTT\n\n00:00:00.000 --> 00:00:01.000 align:center size:100%\nHi\n",
      # legacy middle alignment
      "WEBVTT\n\n00:00:00.000 --> 00:00:01.000 align:middle\nHi\n",
      # unescaped > in text
      "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\n5 > 3\n",
      # no blank line after signature
      "WEBVTT\n00:00:00.000 --> 00:00:01.000\nHi\n",
      # tabs around the arrow
      "WEBVTT\n\n00:00:00.000\t-->\t00:00:01.000\nHi\n"
    ]

    test "encoding the parse of an encoded parse is stable" do
      for input <- @messy do
        once = input |> WebVTT.parse!() |> WebVTT.encode()
        twice = once |> WebVTT.parse!() |> WebVTT.encode()

        assert once == twice, "not idempotent for: #{inspect(input)}\nonce: #{inspect(once)}"
      end
    end

    test "mixed line endings and a BOM normalize to a canonical document" do
      input = "﻿WEBVTT\r\n\r\n00:00:00.000 --> 00:00:01.000\r\nHi\r\n"

      assert WebVTT.parse!(input) |> WebVTT.encode() ==
               "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHi\n"
    end
  end
end
