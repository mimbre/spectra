# Ported from material-color-utilities 0.4.0 (TypeScript): hct/hct.ts,
# palettes/tonal_palette.ts and blend/blend.ts (harmonize). Copyright 2021 Google LLC.
# Licensed under the Apache License, Version 2.0 (the "License"); you may not use this
# file except in compliance with the License. You may obtain a copy of the License at
# http://www.apache.org/licenses/LICENSE-2.0 (a copy is in LICENSES/Apache-2.0.txt).
# Unless required by applicable law or agreed to in writing, software distributed under
# the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied. See the License for the specific language governing
# permissions and limitations under the License.
#
# Changed for Spectra: ported to Elixir as functions over hex strings; a tonal palette is
# its hue and chroma, so `tone/3` takes those instead of an object with a cache.
defmodule Spectra.Generator.Hct do
  @moduledoc """
  HCT, the color space of Material 3: hue (0–360), chroma, and tone (L*, 0–100),
  ported from Google's material-color-utilities 0.4.0 and checked against it
  (`test/golden/hct.json`).

  Colors are `"#RRGGBB"` strings, upper case, as in a contract and a brand.
  """

  alias Spectra.Generator.Hct.Cam16
  alias Spectra.Generator.Hct.Color
  alias Spectra.Generator.Hct.Solver

  @doc "A color's `{hue, chroma, tone}`."
  def from_hex(hex) do
    rgb = Color.from_hex(hex)
    cam = Cam16.from_rgb(rgb)
    {cam.hue, cam.chroma, Color.lstar(rgb)}
  end

  @doc "The color nearest to `hue`, `chroma` and `tone`, as `\"#RRGGBB\"`."
  def to_hex(hue, chroma, tone), do: hue |> Solver.solve(chroma, tone) |> Color.to_hex()

  @doc "A color's tone, L*."
  def tone(hex), do: hex |> Color.from_hex() |> Color.lstar()

  @doc """
  The color at `tone` in the tonal palette of `hue` and `chroma`, as
  material-color-utilities' `TonalPalette.tone/1`: tone 99 of a yellow is the
  average of 98 and 100.
  """
  def tone(hue, chroma, tone) when tone == 99 do
    if hue >= 105 and hue < 125,
      do: average(to_hex(hue, chroma, 98), to_hex(hue, chroma, 100)),
      else: to_hex(hue, chroma, tone)
  end

  def tone(hue, chroma, tone), do: to_hex(hue, chroma, tone)

  defp average(a, b) do
    [a, b] = Enum.map([a, b], &Color.from_hex/1)
    avg = &Color.js_round((&1.(a) + &1.(b)) / 2)

    Color.from_rgb(avg.(&Color.red/1), avg.(&Color.green/1), avg.(&Color.blue/1))
    |> Color.to_hex()
  end

  @doc """
  `color`'s hue turned toward `toward`'s, by half the difference and at most 15°,
  keeping its chroma and tone (M3's `Blend.harmonize`).
  """
  def harmonize(color, toward) do
    {from_hue, from_chroma, from_tone} = from_hex(color)
    {to_hue, _, _} = from_hex(toward)
    rotation = min(Color.difference_degrees(from_hue, to_hue) * 0.5, 15.0)

    hue =
      Color.sanitize_degrees(from_hue + rotation * Color.rotation_direction(from_hue, to_hue))

    to_hex(hue, from_chroma, from_tone)
  end

  @doc "CAM16-UCS's color difference ΔE between two colors: under about 5 they look alike."
  def distance(a, b),
    do: Cam16.distance(Cam16.from_rgb(Color.from_hex(a)), Cam16.from_rgb(Color.from_hex(b)))
end
