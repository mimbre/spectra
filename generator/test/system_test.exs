defmodule Spectra.Generator.SystemTest do
  use ExUnit.Case, async: true

  alias Spectra.Generator.Inputs
  alias Spectra.Generator.Checks
  alias Spectra.Generator.Contrast
  alias Spectra.Generator.ExampleInputs
  alias Spectra.Generator.ExampleContract
  alias Spectra.Generator.Hct
  alias Spectra.Generator.System

  defp build(values), do: System.build(Inputs.new(ExampleContract, values))

  # A role's color in a mode, as `"#RRGGBB"`.
  defp hex(system, role, mode) do
    name = Enum.find(system.roles, &(&1.name == role)).values[mode]
    Enum.find(system.palette, &(&1.name == name)).hex
  end

  defp role?(system, role), do: Enum.any?(system.roles, &(&1.name == role))

  defp input(system, name), do: Enum.find(system.inputs, &(&1.name == name))

  setup_all do
    %{example: System.build(ExampleInputs.__inputs__())}
  end

  test "the example builds without errors", %{example: s} do
    assert Checks.errors(s) == []
    assert s.name == :example_inputs and s.modes == [:light, :dark] and s.level == :standard
  end

  test "the inputs' colors are kept as given in light", %{example: s} do
    assert hex(s, :primary, :light) == "#00696E"
    assert hex(s, :error, :light) == "#F2C94C"
    assert hex(s, :primary_container, :light) == "#CCF0F0"
    assert hex(s, :surface, :dark) == "#1E1E1E"
  end

  test "a derived accent: the first's hue turned, at the lightest tone white text reads on" do
    s = build(primary: "#00696E")
    secondary = input(s, :secondary)
    refute secondary.given
    {hue, chroma, tone} = Hct.from_hex(secondary.hex)
    {primary_hue, _, _} = Hct.from_hex("#00696E")
    assert_in_delta hue, primary_hue + 120 - 360 * Float.floor((primary_hue + 120) / 360), 2
    assert_in_delta chroma, 36, 2
    assert Contrast.ratio("#FFFFFF", secondary.hex) >= 4.5
    assert Contrast.ratio("#FFFFFF", Hct.tone(hue, chroma, round(tone) + 1)) < 4.5
  end

  test "a status the inputs leave out is the contract's, turned toward primary" do
    s = build(primary: "#00696E")
    default = Hct.to_hex(25, 84, 40)
    assert input(s, :error).hex == Hct.harmonize(default, "#00696E")
    refute input(s, :error).hex == default
  end

  test "dark accents at tone 75; one at 80 or above keeps its value", %{example: s} do
    {hue, chroma, _} = Hct.from_hex("#00696E")
    assert hex(s, :primary, :dark) == Hct.tone(hue, chroma, 75)
    assert hex(s, :error, :dark) == "#F2C94C"
  end

  test "two accents that land close in dark move apart, the earlier to 70, the later to 80" do
    s = build(primary: "#F06060", error: "#D02020")
    {h1, c1, _} = Hct.from_hex("#F06060")
    {h2, c2, _} = Hct.from_hex("#D02020")
    assert hex(s, :primary, :dark) == Hct.tone(h1, c1, 70)
    assert hex(s, :error, :dark) == Hct.tone(h2, c2, 80)
  end

  test "an accent white text doesn't read on gets its own on-color, unless the inputs keep white" do
    s = build(primary: "#00696E", error: "#F2C94C")
    assert role?(s, :on_error) and not role?(s, :on_primary)
    assert hex(s, :on_error, :light) == hex(s, :surface, :dark)

    s = build(primary: "#00696E", error: "#F2C94C", white_on: [:error])
    refute role?(s, :on_error)

    assert Enum.any?(
             Checks.pairs(ExampleContract.__contract__(), [:on_accent]),
             &(&1.role == :on_accent and &1.on == :error)
           )
  end

  test ":on outside each_accent is the on-color of the accent it is drawn on" do
    contract = ExampleContract.__contract__()

    assert %{role: :on_accent} =
             Enum.find(Checks.pairs(contract, [:on_accent]), &(&1.on == :primary))

    assert %{role: :on_primary, components: [:checkbox]} =
             Enum.find(
               Checks.pairs(contract, [:on_accent, :on_primary]),
               &(&1.on == :primary and &1.kind == :mark)
             )

    s = build(primary: "#FFEB3B")
    assert role?(s, :on_primary)
    refute Enum.any?(s.findings, &(&1[:role] == :on_accent and &1[:on] == :primary))
  end

  test "a dark container moves darker, 5 at a time, until the accent reads on it", %{example: s} do
    for accent <- [:primary, :secondary, :error] do
      container = hex(s, :"#{accent}_container", :dark)
      assert Contrast.ratio(hex(s, accent, :dark), container) >= 4.5
      {_, _, tone} = Hct.from_hex(container)
      assert round(tone) in [30, 25, 20, 15]
    end
  end

  test "from(:darkest, n): the neutral n tones from the darkest color", %{example: s} do
    assert hex(s, :surface_container, :dark) == Hct.tone(0, 0, round(Hct.tone("#1E1E1E")) + 4)
  end

  test "reach: the neutral tone nearest the page that reaches the ratio", %{example: s} do
    outline = hex(s, :outline, :light)
    assert Contrast.ratio(outline, "#FFFFFF") >= 3.0
    assert Contrast.ratio(Hct.tone(0, 0, round(Hct.tone(outline)) + 1), "#FFFFFF") < 3.0

    for mode <- [:light, :dark],
        bg <- [:surface, :surface_container],
        do: assert(Contrast.ratio(hex(s, :on_surface_variant, mode), hex(s, bg, mode)) >= 4.5)
  end

  test "light_or_reach keeps the light value where it reads in dark" do
    s = build(primary: "#00696E", light: [on_surface_variant: "#AAAAAA"])
    assert hex(s, :on_surface_variant, :dark) == "#AAAAAA"
  end

  test "dark values the inputs keep replace the contract's, and light stays derived" do
    plain = build(primary: "#00696E")
    s =
      build(
        primary: "#00696E",
        dark: [surface_container: Spectra.Generator.Rules.tone(20), primary_container: "#003035"]
      )

    assert hex(s, :surface_container, :dark) == Hct.tone(0, 0, 20)
    assert hex(s, :primary_container, :dark) == "#003035"
    assert hex(s, :surface_container, :light) == hex(plain, :surface_container, :light)
    assert hex(s, :surface, :dark) == hex(plain, :surface, :dark)
  end

  test "the palette: every color the roles use, named by hue and tone, in input order", %{
    example: s
  } do
    assert Enum.map(s.palette, & &1.name) == [
             :teal_30,
             :teal_40,
             :teal_75,
             :teal_92,
             :secondary_30,
             :secondary_49,
             :secondary_75,
             :secondary_90,
             :yellow_30,
             :yellow_82,
             :yellow_90,
             :grey_11,
             :grey_15,
             :grey_45,
             :grey_47,
             :grey_59,
             :grey_61,
             :grey_90,
             :grey_96,
             :grey_100
           ]

    assert {s.darkest, s.lightest} == {:grey_11, :grey_100}
    assert %{name: :teal_92, hue: :teal, tone: 92, hex: "#CCF0F0"} in s.palette
  end

  test "a light miss the inputs accept is accepted; at another ratio it is an error", %{
    example: s
  } do
    assert %{severity: :accepted, mode: :light, role: :error, on: :surface, ratio: 1.58} =
             Enum.find(s.findings, &(&1.role == :error and &1.on == :surface))

    inputs = %{ExampleInputs.__inputs__() | accept: [%{role: :error, on: :surface, ratio: 1.6}]}
    errors = inputs |> System.build() |> Checks.errors() |> Enum.map(& &1.message)

    assert Enum.any?(
             errors,
             &(&1 =~ "error on surface is 1.58:1, text needs 4.5:1 (button), accepted at 1.6")
           )
  end

  test "an accept for a pair that passes is an error, so the list stays true" do
    inputs = %{
      ExampleInputs.__inputs__()
      | accept:
          ExampleInputs.__inputs__().accept ++ [%{role: :on_surface, on: :surface, ratio: 2.0}]
    }

    errors = inputs |> System.build() |> Checks.errors() |> Enum.map(& &1.message)

    assert errors == [
             "accept on_surface on surface: no component draws a miss there now; remove it"
           ]
  end

  test "dark has no exceptions" do
    # A darkest color so light that dark text on it can't reach the ratio.
    s = build(primary: "#00696E", darkest: "#777777")
    assert Enum.any?(Checks.errors(s), &(&1.check == :contrast and &1.mode == :dark))
  end

  test "bounds: no color outside the darkest and lightest" do
    s = build(primary: "#000080", darkest: "#333333")

    assert Enum.any?(
             Checks.errors(s),
             &(&1.check == :bounds and
                 &1.message =~ "primary_13 #000080 lies outside neutral_21…neutral_100")
           )
  end

  test "palette: one name for two colors fails" do
    s = build(primary: "#00696E", light: [primary_container: "#00696F"])
    assert [%{message: message}] = Enum.filter(Checks.errors(s), &(&1.check == :palette))
    assert message =~ ~r/^primary_40 names #00696[EF] and #00696[EF]$/
  end

  test "a derived accent close to another color fails" do
    secondary = input(build(primary: "#00696E"), :secondary).hex
    s = build(primary: "#00696E", error: secondary)

    assert Enum.any?(
             Checks.errors(s),
             &(&1.check == :derived and &1.message =~ "secondary (derived) is ΔE 0.0 from error")
           )
  end

  test "a generated color takes the inputs' color of the same name, so none is lost" do
    # A primary at tone 90: its container, tone 90 of its palette, would round to its name.
    primary = Hct.to_hex(180, 30, 90.2)
    s = build(primary: primary)
    assert hex(s, :primary, :light) == primary
    assert hex(s, :primary_container, :light) == primary
    refute Enum.any?(Checks.errors(s), &(&1.check == :palette))
  end

  test "a derived accent without tone: reads with the inputs' lightest color as its text" do
    s = build(primary: "#00696E", lightest: "#E0E0E0")
    assert Contrast.ratio("#E0E0E0", input(s, :secondary).hex) >= 4.5
  end

  test "a kept light value for a role the system doesn't have is an error" do
    # Teal takes white text, so it gets no on_primary.
    s = build(primary: "#00696E", light: [on_primary: "#000000"])

    assert [
             %{
               check: :inputs,
               message: "light: on_primary is kept, but the system has no on_primary; remove it"
             }
           ] =
             Enum.filter(Checks.errors(s), &(&1.check == :inputs))
  end
end
