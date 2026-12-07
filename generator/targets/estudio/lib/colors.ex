defmodule Spectra.Targets.Estudio.Colors do
  @moduledoc """
  The Estudio target's inputs (`Spectra.Generator.Inputs`): Estudio's own palette,
  chosen on 1 December 2026. It takes after the section colors of the midweek meeting
  workbook on wol.jw.org (teal, gold, maroon) without copying them: a teal, an amber
  and a plum, and status colors of the same depth.

  The contract derives the rest: the neutral (grey), the darkest and lightest colors,
  and every dark value but the few kept below.

  Estudio sets its colors by hand today, in `app/Estudio/Theme.swift` (`enum Theme`)
  for iOS and macOS and in `EstudioColors.kt` for Android. This system replaces that
  palette; `name:` names the generated files and types (`EstudioColorSystem`) so they
  sit beside Estudio's own `Theme` and `EstudioColors` until it moves over.
  """
  use Spectra.Generator.Inputs, contract: Spectra.Contract, name: :estudio_color_system

  # Primary: a teal for the tint, links, headings and references (the workbook's
  # "Treasures" teal, deeper and greener than Estudio's blue #4A6DA7 today).
  color :primary, "#157A8A", as: :teal
  # Secondary: an amber; its container is the selected word's yellow (Theme.selectedWord
  # is #FFF1A8 today).
  color :secondary, "#9A6400", as: :amber
  # Tertiary: a plum, apart from error in both modes (a maroon would sit on error's red).
  color :tertiary, "#8A3F8F", as: :plum

  # The status colors, deep enough for white text and to read as text on the page.
  # Warning lands close to amber and error (ΔE 7–9): Estudio shows no warnings today;
  # if it ever does, pair the color with an icon.
  color :success, "#2E7D32", as: :green
  color :warning, "#A43D09", as: :orange
  color :error, "#C62828", as: :red

  neutral grey(), as: :grey

  # Accent containers as washes: each accent's hue at tone 96 (light) and 25 (dark), at
  # a third of the chroma they had (teal #DAF8FF, the selected word's yellow #FFF4BD,
  # plum and the dark tone-25 containers). The user found the saturated containers
  # loud and chose these greyed-out washes on 7 December 2026. Error and success
  # containers are tones of red's and green's own palettes, lighter than tone 90 so
  # each reads on its container (4.35 and 3.96 at tone 90).
  #
  # The light amber a little darker (tone 47 → 45, same hue), so it reads as a label
  # on its wash with a margin (4.50 → 4.84:1); white on it reads better too (5.37:1).
  #
  # The highest surface container a step further down (tone 94 → 92), so a card nested
  # in a `surface_container` card shows. The lower steps stay at the contract's tones:
  # the primary still reads as text on `surface_container` only down to tone 96.
  light secondary: tone(45),
        primary_container: "#EEF4F5",
        secondary_container: "#F9F3E2",
        tertiary_container: "#F9F1F4",
        error_container: tone(92),
        success_container: tone(95),
        surface_container_high: tone(92)

  # Dark surfaces a wider step apart than the contract's 2, 4, 7 and 11 tones above the
  # page, so a card on the page and a card in a card both show. Muted text a few tones
  # lighter than the contract's 66 (on_surface stays at 90), so it reads at 4.5:1 on
  # every dark surface up to `surface_bright` and on each wash (4.27 → 4.83 on teal).
  dark(
    surface_container_low: tone(16),
    surface_container: tone(19),
    surface_container_high: tone(23),
    surface_bright: tone(27),
    on_surface_variant: tone(70),
    primary_container: "#333D40",
    secondary_container: "#453A2B",
    tertiary_container: "#493548"
  )
end
