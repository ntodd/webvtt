defmodule WebVTT.CueText do
  @moduledoc """
  Parses a cue payload into a tree of `WebVTT.Node` structs and serializes it
  back to WebVTT cue text.

  A NimbleParsec tokenizer produces a flat stream of text, start-tag, end-tag,
  and timestamp tokens; a stateful builder assembles the tree, applying the
  lenient WebVTT rules (mismatched end tags are ignored, unclosed tags auto-close
  at end of input, and `</ruby>` also closes an open `<rt>`). Character
  references are decoded into text and annotations; invalid timestamp tags are
  dropped.
  """

  import NimbleParsec

  alias WebVTT.{Node, Timestamp}

  @named_entities %{
    "amp" => "&",
    "lt" => "<",
    "gt" => ">",
    "quot" => "\"",
    "apos" => "'",
    "nbsp" => " ",
    "lrm" => "‎",
    "rlm" => "‏"
  }

  @tags %{
    "c" => :c,
    "i" => :i,
    "b" => :b,
    "u" => :u,
    "ruby" => :ruby,
    "rt" => :rt,
    "v" => :v,
    "lang" => :lang
  }

  @tag_names Map.values(@tags)

  # --- Tokenizer (NimbleParsec) -------------------------------------------

  text = utf8_string([not: ?<], min: 1) |> unwrap_and_tag(:text)

  tag =
    ignore(string("<"))
    |> utf8_string([not: ?>], min: 0)
    |> optional(ignore(string(">")))
    |> post_traverse(:classify_tag)

  defparsecp(:tokenize, repeat(choice([tag, text])) |> eos())

  defp classify_tag(rest, [inner], context, _line, _offset) do
    {rest, [classify(inner)], context}
  end

  defp classify("/" <> name), do: {:end_tag, name}

  defp classify(<<digit, _::binary>> = inner) when digit >= ?0 and digit <= ?9,
    do: {:timestamp, inner}

  defp classify(inner) do
    {head, annotation} = split_annotation(inner)
    [name | classes] = String.split(head, ".")
    {:start_tag, name, Enum.reject(classes, &(&1 == "")), annotation}
  end

  defp split_annotation(inner) do
    case :binary.split(inner, [" ", "\t", "\n", "\r", "\f"]) do
      [head] -> {head, nil}
      [head, rest] -> {head, rest}
    end
  end

  # --- Parsing -------------------------------------------------------------

  @doc """
  Parses cue text into a list of root `WebVTT.Node` structs.

  Always returns a list; malformed markup is handled leniently rather than
  raising.
  """
  @spec parse(binary) :: [Node.t()]
  def parse(binary) when is_binary(binary) do
    case tokenize(binary) do
      {:ok, tokens, "", _context, _line, _offset} -> build(tokens)
      _ -> []
    end
  end

  defp build(tokens) do
    [root] = tokens |> Enum.reduce([%Node{type: :tag, name: nil}], &step/2) |> collapse()
    Enum.reverse(root.children)
  end

  defp step({:text, raw}, stack) do
    add_child(stack, %Node{type: :text, value: decode_entities(raw)})
  end

  defp step({:timestamp, raw}, stack) do
    case Timestamp.parse(raw) do
      {:ok, ms} -> add_child(stack, %Node{type: :timestamp, value: ms})
      {:error, _reason} -> stack
    end
  end

  defp step({:start_tag, name, classes, annotation}, stack) do
    case Map.get(@tags, name) do
      nil -> stack
      :rt -> if current_name(stack) == :ruby, do: open(stack, :rt, classes, nil), else: stack
      tag when tag in [:v, :lang] -> open(stack, tag, classes, normalize_annotation(annotation))
      tag -> open(stack, tag, classes, nil)
    end
  end

  defp step({:end_tag, name}, stack), do: close(stack, Map.get(@tags, name))

  defp open(stack, name, classes, annotation) do
    node = %Node{type: :tag, name: name, classes: classes, annotation: annotation}
    [node | stack]
  end

  defp close(stack, nil), do: stack

  defp close([%Node{name: name} | _] = stack, name), do: pop(stack)

  defp close([%Node{name: :rt} | _] = stack, :ruby), do: stack |> pop() |> pop()

  defp close(stack, _tag), do: stack

  defp add_child([top | rest], child), do: [%{top | children: [child | top.children]} | rest]

  defp pop([top, parent | rest]) do
    finalized = %{top | children: Enum.reverse(top.children)}
    [%{parent | children: [finalized | parent.children]} | rest]
  end

  defp collapse([_root] = stack), do: stack
  defp collapse(stack), do: stack |> pop() |> collapse()

  defp current_name([%Node{name: name} | _]), do: name

  # --- Encoding ------------------------------------------------------------

  @doc """
  Serializes a list of `WebVTT.Node` structs back into WebVTT cue text.
  """
  @spec encode([Node.t()]) :: binary
  def encode(nodes) when is_list(nodes) do
    nodes |> Enum.map(&encode_node/1) |> IO.iodata_to_binary()
  end

  defp encode_node(%Node{type: :text, value: value}), do: escape_text(value)

  defp encode_node(%Node{type: :timestamp, value: ms}), do: ["<", Timestamp.format(ms), ">"]

  defp encode_node(%Node{type: :tag, name: name} = node) when name in @tag_names do
    tag = Atom.to_string(name)

    [
      "<",
      tag,
      Enum.map(node.classes, &[".", &1]),
      encode_annotation(name, node.annotation),
      ">",
      Enum.map(node.children, &encode_node/1),
      "</",
      tag,
      ">"
    ]
  end

  # An unknown or nil tag name is not a valid WebVTT tag; render its children
  # without the wrapper, mirroring how parsing ignores unknown tags.
  defp encode_node(%Node{type: :tag, children: children}),
    do: Enum.map(children, &encode_node/1)

  defp encode_annotation(name, annotation) when name in [:v, :lang] and is_binary(annotation),
    do: [" ", escape_annotation(annotation)]

  defp encode_annotation(_name, _annotation), do: []

  defp escape_text(value) do
    value
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
  end

  defp escape_annotation(annotation) do
    annotation
    |> String.replace("&", "&amp;")
    |> String.replace(">", "&gt;")
  end

  # --- Character references and whitespace --------------------------------

  defp normalize_annotation(nil), do: nil

  defp normalize_annotation(raw) do
    case raw |> decode_entities() |> collapse_whitespace() do
      "" -> nil
      collapsed -> collapsed
    end
  end

  defp collapse_whitespace(string) do
    string |> String.split([" ", "\t", "\n", "\r", "\f"], trim: true) |> Enum.join(" ")
  end

  defp decode_entities(text), do: decode_entities(text, [])

  defp decode_entities("", acc), do: acc |> Enum.reverse() |> IO.iodata_to_binary()

  defp decode_entities("&" <> rest, acc) do
    case decode_reference(rest) do
      {:ok, decoded, rest2} -> decode_entities(rest2, [decoded | acc])
      :error -> decode_entities(rest, ["&" | acc])
    end
  end

  defp decode_entities(<<char::utf8, rest::binary>>, acc) do
    decode_entities(rest, [<<char::utf8>> | acc])
  end

  defp decode_reference("#x" <> rest), do: decode_numeric(rest, 16)
  defp decode_reference("#X" <> rest), do: decode_numeric(rest, 16)
  defp decode_reference("#" <> rest), do: decode_numeric(rest, 10)
  defp decode_reference(rest), do: decode_named(rest)

  defp decode_named(rest) do
    {name, rest2} = take_while(rest, &letter?/1)

    case {Map.fetch(@named_entities, name), rest2} do
      {{:ok, decoded}, ";" <> rest3} -> {:ok, decoded, rest3}
      _ -> :error
    end
  end

  defp decode_numeric(rest, base) do
    {digits, rest2} = take_while(rest, &digit?(&1, base))

    with ";" <> rest3 <- rest2,
         true <- digits != "",
         {code, ""} <- Integer.parse(digits, base),
         {:ok, char} <- code_to_string(code) do
      {:ok, char, rest3}
    else
      _ -> :error
    end
  end

  defp code_to_string(code) when code in 1..0xD7FF or code in 0xE000..0x10FFFF,
    do: {:ok, <<code::utf8>>}

  defp code_to_string(_code), do: {:ok, "�"}

  defp take_while(binary, predicate), do: take_while(binary, predicate, "")

  defp take_while(<<char, rest::binary>>, predicate, acc) do
    if predicate.(char) do
      take_while(rest, predicate, <<acc::binary, char>>)
    else
      {acc, <<char, rest::binary>>}
    end
  end

  defp take_while("", _predicate, acc), do: {acc, ""}

  defp letter?(char), do: (char >= ?a and char <= ?z) or (char >= ?A and char <= ?Z)

  defp digit?(char, 10), do: char >= ?0 and char <= ?9

  defp digit?(char, 16),
    do: digit?(char, 10) or (char >= ?a and char <= ?f) or (char >= ?A and char <= ?F)
end
