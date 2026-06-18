defmodule WebVTT.Note do
  @moduledoc """
  A WebVTT comment block. The `text` excludes the leading `NOTE` keyword.
  """

  @type t :: %__MODULE__{text: binary}

  defstruct text: ""
end
