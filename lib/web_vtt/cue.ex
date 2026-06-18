defmodule WebVTT.Cue do
  @moduledoc """
  A WebVTT cue: an optional identifier, start and end times (integer
  milliseconds), cue settings, the raw payload string, and the parsed payload
  node tree.
  """

  alias WebVTT.{CueSettings, Node}

  @type t :: %__MODULE__{
          id: binary | nil,
          start_time: non_neg_integer,
          end_time: non_neg_integer,
          settings: CueSettings.t(),
          payload: binary,
          tree: [Node.t()]
        }

  defstruct id: nil,
            start_time: 0,
            end_time: 0,
            settings: %CueSettings{},
            payload: "",
            tree: []
end
