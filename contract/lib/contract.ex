defmodule Spectra.Contract do
  @moduledoc """
  The color system, without its colors: its inputs (the key colors), the contrast a pair
  needs, the Roles and how each is derived per mode, and the pairs the
  Components draw. It implements the color system written for Prism
  (2026-12-01-color-system.md); the section numbers below are that document's.

  A target's inputs (`Spectra.Generator.Inputs`) give the colors. What they leave
  out, the defaults give, so one color is enough.
  """
  use Spectra.Generator.Contract

  # The inputs (section 1). Only `primary` is required. The colors the contract
  # makes sit at tone 40, as M3's do: white text reads on them, they read as text on the
  # page and on their tone-90 containers. A derived accent that would look like another
  # accent or status color (a near-grey primary) goes darker until it doesn't. The status
  # colors are fixed hues, turned toward primary (M3's harmonize).
  inputs do
    accent :primary
    accent :secondary, default: derive(:primary, chroma: 16, tone: 40, apart: 5.0)
    accent :tertiary, default: derive(:primary, turn: 60, chroma: 24, tone: 40, apart: 5.0)
    status :success, default: hct(140, 50, 40), harmonize: :primary
    status :warning, default: hct(60, 60, 40), harmonize: :primary
    status :error, default: hct(25, 84, 40), harmonize: :primary
    neutral default: grey()
    darkest default: neutral_tone(13)
    lightest default: neutral_tone(100)
  end

  # The ratios each kind of pair needs (section 5's standard level). High contrast comes
  # later, as a second level.
  contrast :standard, text: 4.5, muted: 4.5, mark: 3.0

  # Light: the inputs' colors as given (section 3). Dark (section 4): tone 75; from 80 up
  # an accent keeps its value; two that land within ΔE 5 of each other move apart, the
  # earlier to 70 and the later to 80.
  group "Accents" do
    accents [:primary, :secondary, :tertiary, :success, :warning, :error],
      light: input(),
      dark: tone(75, keep_from: 80, apart: {5.0, 70, 80})
  end

  # One on-color for every accent; an accent white text has under 3:1 on gets its own,
  # the darkest color. In dark, dark text on the lighter fills.
  group "On accents" do
    role :on_accent, light: :lightest, dark: :darkest
    on_accents below: 3.0, otherwise: :on_accent, light: :darkest, dark: :darkest
  end

  # Soft fills; the accent is the text on them. Dark: tone 30, darker 5 at a time until
  # the accent reads on it.
  group "Containers" do
    containers light: tone(90), dark: tone(30, until: :text, step: -5)
  end

  # The page, quiet fills and raised surfaces. Dark: the darkest color, then a few tones
  # lighter each.
  group "Surfaces" do
    role :surface, light: :lightest, dark: :darkest
    role :surface_container_low, light: neutral_tone(98), dark: from(:darkest, 2)
    role :surface_container, light: neutral_tone(96), dark: from(:darkest, 4)
    role :surface_container_high, light: neutral_tone(94), dark: from(:darkest, 7)
    role :surface_bright, light: :lightest, dark: from(:darkest, 11)
  end

  # Body text, muted text and placeholders, borders. `reach`: the neutral tone nearest the
  # page that still reaches the ratio on every surface the components draw it on.
  group "Text and lines" do
    role :on_surface, light: :darkest, dark: neutral_tone(90)

    role :on_surface_variant,
      light: reach(:muted, on: [:surface, :surface_container_low, :surface_container_high]),
      dark:
        light_or_reach(:muted, on: [:surface, :surface_container_low, :surface_container_high])

    role :outline,
      light: reach(:mark, on: [:surface, :surface_container_low]),
      dark: reach(:mark, on: [:surface, :surface_container_low])
  end

  group "Other" do
    role :neutral, light: neutral_tone(40), dark: neutral_tone(80)
    role :shadow, light: :darkest, dark: :darkest
  end

  # What each component draws, so the check knows every pair (section 9): every color
  # pair in Prism's components (design/lib/components.ex), in roles. In a component for
  # each accent, :accent, :on and :container stand for every accent, its on-color and its
  # container. Left out: disabled looks (WCAG asks no contrast of them), the image
  # picker's empty preview (no text or mark), and the inverse looks, which sit on the
  # app's own dark or colored background, not on a role.
  component :button, each_accent: true do
    # filled
    text :on, on: :accent
    # plain, link and text buttons
    text :accent, on: :surface
    # the outlined button's border
    mark :accent, on: :surface
    # soft
    text :accent, on: :container
  end

  component :neutral_button do
    # filled: the page's color on the text color
    text :surface, on: :on_surface
    # plain, link, text and outlined
    text :on_surface, on: :surface
    mark :on_surface, on: :surface
  end

  component :text_field do
    text :on_surface, on: :surface
    # the placeholder
    muted :on_surface_variant, on: :surface
    mark :outline, on: :surface
    # the prefix: its text and placeholder on its fill, and its line at the end
    text :on_surface, on: :surface_container_low
    muted :on_surface_variant, on: :surface_container_low
    mark :outline, on: :surface_container_low
    # focused, and invalid (Prism draws warning there today)
    mark :primary, on: :surface
    mark :warning, on: :surface
    mark :error, on: :surface
  end

  component :field do
    # the label: plain, focused, invalid; the error message
    text :on_surface, on: :surface
    text :primary, on: :surface
    text :warning, on: :surface
    text :error, on: :surface
  end

  component :select do
    # options in the menu, hovered, and the selected one, hovered too
    text :on_surface, on: [:surface_bright, :surface_container]
    text :primary, on: [:surface_bright, :surface_container]
  end

  component :checkbox do
    mark :outline, on: :surface
    mark :primary, on: :surface
    # the check mark: primary's on-color
    mark :on, on: :primary
  end

  component :radio do
    mark :outline, on: :surface
    mark :primary, on: :surface
    text :on_surface, on: :surface
  end

  component :spinner do
    mark :primary, on: :surface
    # with a progress value: the arc on its track
    mark :primary, on: :surface_container_high
  end

  component :tag, each_accent: true do
    text :accent, on: :container
  end

  component :neutral_tag do
    # on a 20% grey over the page today, nearest surface_container_high
    text :neutral, on: :surface_container_high
  end

  component :message_bar, each_accent: true do
    text :accent, on: :container
  end

  component :step_indicator do
    # incomplete: the number on its fill
    muted :on_surface_variant, on: :surface_container_high
    # current and complete: the on-color of primary and of success
    text :on, on: [:primary, :success]
  end
end
