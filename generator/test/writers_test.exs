defmodule Spectra.Generator.WritersTest do
  use ExUnit.Case, async: true

  alias Spectra.Generator.ExampleInputs
  alias Spectra.Generator.System
  alias Spectra.Generator.Writers.Android
  alias Spectra.Generator.Writers.Apple

  setup_all do
    %{system: System.build(ExampleInputs.__inputs__())}
  end

  describe "Apple" do
    test "one Swift file per input, its type named after the input", %{system: s} do
      assert [{"ExampleInputs.swift", body}] = Apple.files(s, [])
      assert body =~ "\nenum ExampleInputs {\n"
      assert {Apple.indent(), Apple.comment()} == {"", "//"}
    end

    test "type: names the type and the file", %{system: s} do
      assert [{"Colors.swift", body}] = Apple.files(s, type: "Colors")
      assert body =~ "\nenum Colors {\n"
    end

    test "Palette as UInt32 colors; each role a light and dark Color", %{system: s} do
      [{_, body}] = Apple.files(s, [])
      assert body =~ "    enum Palette {\n        static let teal30: UInt32 = 0x004F53\n"

      assert body =~
               "    // Accents\n    static let primary = color(light: Palette.teal40, dark: Palette.teal75)\n"

      assert body =~
               "    static let onError = color(light: Palette.grey11, dark: Palette.grey11)\n"
    end

    test "self-contained: the dynamic color helper is private to the type", %{system: s} do
      [{_, body}] = Apple.files(s, [])
      assert body =~ "import SwiftUI\n#if os(macOS)\nimport AppKit\n#else\nimport UIKit\n#endif\n"
      assert body =~ "    private static func color(light: UInt32, dark: UInt32) -> Color {\n"
      assert body =~ "NSColor(name: nil)"
      assert body =~ "UIColor { traits in"
    end

    test "an unknown option fails", %{system: s} do
      assert_raise ArgumentError, fn -> Apple.files(s, package: "x") end
    end
  end

  describe "Android" do
    test "one Kotlin file per input, in its package", %{system: s} do
      assert [{"ExampleInputs.kt", body}] = Android.files(s, package: "org.example")
      assert body =~ "\npackage org.example\n"
      assert body =~ "\nobject ExampleInputs {\n"
      assert {Android.indent(), Android.comment()} == {"", "//"}
    end

    test "package: is required", %{system: s} do
      assert_raise ArgumentError, ~r/needs package:/, fn -> Android.files(s, []) end
    end

    test "Palette as Colors; each role a function of the mode", %{system: s} do
      [{_, body}] = Android.files(s, package: "org.example", type: "Colors")
      assert body =~ "\nobject Colors {\n"
      assert body =~ "    object Palette {\n        val teal30 = Color(0xFF004F53)\n"

      assert body =~
               "    fun primary(dark: Boolean) = if (dark) Palette.teal75 else Palette.teal40\n"
    end

    test "colorScheme maps the roles onto Material 3's slots the system has", %{system: s} do
      [{_, body}] = Android.files(s, package: "org.example")
      [_, light] = String.split(body, ") else lightColorScheme(\n")

      slots =
        Regex.scan(~r/^            (\w+) = (\w+)\((?:true|false)\),$/m, light,
          capture: :all_but_first
        )

      # Primary takes white (on_accent); the yellow error has its own on-color. The
      # example has no tertiary, no surface_container_low and no surface_bright.
      assert [
               ["primary", "primary"],
               ["onPrimary", "onAccent"],
               ["primaryContainer", "primaryContainer"],
               ["onPrimaryContainer", "primary"],
               ["secondary", "secondary"],
               ["onSecondary", "onAccent"],
               ["secondaryContainer", "secondaryContainer"],
               ["onSecondaryContainer", "secondary"],
               ["error", "error"],
               ["onError", "onError"],
               ["errorContainer", "errorContainer"],
               ["onErrorContainer", "error"],
               ["background", "surface"],
               ["onBackground", "onSurface"],
               ["surface", "surface"],
               ["onSurface", "onSurface"],
               ["onSurfaceVariant", "onSurfaceVariant"],
               ["surfaceContainerLowest", "surface"],
               ["surfaceContainer", "surfaceContainer"],
               ["outline", "outline"],
               ["outlineVariant", "outline"],
               ["inverseSurface", "onSurface"],
               ["inverseOnSurface", "surface"],
               ["inversePrimary", "primary"]
             ] == slots

      assert body =~ "        if (dark) darkColorScheme(\n            primary = primary(true),\n"
    end

    test "the inverse colors and surfaceDim, light and dark", %{system: s} do
      # The example has no surface_container_high, which light's surfaceDim takes.
      high = %{
        Enum.find(s.roles, &(&1.name == :surface_container))
        | name: :surface_container_high
      }

      s = %{s | roles: s.roles ++ [high]}
      [{_, body}] = Android.files(s, package: "org.example")
      [dark, light] = String.split(body, ") else lightColorScheme(\n")

      assert dark =~
               "            inverseSurface = onSurface(true),\n" <>
                 "            inverseOnSurface = surface(true),\n" <>
                 "            inversePrimary = primary(false),\n" <>
                 "            surfaceDim = surface(true),\n"

      assert light =~
               "            inverseSurface = onSurface(false),\n" <>
                 "            inverseOnSurface = surface(false),\n" <>
                 "            inversePrimary = primary(true),\n" <>
                 "            surfaceDim = surfaceContainerHigh(false),\n"
    end
  end
end
