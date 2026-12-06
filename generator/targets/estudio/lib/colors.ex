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

  # Light containers a little lighter than the contract's tone 90, just enough that each
  # accent reads on its own container (4.5:1), and as saturated as that tone allows, so
  # each reads as a tinted surface rather than a grey: teal at tone 96 with the
  # primary's own hue at full chroma (13 → 18, 4.51), the selected word's yellow
  # #FFF1A8 at 1 tone lighter (4.38 → 4.5), and tones of red's and green's own
  # palettes (4.35 and 3.96 at tone 90). Tertiary at tone 96 too, level with teal and
  # amber, so no container reads stronger than the others.
  #
  # The highest surface container a step further down (tone 94 → 92), so a card nested
  # in a `surface_container` card shows. The lower steps stay at the contract's tones:
  # the primary still reads as text on `surface_container` only down to tone 96.
  light primary_container: "#DAF8FF",
        secondary_container: "#FFF4BD",
        tertiary_container: tone(96),
        error_container: tone(92),
        success_container: tone(95),
        surface_container_high: tone(92)

  # Dark surfaces a wider step apart than the contract's 2, 4, 7 and 11 tones above the
  # page, so a card on the page and a card in a card both show. Dark containers a little
  # darker than tone 30, so a tinted card reads as tinted, not as a block of color.
  dark surface_container_low: tone(16),
       surface_container: tone(19),
       surface_container_high: tone(23),
       surface_bright: tone(27),
       primary_container: tone(25),
       secondary_container: tone(25),
       tertiary_container: tone(25)
end
