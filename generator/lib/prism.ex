defmodule Spectra.Generator.Prism do
  @moduledoc """
  The Prism target: a brand's Palette and Roles in the DSL of Prism's design
  (`Prism.Generator.Schema`), to paste into Prism's `design/lib/tokens.ex` over
  its color groups. One file per brand, `<brand>.ex`.

  - Palette is a group of `color :teal_40, "#00696E"`, first, because a Prism
    alias must come after the color it names.
  - Each group of Roles is a group of aliases, `color :primary, :blue_51`, with
    the role's dark value in a comment: Prism's colors have one value, so the
    light one, until its schema has modes.
  - Names are the system's, snake_case as Prism's are; Prism's web target
    writes them with `-` (`bg-teal-40`), Swift and Kotlin in camelCase.

  The file is a fragment, not a module: indented as the body of Prism's design
  module, and formatted as `mix format` leaves it there (a comment goes above
  its line).
  """

  require EEx

  @template Path.join(__DIR__, "prism/colors.ex.eex")
  @external_resource @template
  EEx.function_from_file(:defp, :render, @template, [:assigns])

  @doc "The header's indent: the file is the body of Prism's design module."
  def indent, do: "  "

  @doc "The files of the Prism target for a system: `[{path, body}]`."
  def files(system) do
    groups =
      system.roles
      |> Enum.chunk_by(& &1.group)
      |> Enum.map(&{hd(&1).group, &1})

    body =
      render(
        title: system.brand |> Atom.to_string() |> Macro.camelize(),
        palette: system.palette,
        groups: groups
      )

    [{"#{system.brand}.ex", body}]
  end
end
