defmodule WebVTT.EncoderTest do
  use ExUnit.Case, async: true

  alias WebVTT.{Cue, CueSettings, Node, Note, Region, Style}

  describe "encode/1 documents" do
    test "an empty document is just the signature" do
      assert WebVTT.encode(%WebVTT{}) == "WEBVTT\n"
    end

    test "a header is emitted after the signature" do
      assert WebVTT.encode(%WebVTT{header: "- Kind: captions"}) == "WEBVTT - Kind: captions\n"
    end
  end

  describe "encode/1 cues" do
    test "a single cue" do
      cue = %Cue{start_time: 0, end_time: 1000, tree: [%Node{type: :text, value: "Hello"}]}

      assert WebVTT.encode(%WebVTT{blocks: [cue]}) ==
               "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHello\n"
    end

    test "a cue identifier is emitted on its own line" do
      cue = %Cue{
        id: "intro",
        start_time: 0,
        end_time: 1000,
        tree: [%Node{type: :text, value: "Hi"}]
      }

      assert WebVTT.encode(%WebVTT{blocks: [cue]}) ==
               "WEBVTT\n\nintro\n00:00:00.000 --> 00:00:01.000\nHi\n"
    end

    test "cue settings follow the timing line" do
      cue = %Cue{
        start_time: 0,
        end_time: 1000,
        settings: %CueSettings{align: :start, line: {:line, 0}},
        tree: [%Node{type: :text, value: "Hi"}]
      }

      assert WebVTT.encode(%WebVTT{blocks: [cue]}) ==
               "WEBVTT\n\n00:00:00.000 --> 00:00:01.000 line:0 align:start\nHi\n"
    end

    test "an empty payload emits only the timing line" do
      cue = %Cue{start_time: 0, end_time: 1000, tree: []}
      assert WebVTT.encode(%WebVTT{blocks: [cue]}) == "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\n"
    end
  end

  describe "encode/1 other blocks" do
    test "a note" do
      assert WebVTT.encode(%WebVTT{blocks: [%Note{text: "a comment"}]}) ==
               "WEBVTT\n\nNOTE a comment\n"
    end

    test "a multi-line note" do
      assert WebVTT.encode(%WebVTT{blocks: [%Note{text: "one\ntwo"}]}) ==
               "WEBVTT\n\nNOTE\none\ntwo\n"
    end

    test "a style block" do
      assert WebVTT.encode(%WebVTT{blocks: [%Style{css: "::cue { color: yellow }"}]}) ==
               "WEBVTT\n\nSTYLE\n::cue { color: yellow }\n"
    end

    test "a region block" do
      assert WebVTT.encode(%WebVTT{blocks: [%Region{id: "fred", width: 40}]}) ==
               "WEBVTT\n\nREGION\nid:fred width:40%\n"
    end
  end

  describe "encode/1 normalization" do
    test "omits default settings" do
      input = "WEBVTT\n\n00:00:00.000 --> 00:00:01.000 align:center size:100%\nHi\n"
      {:ok, document} = WebVTT.parse(input)
      assert WebVTT.encode(document) == "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHi\n"
    end

    test "rewrites short-form timestamps to canonical long form" do
      input = "WEBVTT\n\n00:01.000 --> 00:02.000\nHi\n"
      {:ok, document} = WebVTT.parse(input)
      assert WebVTT.encode(document) == "WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHi\n"
    end
  end

  describe "to_iodata/1" do
    test "produces iodata equivalent to encode/1" do
      {:ok, document} = WebVTT.parse("WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHi\n")
      assert document |> WebVTT.to_iodata() |> IO.iodata_to_binary() == WebVTT.encode(document)
    end
  end
end
