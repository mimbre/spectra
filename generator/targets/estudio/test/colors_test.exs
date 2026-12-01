defmodule Spectra.Targets.Estudio.ColorsTest do
  use ExUnit.Case, async: true

  alias Spectra.Generator.Checks
  alias Spectra.Generator.System

  setup_all do
    %{system: System.build(Spectra.Targets.Estudio.Colors.__inputs__())}
  end

  # The Palette Estudio's colors build: 40 colors over 7 hues.
  @palette [
    teal_30: "#004E5A",
    teal_47: "#157A8A",
    teal_75: "#71C5D6",
    teal_96: "#E3F8FB",
    amber_30: "#633F00",
    amber_47: "#9A6400",
    amber_75: "#EEAC4D",
    amber_96: "#FFF4BD",
    plum_30: "#702777",
    plum_39: "#8A3F8F",
    plum_75: "#F19AF2",
    plum_90: "#FFD6FB",
    green_30: "#005312",
    green_46: "#2E7D32",
    green_75: "#7ACB76",
    green_95: "#C8FFBF",
    orange_25: "#6C2300",
    orange_40: "#A43D09",
    orange_70: "#FF8C5D",
    orange_90: "#FFDBCE",
    red_30: "#93000E",
    red_44: "#C62828",
    red_80: "#FFB4AC",
    red_92: "#FFE2DE",
    grey_13: "#222222",
    grey_15: "#262626",
    grey_17: "#2A2A2A",
    grey_20: "#303030",
    grey_24: "#393939",
    grey_40: "#5E5E5E",
    grey_45: "#6A6A6A",
    grey_47: "#6F6F6F",
    grey_59: "#8E8E8E",
    grey_63: "#989898",
    grey_80: "#C6C6C6",
    grey_90: "#E2E2E2",
    grey_94: "#EEEEEE",
    grey_96: "#F3F3F3",
    grey_98: "#F9F9F9",
    grey_100: "#FFFFFF"
  ]

  # Estudio's Roles, light → dark.
  @roles [
    primary: {:teal_47, :teal_75},
    secondary: {:amber_47, :amber_75},
    tertiary: {:plum_39, :plum_75},
    success: {:green_46, :green_75},
    warning: {:orange_40, :orange_70},
    error: {:red_44, :red_80},
    on_accent: {:grey_100, :grey_13},
    primary_container: {:teal_96, :teal_30},
    secondary_container: {:amber_96, :amber_30},
    tertiary_container: {:plum_90, :plum_30},
    success_container: {:green_95, :green_30},
    warning_container: {:orange_90, :orange_25},
    error_container: {:red_92, :red_30},
    surface: {:grey_100, :grey_13},
    surface_container_low: {:grey_98, :grey_15},
    surface_container: {:grey_96, :grey_17},
    surface_container_high: {:grey_94, :grey_20},
    surface_bright: {:grey_100, :grey_24},
    on_surface: {:grey_13, :grey_90},
    on_surface_variant: {:grey_45, :grey_63},
    outline: {:grey_59, :grey_47},
    neutral: {:grey_40, :grey_80},
    shadow: {:grey_13, :grey_13}
  ]

  # Every value Estudio's colors build is here, so a change to one shows in a pull
  # request: the generated Swift and Kotlin files are not kept in git.

  test "Estudio gives every accent and status color, so the contract makes none",
       %{system: s} do
    given = for i <- s.inputs, i.given, do: i.name
    assert given == [:primary, :secondary, :tertiary, :success, :warning, :error, :neutral]
  end

  test "the Palette", %{system: s} do
    assert Enum.map(s.palette, &{&1.name, &1.hex}) == @palette
    assert {s.darkest, s.lightest} == {:grey_13, :grey_100}
  end

  test "the Roles, light and dark", %{system: s} do
    assert Enum.map(s.roles, &{&1.name, {&1.values.light, &1.values.dark}}) == @roles
  end

  # White reads on every accent, so none gets an on-color of its own; each accent reads
  # on the page and on its own container, in light and dark.
  test "the checks pass with no misses, light or dark", %{system: s} do
    assert Checks.errors(s) == []
    assert s.findings == []
  end
end
