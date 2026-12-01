defmodule Spectra.Generator.Contrast do
  @moduledoc """
  WCAG 2 contrast: the ratio of two colors' relative luminances, each plus 0.05,
  from 1 to 21. Luminance is CIE Y, as material-color-utilities' `Contrast`
  computes it.
  """

  alias Spectra.Generator.Hct.Color

  @doc "The contrast ratio of two `\"#RRGGBB\"` colors."
  def ratio(a, b) do
    [ya, yb] = Enum.map([a, b], &y/1)
    {lighter, darker} = if ya > yb, do: {ya, yb}, else: {yb, ya}
    (lighter + 5.0) / (darker + 5.0)
  end

  @doc "The ratio rounded down to two decimals, as reports and `accept` write it."
  def rounded(ratio), do: Float.floor(ratio * 100) / 100

  defp y(hex) do
    {_, y, _} = hex |> Color.from_hex() |> Color.xyz()
    y
  end
end
