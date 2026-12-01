defmodule Spectra.PrismCheck.PasteTest do
  use ExUnit.Case, async: true

  # Every file the Prism target writes (generator/targets/prism/out/, gitignored: run
  # `mix spectra.gen` in generator/ first), in a design of its own, as Prism's tokens.ex
  # would hold it.
  @pattern Path.expand("../../out/*.ex", __DIR__)

  test "the Prism target wrote files: run mix spectra.gen in generator/ first" do
    assert Path.wildcard(@pattern) != []
  end

  for path <- Path.wildcard(@pattern) do
    @path path

    test "#{Path.basename(path)} compiles in Prism's schema, formatted, and every target takes it" do
      body = File.read!(@path)
      name = "Spectra.PrismCheck.#{Macro.camelize(Path.basename(@path, ".ex"))}"

      source = """
      defmodule #{name} do
        use Prism.Generator.Schema

        web prefix: "prism", fonts_url: "../fonts"
        swift module: "Prism"
        kotlin package: "org.example.prism", name: "Prism"

      #{body}end
      """

      # As `mix format` leaves it in Prism's design, whose DSL takes no parentheses.
      dsl = [web: 1, swift: 1, kotlin: 1, color: 2]

      assert IO.iodata_to_binary([Code.format_string!(source, locals_without_parens: dsl), "\n"]) ==
               source

      [{module, _}] = Code.compile_string(source, @path)
      schema = module.__schema__()
      colors = for %{kind: :color} = t <- schema.tokens, do: t
      assert Enum.any?(colors, &is_binary(&1.value)) and Enum.any?(colors, &is_atom(&1.value))

      for target <- [
            Prism.Generator.Web,
            Prism.Generator.DesignTools,
            Prism.Generator.Swift,
            Prism.Generator.Kotlin
          ] do
        assert target.files(schema) != [], inspect(target)
      end
    end
  end
end
