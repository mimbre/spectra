defmodule Spectra.Generator.InputsTest do
  use ExUnit.Case, async: true

  alias Spectra.Generator.Inputs
  alias Spectra.Generator.ExampleInputs
  alias Spectra.Generator.ExampleContract

  # `body` starts on line 3 of the compiled file.
  defp compile(body) do
    module = "Inputs#{System.unique_integer([:positive])}"

    Code.compile_string(
      "defmodule #{module} do\n  use Spectra.Generator.Inputs, contract: Spectra.Generator.ExampleContract\n#{body}\nend\n",
      "inputs.ex"
    )
  end

  defp assert_compile_error(body, message, line) do
    error = assert_raise CompileError, fn -> compile(body) end
    assert Exception.message(error) =~ message
    assert error.line == line
  end

  @primary ~s(  color :primary, "#00696E"\n)

  test "inputs compile into plain data" do
    inputs = ExampleInputs.__inputs__()
    assert inputs.name == :example_inputs
    assert inputs.contract == ExampleContract

    assert [%{input: :primary, hex: "#00696E", as: :teal}, %{input: :error, as: :yellow}] =
             inputs.colors

    assert inputs.neutral == %{value: :grey, as: :grey}
    assert inputs.darkest == "#1E1E1E" and inputs.lightest == nil
    assert inputs.light == [primary_container: "#CCF0F0"]
    assert %{role: :error, on: :surface, ratio: 1.58} in inputs.accept
  end

  test "the inputs give the contract's required inputs" do
    error = assert_raise CompileError, fn -> compile(~s(  darkest "#1E1E1E")) end
    assert Exception.message(error) =~ "the inputs give no primary; the contract requires it"
  end

  test "a color names an input of the contract" do
    assert_compile_error(
      @primary <> ~s(  color :highlight, "#F2C94C"),
      "not an accent or status input",
      4
    )
  end

  test "colors are upper-case #RRGGBB" do
    assert_compile_error(
      ~s(  color :primary, "#00696e"),
      ~s[write colors as "#RRGGBB" (upper case)],
      3
    )
  end

  test "a kept light value names a role of the contract" do
    assert_compile_error(
      @primary <> ~s(  light page: "#FFFFFF"),
      "light: :page is not a role of the contract",
      4
    )
  end

  test "an accept names roles of the contract" do
    assert_compile_error(
      @primary <> "  accept :primary, on: :page, ratio: 2.0",
      ":page is not a role of the contract",
      4
    )
  end

  test "white_on names accents" do
    assert_compile_error(
      @primary <> "  white_on [:surface]",
      "white_on: names accents of the contract",
      4
    )
  end

  test "two hues with one name fail" do
    error =
      assert_raise CompileError, fn ->
        compile(~s(  color :primary, "#00696E", as: :teal\n  color :error, "#F2C94C", as: :teal))
      end

    assert Exception.message(error) =~ "two hues are named :teal"
  end

  test "new/2 makes inputs from plain values, checked the same way" do
    inputs = Inputs.new(ExampleContract, primary: "#00696E", name: :user)
    assert inputs.name == :user
    assert inputs.colors == [%{input: :primary, hex: "#00696E", as: :primary}]
    assert inputs.file == nil

    assert_raise ArgumentError, ~r/the inputs give no primary/, fn ->
      Inputs.new(ExampleContract, [])
    end

    assert_raise ArgumentError, ~r/write colors as/, fn ->
      Inputs.new(ExampleContract, primary: "teal")
    end
  end

  test "a kept on-color for an accent that keeps white fails" do
    error =
      assert_raise CompileError, fn ->
        compile(@primary <> ~s(  white_on [:primary]\n  light on_primary: "#000000"))
      end

    assert Exception.message(error) =~
             "light: on_primary is kept, but white_on :primary means it has no on_primary"
  end
end
