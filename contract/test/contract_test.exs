defmodule Spectra.ContractTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Spectra.Generator.Brand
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

  test "only primary is required: one color makes a complete system that passes in dark" do
    system = System.build(Brand.new(Spectra.Contract, primary: "#6750A4"))
    assert Enum.filter(Checks.errors(system), &(Map.get(&1, :mode) != :light)) == []
    assert length(system.roles) >= 23
    assert [:primary] == for(i <- system.inputs, i.given, do: i.name)
  end

  # Random brands of one, two and three colors: every scheme passes contrast in dark,
  # has every role in every mode, and stays within its darkest and lightest color (section
  # 9). Light is the brand's, so its misses are the brand's to accept. A brand color
  # outside the default darkest and lightest (tone 13–100) is the brand's mistake, which
  # the bounds check refuses, so the colors are drawn from tones 15–95.
  property "every brand of one to three colors passes dark, completeness and bounds" do
    check all(
            colors <- list_of(color(), min_length: 1, max_length: 3),
            max_runs: 150
          ) do
      brand = Brand.new(Spectra.Contract, Enum.zip([:primary, :secondary, :tertiary], colors))
      system = System.build(brand)

      errors =
        system
        |> Checks.errors()
        |> Enum.filter(&(&1.check in [:completeness, :bounds] or Map.get(&1, :mode) == :dark))

      assert errors == [], "#{inspect(colors)}: #{Enum.map_join(errors, "; ", & &1.message)}"
    end
  end

  defp color do
    integer(0..0xFFFFFF)
    |> map(&("#" <> (&1 |> Integer.to_string(16) |> String.pad_leading(6, "0"))))
    |> filter(&(Spectra.Generator.Hct.tone(&1) >= 15 and Spectra.Generator.Hct.tone(&1) <= 95))
  end
end
