defmodule Spectra.Generator.BrandTest do
  use ExUnit.Case, async: true

  alias Spectra.Generator.Brand
  alias Spectra.Generator.ExampleBrand
  alias Spectra.Generator.ExampleContract

  # `body` starts on line 3 of the compiled file.
  defp compile(body) do
    module = "Brand#{System.unique_integer([:positive])}"

    Code.compile_string(
      "defmodule #{module} do\n  use Spectra.Generator.Brand, contract: Spectra.Generator.ExampleContract\n#{body}\nend\n",
      "brand.ex"
    )
  end

  defp assert_compile_error(body, message, line) do
    error = assert_raise CompileError, fn -> compile(body) end
    assert Exception.message(error) =~ message
    assert error.line == line
  end

  @primary ~s(  color :primary, "#00696E"\n)

  test "a brand compiles into plain data" do
    brand = ExampleBrand.__brand__()
    assert brand.name == :example_brand
    assert brand.contract == ExampleContract

    assert [%{input: :primary, hex: "#00696E", as: :teal}, %{input: :error, as: :yellow}] =
             brand.colors

    assert brand.neutral == %{value: :grey, as: :grey}
    assert brand.darkest == "#1E1E1E" and brand.lightest == nil
    assert brand.light == [primary_container: "#CCF0F0"]
    assert %{role: :error, on: :surface, ratio: 1.58} in brand.accept
  end

  test "a brand gives the contract's required inputs" do
    error = assert_raise CompileError, fn -> compile(~s(  darkest "#1E1E1E")) end
    assert Exception.message(error) =~ "the brand gives no primary; the contract requires it"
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

  test "new/2 makes a brand from plain values, checked the same way" do
    brand = Brand.new(ExampleContract, primary: "#00696E", name: :user)
    assert brand.name == :user
    assert brand.colors == [%{input: :primary, hex: "#00696E", as: :primary}]
    assert brand.file == nil

    assert_raise ArgumentError, ~r/the brand gives no primary/, fn ->
      Brand.new(ExampleContract, [])
    end

    assert_raise ArgumentError, ~r/write colors as/, fn ->
      Brand.new(ExampleContract, primary: "teal")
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
