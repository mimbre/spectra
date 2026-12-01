defmodule Spectra.Generator.Rules do
  @moduledoc """
  The rules a contract and a system's inputs write their values with. Each one is plain
  data; `Spectra.Generator.System` reads it. A contract imports all of them, a
  system's inputs `tone/1`, `grey/0` and `tinted/2`.

  | Rule | Where | Value |
  |---|---|---|
  | `:lightest`, `:darkest` | roles, inputs | the inputs' lightest or darkest color |
  | `input()` | an accent's light value | the inputs' color, as given |
  | `tone(t)` | accents, containers | the accent's tonal palette at tone `t` |
  | `tone(t, keep_from: k, apart: {d, lo, hi})` | accents' dark value | tone `t`; an accent whose input is at tone `k` or above keeps its value; two that land within ΔE `d` move apart, the earlier to `lo`, the later to `hi` |
  | `tone(t, until: level, step: s)` | containers | tone `t`, moved `s` at a time until the accent on it reaches `level` (`:text`, `:muted`, `:mark`) |
  | `neutral_tone(t)` | any role, `darkest`, `lightest` | the neutral palette at tone `t` |
  | `from(:darkest, n)`, `from(:lightest, n)` | any role | the neutral palette `n` tones from that color's tone, rounded |
  | `reach(level, on: roles)` | any role | the neutral tone nearest the backgrounds that reaches `level` on each |
  | `light_or_reach(level, on: roles)` | a dark value | the role's light value where it reaches `level` on each background, else `reach` |
  | `derive(input, turn: deg, chroma: c, tone: t, apart: d)` | an accent input's default | `input`'s hue turned `deg`, at chroma `c`, at tone `t`; with `apart:`, 5 tones darker at a time (down to 20) until it is ΔE `d` from every other accent and status color; without `tone:`, at the lightest tone where the inputs' lightest color as text on it reaches the contrast level's `text:` |
  | `hct(hue, chroma, tone)` | an input's default | that color |
  | `grey()`, `tinted(input, chroma: c)` | the neutral | pure grey, or `input`'s hue at chroma `c` |
  """

  def input, do: :input
  def tone(tone, opts \\ []), do: {:tone, tone, opts}
  def neutral_tone(tone), do: {:neutral_tone, tone}
  def from(anchor, steps), do: {:from, anchor, steps}
  def reach(level, opts), do: {:reach, level, opts}
  def light_or_reach(level, opts), do: {:light_or_reach, level, opts}
  def derive(input, opts \\ []), do: {:derive, input, opts}
  def hct(hue, chroma, tone), do: {:hct, hue, chroma, tone}
  def grey, do: :grey
  def tinted(input, opts), do: {:tinted, input, opts}

  @doc false
  # Whether `value` is a "#RRGGBB" color, upper case, as the targets write it.
  def hex?(value), do: is_binary(value) and Regex.match?(~r/\A#[0-9A-F]{6}\z/, value)

  @doc false
  def name?(name),
    do: is_atom(name) and Regex.match?(~r/\A[a-z][a-z0-9_]*\z/, Atom.to_string(name))

  @doc false
  def fail!(file, line, description),
    do: raise(CompileError, file: file, line: line, description: description)
end
