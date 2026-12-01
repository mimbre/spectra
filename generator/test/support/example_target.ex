defmodule Spectra.Generator.ExampleTarget do
  @moduledoc false
  # A target for the tests of `mix spectra.gen`: one file per input, its roles' light
  # values. The real targets live in targets/.

  def indent, do: ""

  def files(system) do
    body = Enum.map_join(system.roles, &"# #{&1.name} #{&1.values.light}\n")
    [{"#{system.name}.ex", body}]
  end
end
