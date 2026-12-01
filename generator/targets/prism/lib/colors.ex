defmodule Spectra.Targets.Prism.Colors do
  @moduledoc """
  The Prism target's inputs, Prism's colors as planned on 1 December 2026:
  the key colors blue, gold, coral and grey1, the status colors, and the light
  values Prism has today, which light mode keeps (`Spectra.Generator.Inputs`).
  """
  use Spectra.Generator.Inputs, contract: Spectra.Contract

  # All three accents and the status colors, so the contract derives none. `as:` names
  # the hue in Palette (`blue_51`).
  color :primary, "#4272EF", as: :blue
  color :secondary, "#FFCF60", as: :gold
  color :tertiary, "#FF5E5E", as: :coral
  color :success, "#52BA12", as: :green
  color :warning, "#F28D15", as: :orange
  color :error, "#DB1E1E", as: :red
  neutral grey(), as: :grey

  # grey1: no black anywhere. It is also the fourth key color.
  darkest "#222222"
  lightest "#FFFFFF"

  # Light mode keeps today's values. A color is named by its own tone in its role's hue
  # (#E3EAFD is blue_93); coral's and gold's containers are new, at the lightness of the
  # other tints.
  light primary_container: "#E3EAFD",
        secondary_container: tone(94),
        tertiary_container: tone(94),
        success_container: "#EBFFDF",
        warning_container: "#FFEFDC",
        error_container: "#FFECEC",
        surface_container_low: "#FAFAFA",
        surface_container: "#F6F6F6",
        surface_container_high: "#EEEEEE",
        on_surface_variant: "#999999",
        outline: "#CCCCCC",
        neutral: "#666666"

  # White stays on coral, green and orange in light (dark text there was rejected), so
  # they get no on-color of their own; gold gets grey1.
  white_on [:tertiary, :success, :warning]

  # Light misses Prism keeps: light mode keeps today's values, and no contrast fixes are
  # planned. Ratios rounded down to two decimals. A new miss fails the check, and so
  # does one of these once it passes.
  #
  # White text on the fills.
  accept :on_accent, on: :primary, ratio: 4.29
  accept :on_accent, on: :tertiary, ratio: 2.99
  accept :on_accent, on: :success, ratio: 2.5
  accept :on_accent, on: :warning, ratio: 2.44
  # The accents as text and borders on the page, and in the select's menu (hovered too).
  accept :primary, on: :surface, ratio: 4.29
  accept :primary, on: :surface_bright, ratio: 4.29
  accept :primary, on: :surface_container, ratio: 3.97
  accept :secondary, on: :surface, ratio: 1.46
  accept :tertiary, on: :surface, ratio: 2.99
  accept :success, on: :surface, ratio: 2.5
  accept :warning, on: :surface, ratio: 2.44
  # The accents on their own containers: soft buttons, tags, message bars.
  accept :primary, on: :primary_container, ratio: 3.57
  accept :secondary, on: :secondary_container, ratio: 1.26
  accept :tertiary, on: :tertiary_container, ratio: 2.57
  accept :success, on: :success_container, ratio: 2.37
  accept :warning, on: :warning_container, ratio: 2.16
  accept :error, on: :error_container, ratio: 4.37
  # Placeholders and the incomplete step's number (#999999), borders and the text field
  # prefix's line (#CCCCCC).
  accept :on_surface_variant, on: :surface, ratio: 2.84
  accept :on_surface_variant, on: :surface_container_low, ratio: 2.72
  accept :on_surface_variant, on: :surface_container_high, ratio: 2.45
  accept :outline, on: :surface, ratio: 1.6
  accept :outline, on: :surface_container_low, ratio: 1.53
end
