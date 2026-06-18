defmodule WebVTT.Style do
  @moduledoc """
  A WebVTT style block. The CSS is kept as a raw string and re-emitted verbatim.
  """

  @type t :: %__MODULE__{css: binary}

  defstruct css: ""
end
