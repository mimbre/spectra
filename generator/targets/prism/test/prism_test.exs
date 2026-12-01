defmodule Spectra.Targets.PrismTest do
  use ExUnit.Case, async: true

  alias Spectra.Generator.ExampleInputs
  alias Spectra.Generator.Header
  alias Spectra.Generator.System
  alias Spectra.Targets.Prism

  setup_all do
    [{path, body}] = ExampleInputs.__inputs__() |> System.build() |> Prism.files()
    %{path: path, body: body}
  end

  test "one file per inputs module, named after it", %{path: path} do
    assert path == "example_inputs.ex"
  end

  test "Palette first, as colors; then each group of Roles, as aliases", %{body: body} do
    assert body =~ ~s(  group "Palette" do\n    color :teal_30, "#004F53"\n)

    assert body =~
             ~s(  group "Roles: Accents" do\n    # dark: teal_75\n    color :primary, :teal_40\n)

    assert body =~
             ~s(  group "Roles: On accents" do\n    # dark: grey_11\n    color :on_accent, :grey_100\n)

    [palette | roles] = String.split(body, ~s(group "Roles: ))
    assert palette =~ ~s(group "Palette")
    assert length(roles) == 5
    refute Enum.any?(roles, &(&1 =~ ~s(color :teal_40, ")))
  end

  test "indented as the body of Prism's design, and formatted as mix format leaves it",
       %{body: body} do
    source = "defmodule D do\n" <> Header.put(["a.ex"], body, Prism.indent()) <> "end\n"

    formatted =
      IO.iodata_to_binary([Code.format_string!(source, locals_without_parens: [color: 2]), "\n"])

    assert formatted == source
  end
end
