defmodule GetInTouch.VisitNotes do
  @moduledoc """
  The optional notes about a visit in the owner's mails and calendar event:
  `source` (sent by the site) and `referral` (the visitor's answer to "How did
  you hear about us?"). Only those that are set, labelled in the current
  Gettext locale.
  """
  use Gettext, backend: GetInTouchWeb.Gettext

  @type notes :: %{
          required(:source) => String.t() | nil,
          required(:referral) => String.t() | nil,
          optional(atom()) => any()
        }

  @doc "Label, `X-GET-IN-TOUCH-*` key and value of each note that is set."
  @spec fields(notes()) :: [{String.t(), String.t(), String.t()}]
  def fields(%{source: source, referral: referral}) do
    for {label, key, value} <- [
          {gettext("Source"), "source", source},
          {gettext("Heard about us via"), "referral", referral}
        ],
        value,
        do: {label, key, value}
  end

  @doc "One `Label: value` line per note, each ending in a line break; `\"\"` without notes."
  @spec text(notes()) :: String.t()
  def text(notes), do: for({label, _key, value} <- fields(notes), into: "", do: "#{label}: #{value}\n")
end
