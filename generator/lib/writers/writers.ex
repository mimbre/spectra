defmodule Spectra.Generator.Writers do
  @moduledoc """
  Writers any target can use, for an app's own platforms: `Spectra.Generator.Writers.Apple`
  (SwiftUI) and `Spectra.Generator.Writers.Android` (Jetpack Compose). A target names
  one with its options, `writer: {module, opts}`, and they write a system's Palette and
  Roles, light and dark, one file per input.

  Both take `type:`, the name of the generated type and file. It defaults to the
  input's name in CamelCase (`acme_colors` gives `AcmeColors`), so
  set it only for a target with one input.

  This module holds what they share.
  """

  @doc "The type a writer generates: `opts[:type]`, or the system's name in CamelCase."
  def type(system, opts), do: Keyword.get_lazy(opts, :type, fn -> camelize(system.name) end)

  @doc "A name in lowerCamelCase, as Swift and Kotlin name values: `:blue_46` gives `blue46`."
  def camel(name) do
    <<first::utf8, rest::binary>> = camelize(name)
    String.downcase(<<first::utf8>>) <> rest
  end

  @doc "The roles by group, in the contract's order: `[{group, [role]}]`."
  def groups(system) do
    system.roles
    |> Enum.chunk_by(& &1.group)
    |> Enum.map(&{hd(&1).group, &1})
  end

  @doc "`0xRRGGBB` of a `#RRGGBB` color."
  def hex("#" <> rgb), do: "0x" <> rgb

  defp camelize(name), do: name |> to_string() |> Macro.camelize()
end
