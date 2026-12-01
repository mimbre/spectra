defmodule Spectra.Generator.Writers.Android do
  @moduledoc """
  A writer for Jetpack Compose: a system's Palette and Roles as one Kotlin file per
  input, `<Type>.kt`, holding `object <Type>` (`Spectra.Generator.Writers`).

  - `<Type>.Palette` holds every color the Roles use, as `Color`, named in
    lowerCamelCase by hue and tone (`blue46`).
  - Each role is a function of the mode, `fun primary(dark: Boolean)`.
  - `colorScheme(dark)` gives Material 3's `ColorScheme` of the Roles, for
    `MaterialTheme(colorScheme = …)`. It fills the slots whose role the system has,
    by Material 3's names: the accent, its on-color (its own, or `on_accent`), its
    container, and the accent as the text on its container for `primary`,
    `secondary`, `tertiary` and `error`; the surfaces, their text and the outline;
    the inverse colors (`inversePrimary` is the other mode's `primary`) and
    `surfaceDim`.

  Options: `package:` (required), the Kotlin package; `type:`.
  """

  alias Spectra.Generator.Contract
  alias Spectra.Generator.Writers

  # Material 3's surface and text slots, and the role each takes.
  @neutral_slots [
    background: :surface,
    on_background: :on_surface,
    surface: :surface,
    on_surface: :on_surface,
    surface_variant: :surface_container_high,
    on_surface_variant: :on_surface_variant,
    surface_bright: :surface_bright,
    surface_container_lowest: :surface,
    surface_container_low: :surface_container_low,
    surface_container: :surface_container,
    surface_container_high: :surface_container_high,
    surface_container_highest: :surface_container_high,
    outline: :outline,
    outline_variant: :outline,
    scrim: :shadow
  ]

  @doc "The header's indent: the file starts at the top level."
  def indent, do: ""

  @doc "The header's comment syntax."
  def comment, do: "//"

  @doc "The Kotlin file of a system: `[{path, body}]`."
  def files(system, opts) do
    opts = Keyword.validate!(opts, [:package, :type])
    package = opts[:package] || raise ArgumentError, "the Android writer needs package:"
    type = Writers.type(system, opts)

    palette =
      Enum.map_join(system.palette, fn c ->
        "        val #{Writers.camel(c.name)} = Color(0xFF#{String.trim_leading(c.hex, "#")})\n"
      end)

    roles =
      Enum.map_join(Writers.groups(system), "\n", fn {group, roles} ->
        "    // #{group}\n" <>
          Enum.map_join(roles, fn r ->
            "    fun #{Writers.camel(r.name)}(dark: Boolean) = if (dark) Palette.#{Writers.camel(r.values.dark)} else Palette.#{Writers.camel(r.values.light)}\n"
          end)
      end)

    body = """
    //
    // Palette and Roles of #{system.name} for Jetpack Compose, light and dark. Each role is
    // a function of the mode; colorScheme(dark) gives them as Material 3's ColorScheme.

    package #{package}

    import androidx.compose.material3.ColorScheme
    import androidx.compose.material3.darkColorScheme
    import androidx.compose.material3.lightColorScheme
    import androidx.compose.ui.graphics.Color

    object #{type} {
        // Every color the Roles use, named by hue and tone.
        object Palette {
    #{palette}    }

    #{roles}
        // Material 3's slots the Roles fill; the others keep Material 3's.
        fun colorScheme(dark: Boolean): ColorScheme =
            if (dark) darkColorScheme(
    #{scheme(system, true)}        ) else lightColorScheme(
    #{scheme(system, false)}        )
    }
    """

    [{"#{type}.kt", body}]
  end

  # `[{slot, role, dark}]` for a mode: each accent slot, each surface slot, then the
  # inverse colors and `surfaceDim`, whose role the system has. `dark` is the mode the
  # slot reads its role in: `inversePrimary` reads the other mode's.
  defp slots(system, dark) do
    roles = MapSet.new(system.roles, & &1.name)
    has? = &MapSet.member?(roles, &1)

    accents =
      for accent <- [:primary, :secondary, :tertiary, :error], has?.(accent) do
        on = Enum.find([Contract.on(accent), :on_accent], has?)
        container = Contract.container(accent)

        [
          {accent, accent},
          {Contract.on(accent), on},
          {container, container},
          {Contract.on(container), if(has?.(container), do: accent)}
        ]
      end

    inverse = [
      inverse_surface: :on_surface,
      inverse_on_surface: :surface,
      inverse_primary: :primary,
      surface_dim: if(dark, do: :surface, else: :surface_container_high)
    ]

    for {slot, role} <- List.flatten(accents) ++ @neutral_slots ++ inverse,
        role && has?.(role),
        do: {slot, role, if(slot == :inverse_primary, do: not dark, else: dark)}
  end

  defp scheme(system, dark),
    do:
      Enum.map_join(slots(system, dark), fn {slot, role, mode} ->
        "            #{Writers.camel(slot)} = #{Writers.camel(role)}(#{mode}),\n"
      end)
end
