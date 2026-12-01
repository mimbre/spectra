defmodule Spectra.Brands.EyraTest do
  use ExUnit.Case, async: true

  alias Spectra.Generator.Checks
  alias Spectra.Generator.System

  setup_all do
    %{system: System.build(Spectra.Brands.Eyra.__brand__())}
  end

  # eyra-colors.md section 2: Palette, 38 colors over 7 hues. One departs from it: the
  # dark border is grey_47, not grey_46, because it must reach 3:1 on the text field
  # prefix's fill (grey_15) too, not only on the page; grey_46 has 2.92 there.
  @palette [
    blue_30: "#003DA9",
    blue_51: "#4272EF",
    blue_75: "#A0B6FF",
    blue_93: "#E3EAFD",
    gold_30: "#5B4300",
    gold_85: "#FFCF60",
    gold_94: "#FFECC9",
    coral_25: "#7D0012",
    coral_62: "#FF5E5E",
    coral_70: "#FF8984",
    coral_94: "#FFE9E7",
    green_30: "#1E5200",
    green_67: "#52BA12",
    green_75: "#67D02E",
    green_98: "#EBFFDF",
    orange_30: "#6C3A00",
    orange_68: "#F28D15",
    orange_75: "#FFA44A",
    orange_95: "#FFEFDC",
    red_30: "#930008",
    red_47: "#DB1E1E",
    red_80: "#FFB4AA",
    red_95: "#FFECEC",
    grey_13: "#222222",
    grey_15: "#262626",
    grey_17: "#2A2A2A",
    grey_20: "#303030",
    grey_24: "#393939",
    grey_43: "#666666",
    grey_47: "#6F6F6F",
    grey_63: "#999999",
    grey_80: "#C6C6C6",
    grey_82: "#CCCCCC",
    grey_90: "#E2E2E2",
    grey_94: "#EEEEEE",
    grey_97: "#F6F6F6",
    grey_98: "#FAFAFA",
    grey_100: "#FFFFFF"
  ]

  # eyra-colors.md section 3: Roles, light → dark.
  @roles [
    primary: {:blue_51, :blue_75},
    secondary: {:gold_85, :gold_85},
    tertiary: {:coral_62, :coral_70},
    success: {:green_67, :green_75},
    warning: {:orange_68, :orange_75},
    error: {:red_47, :red_80},
    on_accent: {:grey_100, :grey_13},
    on_secondary: {:grey_13, :grey_13},
    primary_container: {:blue_93, :blue_30},
    secondary_container: {:gold_94, :gold_30},
    tertiary_container: {:coral_94, :coral_25},
    success_container: {:green_98, :green_30},
    warning_container: {:orange_95, :orange_30},
    error_container: {:red_95, :red_30},
    surface: {:grey_100, :grey_13},
    surface_container_low: {:grey_98, :grey_15},
    surface_container: {:grey_97, :grey_17},
    surface_container_high: {:grey_94, :grey_20},
    surface_bright: {:grey_100, :grey_24},
    on_surface: {:grey_13, :grey_90},
    on_surface_variant: {:grey_63, :grey_63},
    outline: {:grey_82, :grey_47},
    neutral: {:grey_43, :grey_80},
    shadow: {:grey_13, :grey_13}
  ]

  test "Eyra gives every accent and status color, so none is derived", %{system: s} do
    given = for i <- s.inputs, i.given, do: i.name

    assert given == [
             :primary,
             :secondary,
             :tertiary,
             :success,
             :warning,
             :error,
             :neutral,
             :darkest,
             :lightest
           ]
  end

  test "the Palette of eyra-colors.md (but the dark border)", %{system: s} do
    assert Enum.map(s.palette, &{&1.name, &1.hex}) == @palette
    assert {s.darkest, s.lightest} == {:grey_13, :grey_100}
  end

  test "the Roles of eyra-colors.md, light and dark (but the dark border)", %{system: s} do
    assert Enum.map(s.roles, &{&1.name, {&1.values.light, &1.values.dark}}) == @roles
  end

  test "the checks pass; dark has no misses", %{system: s} do
    assert Checks.errors(s) == []
    refute Enum.any?(s.findings, &(&1.mode == :dark))
  end

  # eyra-colors.md section 3 lists white on coral, green and orange, placeholders and
  # borders; the components' pairs add white on blue and blue on white (4.29), the
  # accents as text on the page and on their own containers, the text field prefix's
  # line, and the incomplete step's number.
  test "the light misses Eyra keeps, each accepted with its ratio", %{system: s} do
    accepted =
      for %{severity: :accepted} = f <- s.findings, uniq: true, do: {f.role, f.on, f.ratio}

    assert {:on_accent, :tertiary, 2.99} in accepted
    assert {:on_accent, :success, 2.5} in accepted
    assert {:on_accent, :warning, 2.44} in accepted
    assert {:on_accent, :primary, 4.29} in accepted
    assert {:on_surface_variant, :surface, 2.84} in accepted
    assert {:outline, :surface, 1.6} in accepted
    assert length(accepted) == length(Spectra.Brands.Eyra.__brand__().accept)
  end
end
