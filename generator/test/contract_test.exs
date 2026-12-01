defmodule Spectra.Generator.ContractTest do
  use ExUnit.Case, async: true

  alias Spectra.Generator.Contract
  alias Spectra.Generator.ExampleContract

  # A contract's inputs and one role, then `body`: the smallest contract that compiles.
  @base """
    inputs do
      accent :primary
      neutral default: grey()
      darkest default: neutral_tone(10)
      lightest default: neutral_tone(100)
    end

    contrast :standard, text: 4.5, muted: 4.5, mark: 3.0
    role :surface, light: :lightest, dark: :darkest
  """

  # The base takes lines 3–11 of the compiled file; `body` starts on line 12.
  defp compile(body, base) do
    module = "Contract#{System.unique_integer([:positive])}"

    Code.compile_string(
      "defmodule #{module} do\n  use Spectra.Generator.Contract\n#{base}#{body}\nend\n",
      "contract.ex"
    )
  end

  defp assert_compile_error(body, message, line, base \\ @base) do
    error = assert_raise CompileError, fn -> compile(body, base) end
    assert Exception.message(error) =~ message
    assert error.line == line
  end

  test "a contract compiles into plain data" do
    contract = ExampleContract.__contract__()
    assert contract.file =~ "test/support/example_contract.ex"
    assert contract.accents == [:primary, :secondary, :error]
    assert [%{name: :standard, text: 4.5, muted: 4.5, mark: 3.0}] = contract.contrast

    assert %{name: :primary, kind: :accent, default: nil} = hd(contract.inputs)

    assert %{kind: :status, default: {:hct, 25, 84, 40}, harmonize: :primary} =
             Enum.find(contract.inputs, &(&1.name == :error))

    assert %{kind: :accents, group: "Accents", light: :input, dark: {:tone, 75, _}} =
             Enum.find(contract.roles, &(&1.kind == :accents))

    assert [%{kind: :text, role: :on, on: [:accent]} | _] =
             Enum.find(contract.components, &(&1.name == :button)).pairs
  end

  test "every role a contract can have, the possible on-colors included" do
    assert Contract.role_names(ExampleContract.__contract__()) == [
             :primary,
             :secondary,
             :error,
             :on_accent,
             :on_primary,
             :on_secondary,
             :on_error,
             :primary_container,
             :secondary_container,
             :error_container,
             :surface,
             :surface_container,
             :on_surface,
             :on_surface_variant,
             :outline
           ]
  end

  test "a name that isn't a snake_case atom fails" do
    assert_compile_error(
      "  role :Surface2, light: :lightest, dark: :darkest",
      "name must be a snake_case atom",
      12
    )
  end

  test "a role declared twice fails at the second" do
    assert_compile_error(
      "  role :surface, light: :lightest, dark: :darkest",
      "role :surface is declared twice",
      12
    )
  end

  test "an unknown option fails and names it" do
    assert_compile_error(
      "  role :x, light: :lightest, dark: :darkest, mode: :high",
      "unknown option :mode",
      12
    )
  end

  test "every role has a value per mode" do
    assert_compile_error("  role :x, light: :lightest", "missing dark:", 12)
  end

  test "a contract holds no colors" do
    assert_compile_error(
      ~s(  role :x, light: "#FFFFFF", dark: :darkest),
      "a contract holds no colors",
      12
    )
  end

  test "tone/1 reads an accent's palette, so not in a plain role" do
    assert_compile_error(
      "  role :x, light: tone(90), dark: :darkest",
      "use neutral_tone/1 here",
      12
    )
  end

  test "light_or_reach is a dark value only" do
    assert_compile_error(
      "  role :x, light: light_or_reach(:text, on: :surface), dark: :darkest",
      "light_or_reach is a dark value only",
      12
    )
  end

  test "a rule names only roles declared before it" do
    assert_compile_error(
      "  role :x, light: reach(:text, on: :page), dark: :darkest",
      "on: names roles declared before it, got [:page]",
      12
    )
  end

  test "an input belongs inside inputs" do
    assert_compile_error("  accent :secondary", "declare inputs inside inputs do", 12)
  end

  test "derive names an accent declared before it" do
    base =
      String.replace(
        @base,
        "accent :primary",
        "accent :primary\n    accent :x, default: derive(:nope)"
      )

    assert_compile_error(
      "",
      "derive: names an accent input declared before it, got :nope",
      5,
      base
    )
  end

  test "a contract needs its neutral, darkest and lightest" do
    base = String.replace(@base, "    darkest default: neutral_tone(10)\n", "")
    error = assert_raise CompileError, fn -> compile("", base) end
    assert Exception.message(error) =~ "the contract has no darkest input"
  end

  test "a component names roles only, never a palette color" do
    assert_compile_error(
      "  component :card do\n    text :blue_51, on: :surface\n  end",
      ":blue_51 is not a role declared before it; components name roles only",
      13
    )
  end

  test "an accent placeholder needs each_accent" do
    assert_compile_error(
      "  component :card do\n    text :accent, on: :surface\n  end",
      ":accent stands for an accent only in a component with each_accent: true",
      13
    )
  end

  test "a pair belongs in a component" do
    assert_compile_error("  text :surface, on: :surface", "a pair belongs in a component", 12)
  end

  test "groups don't nest" do
    assert_compile_error(
      ~s(  group "A" do\n    group "B" do\n      role :x, light: :lightest, dark: :darkest\n    end\n  end),
      "blocks don't nest",
      13
    )
  end

  test "tone options belong to their declaration" do
    assert_compile_error(
      "  accents [:primary], light: input(), dark: tone(75, until: :text, step: -5)",
      "option :until, :step isn't allowed here",
      12
    )
  end

  test "containers need the accents first" do
    assert_compile_error(
      "  containers light: tone(90), dark: tone(30)",
      "containers: declare the accents before it",
      12
    )
  end

  test "input defaults are rules too: a contract holds no colors" do
    base =
      String.replace(@base, "darkest default: neutral_tone(10)", ~s(darkest default: "#1E1E1E"))

    error = assert_raise CompileError, fn -> compile("", base) end

    assert Exception.message(error) =~
             "darkest :darkest: default: is neutral_tone(t); a contract holds no colors"
  end

  test ":on needs on_accents before it" do
    assert_compile_error(
      "  accents [:primary], light: input(), dark: tone(75)\n  component :b, each_accent: true do\n    text :on, on: :accent\n  end",
      ":on stands for an accent's on-color; declare on_accents before it",
      14
    )
  end

  test ":on outside each_accent is drawn on accents only" do
    assert_compile_error(
      "  accents [:primary], light: input(), dark: tone(75)\n  role :on_accent, light: :lightest, dark: :darkest\n  on_accents below: 3.0, otherwise: :on_accent, light: :darkest, dark: :darkest\n  component :b do\n    text :on, on: [:primary, :surface]\n  end",
      ":on here is each accent's on-color, so on: names accents only",
      16
    )
  end

  test "a status can't harmonize toward an accent derived with apart:" do
    base =
      String.replace(
        @base,
        "    accent :primary\n",
        "    accent :primary\n    accent :secondary, default: derive(:primary, tone: 40, apart: 5.0)\n    status :success, default: hct(140, 50, 40), harmonize: :secondary\n"
      )

    assert_compile_error("", "they would read each other in a circle", 6, base)
  end

  test "the neutral can't be tinted toward a derived accent" do
    base =
      @base
      |> String.replace(
        "    accent :primary\n",
        "    accent :primary\n    accent :secondary, default: derive(:primary, tone: 40)\n"
      )
      |> String.replace(
        "neutral default: grey()",
        "neutral default: tinted(:secondary, chroma: 4)"
      )

    assert_compile_error("", "they would read each other in a circle", 6, base)
  end

  test "on_accents names the on-color the other accents take" do
    assert_compile_error(
      "  accents [:primary], light: input(), dark: tone(75)\n  on_accents below: 3.0, light: :darkest, dark: :darkest",
      "otherwise: names the on-color declared before it",
      13
    )
  end
end
