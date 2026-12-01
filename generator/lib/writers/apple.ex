defmodule Spectra.Generator.Writers.Apple do
  @moduledoc """
  A writer for SwiftUI on iOS and macOS: a system's Palette and Roles as one Swift file
  per input, `<Type>.swift`, holding `enum <Type>` (`Spectra.Generator.Writers`).

  - `<Type>.Palette` holds every color the Roles use, as `UInt32` `0xRRGGBB`, named
    in lowerCamelCase by hue and tone (`blue46`).
  - Each role is a `static let` `Color` (`<Type>.primary`) with its light and dark
    value, which follows the system's appearance: a dynamic `UIColor` on iOS, an
    `NSColor` on macOS.
  - The file is self-contained: it needs SwiftUI alone, and its helper is private to
    the type, so it sits beside the app's own colors.

  Options: `type:`.
  """

  alias Spectra.Generator.Writers

  @doc "The header's indent: the file starts at the top level."
  def indent, do: ""

  @doc "The header's comment syntax."
  def comment, do: "//"

  @doc "The Swift file of a system: `[{path, body}]`."
  def files(system, opts) do
    opts = Keyword.validate!(opts, [:type])
    type = Writers.type(system, opts)

    palette =
      Enum.map_join(system.palette, fn c ->
        "        static let #{Writers.camel(c.name)}: UInt32 = #{Writers.hex(c.hex)}\n"
      end)

    roles =
      Enum.map_join(Writers.groups(system), "\n", fn {group, roles} ->
        "    // #{group}\n" <>
          Enum.map_join(roles, fn r ->
            "    static let #{Writers.camel(r.name)} = color(light: Palette.#{Writers.camel(r.values.light)}, dark: Palette.#{Writers.camel(r.values.dark)})\n"
          end)
      end)

    body = """
    //
    // Palette and Roles of #{system.name} for SwiftUI, light and dark. Each role is a Color
    // that follows the system's appearance on iOS and macOS.

    import SwiftUI
    #if os(macOS)
    import AppKit
    #else
    import UIKit
    #endif

    enum #{type} {
        /// Every color the Roles use, as 0xRRGGBB, named by hue and tone.
        enum Palette {
    #{palette}    }

    #{roles}
        private static func color(light: UInt32, dark: UInt32) -> Color {
            #if os(macOS)
            Color(nsColor: NSColor(name: nil) { appearance in
                let rgb = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
                return NSColor(srgbRed: channel(rgb, 16), green: channel(rgb, 8), blue: channel(rgb, 0), alpha: 1)
            })
            #else
            Color(uiColor: UIColor { traits in
                let rgb = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(red: channel(rgb, 16), green: channel(rgb, 8), blue: channel(rgb, 0), alpha: 1)
            })
            #endif
        }

        private static func channel(_ rgb: UInt32, _ shift: UInt32) -> CGFloat {
            CGFloat((rgb >> shift) & 0xFF) / 255
        }
    }
    """

    [{"#{type}.swift", body}]
  end
end
