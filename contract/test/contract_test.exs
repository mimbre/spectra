defmodule Spectra.ContractTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Spectra.Generator.Inputs
  alias Spectra.Generator.Checks
  alias Spectra.Generator.Contract
  alias Spectra.Generator.System

  @contract Spectra.Contract.__contract__()

  test "the roles of color-system.md: 23 fixed, and an on-color per accent too light for white" do
    fixed =
      for d <- @contract.roles,
          d.kind != :on_accents,
          name <- Contract.role_names(%{@contract | roles: [d]}),
          do: name

    assert fixed == [
             :primary,
             :secondary,
             :tertiary,
             :success,
             :warning,
             :error,
             :on_accent,
             :primary_container,
             :secondary_container,
             :tertiary_container,
             :success_container,
             :warning_container,
             :error_container,
             :surface,
             :surface_container_low,
             :surface_container,
             :surface_container_high,
             :surface_bright,
             :on_surface,
             :on_surface_variant,
             :outline,
             :neutral,
             :shadow
           ]

    assert [%{below: 3.0}] = Enum.filter(@contract.roles, &(&1.kind == :on_accents))
  end

  test "the contract holds no colors: every role is a rule" do
    for d <- @contract.roles, value <- [d.light, d.dark], do: refute(is_binary(value))
  end

  test "only primary is required: one color makes a system whose misses are all its own colors'" do
    for primary <- ["#6750A4", "#00696E", "#1A73E8", "#B3261E"] do
      system = System.build(Inputs.new(Spectra.Contract, primary: primary))
      assert length(system.roles) >= 23
      assert [:primary] == for(i <- system.inputs, i.given, do: i.name)
      assert not_their_own(system) == [], "#{primary}: #{messages(not_their_own(system))}"
    end
  end

  test "a near-grey primary gets derived accents that don't look like it" do
    system = System.build(Inputs.new(Spectra.Contract, primary: "#5A636B"))

    for derived <- [:secondary, :tertiary] do
      hex = Enum.find(system.inputs, &(&1.name == derived)).hex
      assert Spectra.Generator.Hct.distance(hex, "#5A636B") >= 5.0
    end

    assert Enum.filter(Checks.errors(system), &(&1.check == :derived)) == []
  end

  # Random inputs of one, two and three colors pass every check, but for the light misses
  # of their own colors, which are the inputs' to accept (section 3): contrast in both
  # modes, completeness, bounds, palette names, and derived accents. An input color
  # outside the default darkest and lightest (tone 13–100) is the inputs' mistake, which
  # the bounds check refuses, so the colors are drawn from tones 15–95.
  property "all inputs of one to three colors pass, but for its own colors' light misses" do
    check all(
            colors <- list_of(color(), min_length: 1, max_length: 3),
            max_runs: 150
          ) do
      inputs = Inputs.new(Spectra.Contract, Enum.zip([:primary, :secondary, :tertiary], colors))
      system = System.build(inputs)
      errors = not_their_own(system)
      assert errors == [], "#{inspect(colors)}: #{messages(errors)}"
    end
  end

  # The errors but a light miss where one of the pair is one of the inputs' own colors.
  defp not_their_own(system) do
    own = for i <- system.inputs, i.given, do: i.hex
    hex = fn role -> light_hex(system, role) end

    for f <- Checks.errors(system),
        not (f.check == :contrast and f[:mode] == :light and
               (hex.(f.role) in own or hex.(f.on) in own)),
        do: f
  end

  defp light_hex(system, role) do
    name = Enum.find(system.roles, &(&1.name == role)).values.light
    Enum.find(system.palette, &(&1.name == name)).hex
  end

  defp messages(errors), do: Enum.map_join(errors, "; ", & &1.message)

  defp color do
    integer(0..0xFFFFFF)
    |> map(&("#" <> (&1 |> Integer.to_string(16) |> String.pad_leading(6, "0"))))
    |> filter(&(Spectra.Generator.Hct.tone(&1) >= 15 and Spectra.Generator.Hct.tone(&1) <= 95))
  end
end
