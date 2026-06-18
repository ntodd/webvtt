defmodule WebVTT.Node do
  @moduledoc """
  A node in a parsed cue payload tree.

    * `:text` nodes carry their string in `value`.
    * `:timestamp` nodes carry their time (integer milliseconds) in `value`.
    * `:tag` nodes carry a `name` (`:c`, `:i`, `:b`, `:u`, `:ruby`, `:rt`, `:v`,
      or `:lang`), a list of `classes`, an optional `annotation` (the voice name
      for `:v` or the language tag for `:lang`), and `children`.
  """

  @type name :: :c | :i | :b | :u | :ruby | :rt | :v | :lang

  @type t :: %__MODULE__{
          type: :text | :timestamp | :tag,
          name: name | nil,
          classes: [binary],
          annotation: binary | nil,
          value: binary | non_neg_integer | nil,
          children: [t]
        }

  defstruct type: :tag, name: nil, classes: [], annotation: nil, value: nil, children: []
end
