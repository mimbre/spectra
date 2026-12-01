defmodule Spectra.Generator.ExampleContract do
  @moduledoc false
  # A small contract that uses every rule, for the generator's tests. Spectra's own
  # contract lives in contract/.
  use Spectra.Generator.Contract

  inputs do
    accent :primary
    accent :secondary, default: derive(:primary, turn: 120, chroma: 36)
    status :error, default: hct(25, 84, 40), harmonize: :primary
    neutral default: grey()
    darkest default: neutral_tone(10)
    lightest default: neutral_tone(100)
  end

  contrast :standard, text: 4.5, muted: 4.5, mark: 3.0

  group "Accents" do
    accents [:primary, :secondary, :error],
      light: input(),
      dark: tone(75, keep_from: 80, apart: {5.0, 70, 80})
  end

  group "On accents" do
    role :on_accent, light: :lightest, dark: :darkest
    on_accents below: 3.0, otherwise: :on_accent, light: :darkest, dark: :darkest
  end

  group "Containers" do
    containers light: tone(90), dark: tone(30, until: :text, step: -5)
  end

  group "Surfaces" do
    role :surface, light: :lightest, dark: :darkest
    role :surface_container, light: neutral_tone(96), dark: from(:darkest, 4)
  end

  group "Text" do
    role :on_surface, light: :darkest, dark: neutral_tone(90)

    role :on_surface_variant,
      light: reach(:muted, on: [:surface, :surface_container]),
      dark: light_or_reach(:muted, on: [:surface, :surface_container])

    role :outline, light: reach(:mark, on: :surface), dark: reach(:mark, on: :surface)
  end

  component :button, each_accent: true do
    text :on, on: :accent
    text :accent, on: :surface
    text :accent, on: :container
  end

  component :checkbox do
    mark :on, on: :primary
  end

  component :field do
    text :on_surface, on: :surface
    muted :on_surface_variant, on: [:surface, :surface_container]
    mark :outline, on: :surface
  end
end
