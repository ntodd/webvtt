defmodule WebVTT.CueTextTest do
  use ExUnit.Case, async: true

  alias WebVTT.{CueText, Node}

  describe "parse/1 plain text and entities" do
    test "plain text" do
      assert CueText.parse("hello world") == [%Node{type: :text, value: "hello world"}]
    end

    test "empty input" do
      assert CueText.parse("") == []
    end

    test "named entities are decoded" do
      assert CueText.parse("a &amp; b &lt;x&gt;") ==
               [%Node{type: :text, value: "a & b <x>"}]
    end

    test "numeric entities (decimal and hex)" do
      assert CueText.parse("&#65;&#x42;") == [%Node{type: :text, value: "AB"}]
    end

    test "nbsp and bidi marks" do
      assert CueText.parse("a&nbsp;b") == [%Node{type: :text, value: "a b"}]
    end

    test "unknown entity is left literal" do
      assert CueText.parse("&foo;") == [%Node{type: :text, value: "&foo;"}]
    end

    test "a bare ampersand is left literal" do
      assert CueText.parse("a & b") == [%Node{type: :text, value: "a & b"}]
    end
  end

  describe "parse/1 span tags" do
    test "bold" do
      assert CueText.parse("<b>hi</b>") ==
               [%Node{type: :tag, name: :b, children: [%Node{type: :text, value: "hi"}]}]
    end

    test "nested spans and surrounding text" do
      assert CueText.parse("a <b>x <i>y</i></b> z") == [
               %Node{type: :text, value: "a "},
               %Node{
                 type: :tag,
                 name: :b,
                 children: [
                   %Node{type: :text, value: "x "},
                   %Node{type: :tag, name: :i, children: [%Node{type: :text, value: "y"}]}
                 ]
               },
               %Node{type: :text, value: " z"}
             ]
    end

    test "classes on a class span" do
      assert [%Node{type: :tag, name: :c, classes: ["loud", "foo"]}] =
               CueText.parse("<c.loud.foo>x</c>")
    end

    test "empty classes are stripped" do
      assert [%Node{name: :c, classes: ["x"]}] = CueText.parse("<c..x>y</c>")
    end

    test "unknown tags are ignored but their content is kept" do
      assert CueText.parse("<unknown>x</unknown>") == [%Node{type: :text, value: "x"}]
    end
  end

  describe "parse/1 voice and language" do
    test "voice annotation" do
      assert [%Node{name: :v, annotation: "Bob", children: [%Node{value: "hi"}]}] =
               CueText.parse("<v Bob>hi</v>")
    end

    test "voice annotation whitespace is collapsed" do
      assert [%Node{name: :v, annotation: "Bob Smith"}] =
               CueText.parse("<v   Bob   Smith >hi</v>")
    end

    test "voice may omit the closing tag" do
      assert [%Node{name: :v, annotation: "Bob", children: [%Node{value: "hi"}]}] =
               CueText.parse("<v Bob>hi")
    end

    test "language span" do
      assert [%Node{name: :lang, annotation: "en", children: [%Node{value: "x"}]}] =
               CueText.parse("<lang en>x</lang>")
    end
  end

  describe "parse/1 timestamps" do
    test "valid timestamp tag" do
      assert CueText.parse("<00:00:01.000>") == [%Node{type: :timestamp, value: 1000}]
    end

    test "timestamp between text" do
      assert CueText.parse("a<00:00:01.500>b") == [
               %Node{type: :text, value: "a"},
               %Node{type: :timestamp, value: 1500},
               %Node{type: :text, value: "b"}
             ]
    end

    test "invalid timestamp tag is ignored" do
      assert CueText.parse("a<00:00:60.000>b") == [
               %Node{type: :text, value: "a"},
               %Node{type: :text, value: "b"}
             ]
    end
  end

  describe "parse/1 lenient nesting" do
    test "mismatched end tag is ignored" do
      assert CueText.parse("<b><i>x</b>y</i>") == [
               %Node{
                 type: :tag,
                 name: :b,
                 children: [
                   %Node{
                     type: :tag,
                     name: :i,
                     children: [
                       %Node{type: :text, value: "x"},
                       %Node{type: :text, value: "y"}
                     ]
                   }
                 ]
               }
             ]
    end

    test "unclosed tags auto-close at end of input" do
      assert CueText.parse("<b>hi") ==
               [%Node{type: :tag, name: :b, children: [%Node{type: :text, value: "hi"}]}]
    end

    test "ruby with an omitted closing rt tag" do
      assert CueText.parse("<ruby>base<rt>furi</ruby>") == [
               %Node{
                 type: :tag,
                 name: :ruby,
                 children: [
                   %Node{type: :text, value: "base"},
                   %Node{type: :tag, name: :rt, children: [%Node{type: :text, value: "furi"}]}
                 ]
               }
             ]
    end

    test "rt outside of ruby is ignored" do
      assert CueText.parse("<rt>x</rt>") == [%Node{type: :text, value: "x"}]
    end
  end

  describe "encode/1" do
    test "escapes special characters in text" do
      assert CueText.encode([%Node{type: :text, value: "a & b < c > d"}]) ==
               "a &amp; b &lt; c &gt; d"
    end

    test "never emits the cue terminator sequence" do
      assert CueText.encode([%Node{type: :text, value: "a --> b"}]) == "a --&gt; b"
    end

    test "timestamp node" do
      assert CueText.encode([%Node{type: :timestamp, value: 1500}]) == "<00:00:01.500>"
    end

    test "a tag node with an unknown or nil name renders only its children" do
      assert CueText.encode([
               %Node{type: :tag, name: nil, children: [%Node{type: :text, value: "x"}]}
             ]) == "x"

      assert CueText.encode([%Node{type: :tag, name: nil, children: []}]) == ""
    end
  end

  describe "round-trip parse |> encode" do
    test "is stable for normalized cue text" do
      for input <- [
            "hello",
            "a &amp; b",
            "<b>hi</b>",
            "a <b>x <i>y</i></b> z",
            "<c.loud.foo>x</c>",
            "<v Bob>hi</v>",
            "<lang en>x</lang>",
            "<00:00:01.500>",
            "<ruby>base<rt>furi</rt></ruby>"
          ] do
        assert input |> CueText.parse() |> CueText.encode() == input
      end
    end
  end
end
