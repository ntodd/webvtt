defmodule WebVTTTest do
  use ExUnit.Case, async: true

  alias WebVTT.{Cue, CueSettings, Node, Note, Region, Style}

  describe "parse/1 cues" do
    test "a single cue" do
      input = "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHello world\n"

      assert {:ok, %WebVTT{header: nil, blocks: [cue]}} = WebVTT.parse(input)

      assert %Cue{
               id: nil,
               start_time: 0,
               end_time: 1000,
               settings: %CueSettings{},
               payload: "Hello world",
               tree: [%Node{type: :text, value: "Hello world"}]
             } = cue
    end

    test "a cue with an identifier" do
      input = "WEBVTT\n\nintro\n00:00:00.000 --> 00:00:01.000\nHi\n"
      assert {:ok, %WebVTT{blocks: [%Cue{id: "intro"}]}} = WebVTT.parse(input)
    end

    test "a cue with settings" do
      input = "WEBVTT\n\n00:00:00.000 --> 00:00:01.000 align:start line:0\nHi\n"
      assert {:ok, %WebVTT{blocks: [%Cue{settings: settings}]}} = WebVTT.parse(input)
      assert settings == %CueSettings{align: :start, line: {:line, 0}}
    end

    test "multiple cues" do
      input =
        "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nOne\n\n00:00:01.000 --> 00:00:02.000\nTwo\n"

      assert {:ok, %WebVTT{blocks: [%Cue{payload: "One"}, %Cue{payload: "Two"}]}} =
               WebVTT.parse(input)
    end

    test "a multi-line payload with markup" do
      input = "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nLine one\n<b>Line two</b>\n"
      assert {:ok, %WebVTT{blocks: [cue]}} = WebVTT.parse(input)
      assert cue.payload == "Line one\n<b>Line two</b>"

      assert cue.tree == [
               %Node{type: :text, value: "Line one\n"},
               %Node{type: :tag, name: :b, children: [%Node{type: :text, value: "Line two"}]}
             ]
    end

    test "a cue with an empty payload" do
      input = "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\n\n00:00:01.000 --> 00:00:02.000\nHi\n"

      assert {:ok, %WebVTT{blocks: [%Cue{payload: "", tree: []}, %Cue{payload: "Hi"}]}} =
               WebVTT.parse(input)
    end

    test "a cue with a malformed timing line is skipped" do
      input = "WEBVTT\n\n00:00:00.000 --> not-a-time\nHi\n"
      assert {:ok, %WebVTT{blocks: []}} = WebVTT.parse(input)
    end

    test "a block with no timing line is skipped" do
      input = "WEBVTT\n\njust some text\nwith no timing\n"
      assert {:ok, %WebVTT{blocks: []}} = WebVTT.parse(input)
    end
  end

  describe "parse/1 header and comments" do
    test "captures the signature header text" do
      input = "WEBVTT - Kind: captions\n\n00:00:00.000 --> 00:00:01.000\nHi\n"
      assert {:ok, %WebVTT{header: "- Kind: captions"}} = WebVTT.parse(input)
    end

    test "a NOTE block in the header" do
      input = "WEBVTT\n\nNOTE this is a comment\n\n00:00:00.000 --> 00:00:01.000\nHi\n"

      assert {:ok, %WebVTT{blocks: [%Note{text: "this is a comment"}, %Cue{}]}} =
               WebVTT.parse(input)
    end

    test "a multi-line NOTE block" do
      input = "WEBVTT\n\nNOTE\nline one\nline two\n\n00:00:00.000 --> 00:00:01.000\nHi\n"

      assert {:ok, %WebVTT{blocks: [%Note{text: "line one\nline two"}, %Cue{}]}} =
               WebVTT.parse(input)
    end

    test "a NOTE block between cues" do
      input =
        "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nOne\n\nNOTE mid\n\n00:00:01.000 --> 00:00:02.000\nTwo\n"

      assert {:ok, %WebVTT{blocks: [%Cue{}, %Note{text: "mid"}, %Cue{}]}} = WebVTT.parse(input)
    end
  end

  describe "parse/1 style and region" do
    test "a STYLE block in the header" do
      input = "WEBVTT\n\nSTYLE\n::cue { color: yellow }\n\n00:00:00.000 --> 00:00:01.000\nHi\n"

      assert {:ok, %WebVTT{blocks: [%Style{css: "::cue { color: yellow }"}, %Cue{}]}} =
               WebVTT.parse(input)
    end

    test "a REGION block in the header" do
      input = "WEBVTT\n\nREGION\nid:fred\nwidth:40%\n\n00:00:00.000 --> 00:00:01.000\nHi\n"

      assert {:ok, %WebVTT{blocks: [%Region{id: "fred", width: 40}, %Cue{}]}} =
               WebVTT.parse(input)
    end

    test "a STYLE block after the first cue is ignored" do
      input = "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHi\n\nSTYLE\n::cue { color: red }\n"
      assert {:ok, %WebVTT{blocks: [%Cue{}]}} = WebVTT.parse(input)
    end

    test "a REGION block after the first cue is ignored" do
      input = "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHi\n\nREGION\nid:late\n"
      assert {:ok, %WebVTT{blocks: [%Cue{}]}} = WebVTT.parse(input)
    end
  end

  describe "parse/1 whole-file cases" do
    test "a header-only file" do
      assert {:ok, %WebVTT{header: nil, blocks: []}} = WebVTT.parse("WEBVTT\n")
    end

    test "missing signature is an error" do
      assert WebVTT.parse("NOT A SIGNATURE\n\n00:00:00.000 --> 00:00:01.000\nHi\n") ==
               {:error, :missing_signature}
    end
  end

  describe "parse!/1" do
    test "returns the document on success" do
      assert %WebVTT{blocks: [%Cue{}]} =
               WebVTT.parse!("WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHi\n")
    end

    test "raises on a missing signature" do
      assert_raise ArgumentError, fn -> WebVTT.parse!("nope") end
    end
  end
end
