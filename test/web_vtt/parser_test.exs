defmodule WebVTT.ParserTest do
  use ExUnit.Case, async: true

  alias WebVTT.Parser

  describe "normalize/1" do
    test "strips a leading UTF-8 BOM" do
      assert Parser.normalize("﻿WEBVTT") == "WEBVTT"
    end

    test "leaves a BOM that is not at the start" do
      assert Parser.normalize("WEBVTT﻿") == "WEBVTT﻿"
    end

    test "converts CRLF to LF" do
      assert Parser.normalize("a\r\nb") == "a\nb"
    end

    test "converts a lone CR to LF" do
      assert Parser.normalize("a\rb") == "a\nb"
    end

    test "replaces NUL with the replacement character" do
      assert Parser.normalize("a\0b") == "a�b"
    end

    test "handles mixed line endings together" do
      assert Parser.normalize("﻿a\r\nb\rc\nd") == "a\nb\nc\nd"
    end
  end

  describe "split/1 signature" do
    test "accepts WEBVTT alone with no trailing newline" do
      assert Parser.split("WEBVTT") == {:ok, %{header: nil, blocks: []}}
    end

    test "accepts WEBVTT alone with a trailing newline" do
      assert Parser.split("WEBVTT\n") == {:ok, %{header: nil, blocks: []}}
    end

    test "captures same-line header text after a space" do
      assert {:ok, %{header: "- Kind: captions"}} = Parser.split("WEBVTT - Kind: captions\n")
    end

    test "captures same-line header text after a tab" do
      assert {:ok, %{header: "meta"}} = Parser.split("WEBVTT\tmeta\n")
    end

    test "a bare trailing space yields no header" do
      assert {:ok, %{header: nil}} = Parser.split("WEBVTT \n")
    end

    test "rejects text glued directly to the signature" do
      assert Parser.split("WEBVTTfoo\n") == {:error, :missing_signature}
    end

    test "rejects a lowercase signature" do
      assert Parser.split("webvtt\n") == {:error, :missing_signature}
    end

    test "rejects leading whitespace before the signature" do
      assert Parser.split(" WEBVTT\n") == {:error, :missing_signature}
    end

    test "rejects empty input" do
      assert Parser.split("") == {:error, :missing_signature}
    end
  end

  describe "split/1 blocks" do
    test "splits a single cue block into its lines" do
      input = "WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHello\n"

      assert Parser.split(input) ==
               {:ok, %{header: nil, blocks: [["00:00:00.000 --> 00:00:01.000", "Hello"]]}}
    end

    test "splits multiple blocks on blank lines" do
      input = "WEBVTT\n\nfirst line\nsecond line\n\nthird block\n"

      assert {:ok, %{blocks: [["first line", "second line"], ["third block"]]}} =
               Parser.split(input)
    end

    test "collapses multiple consecutive blank lines between blocks" do
      input = "WEBVTT\n\nblock a\n\n\n\nblock b\n"
      assert {:ok, %{blocks: [["block a"], ["block b"]]}} = Parser.split(input)
    end

    test "a whitespace-only line does not separate blocks" do
      input = "WEBVTT\n\nline one\n   \nline two\n"
      assert {:ok, %{blocks: [["line one", "   ", "line two"]]}} = Parser.split(input)
    end

    test "leniently parses a body with no blank line after the signature" do
      input = "WEBVTT\n00:00:00.000 --> 00:00:01.000\nHello"

      assert {:ok, %{blocks: [["00:00:00.000 --> 00:00:01.000", "Hello"]]}} =
               Parser.split(input)
    end

    test "a header-only file yields no blocks" do
      assert {:ok, %{header: nil, blocks: []}} = Parser.split("WEBVTT\n\n")
    end

    test "works end-to-end with CRLF line endings" do
      input = "WEBVTT\r\n\r\n00:00:00.000 --> 00:00:01.000\r\nHello\r\n"

      assert {:ok, %{blocks: [["00:00:00.000 --> 00:00:01.000", "Hello"]]}} =
               Parser.split(input)
    end

    test "works end-to-end with a leading BOM" do
      input = "﻿WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHi\n"
      assert {:ok, %{blocks: [["00:00:00.000 --> 00:00:01.000", "Hi"]]}} = Parser.split(input)
    end

    test "keeps NOTE and STYLE block lines verbatim for later classification" do
      input = "WEBVTT\n\nNOTE a comment\n\nSTYLE\n::cue { color: yellow }\n"

      assert {:ok, %{blocks: [["NOTE a comment"], ["STYLE", "::cue { color: yellow }"]]}} =
               Parser.split(input)
    end
  end
end
