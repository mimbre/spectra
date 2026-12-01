# Spectra

Spectra generates color systems: a Palette of hues and tones, Roles built on it in light and dark, and contrast checks. Its inputs are a few key colors, one to three of them; Spectra derives the rest.

It implements the color system written for Prism, Nova's UI framework. Spectra may later replace Prism's colors, step by step.

## Three layers

| Layer | What | Where |
|---|---|---|
| **Generator** | Builds a color system from the contract and a target's inputs, checks it, and writes it for the target: the contract and inputs DSLs, HCT (Google's color space, ported from material-color-utilities), the rules, the checks, `mix spectra.gen`, and writers any target can use for Apple (SwiftUI) and Android (Jetpack Compose). Generic: it names no target | `generator/lib/` |
| **Contract** | The color system without its colors, written in the DSL: its inputs and their defaults, the Roles and how each is derived per mode, the pairs the Components draw, the contrast they need | `contract/` |
| **Targets** | Each target's inputs, and its writer: its own, or the generator's with options. Today two. Prism supplies Prism's colors and gets a block to paste into Prism's design (`design/lib/tokens.ex`). Estudio supplies Estudio's colors and gets a Swift file for its iOS and macOS app and a Kotlin file for its Android app | `generator/targets/` |

```
contract/lib/contract.ex ─────────────────┐
generator/targets/prism/lib/colors.ex ────┼─ mix spectra.gen ─ checks ─ generator/targets/prism/out/colors.ex
generator/targets/estudio/lib/colors.ex ──┘                             generator/targets/estudio/out/EstudioColorSystem.{swift,kt}
                                                                        (generated, not in git)
```

## Generate the Prism output

Elixir and Erlang as in `.tool-versions`.

```sh
cd generator
mix spectra.gen   # build the system of each target's inputs, check it, write each target's out/
mix test          # the generator's tests, and each target's Palette and Roles against its values
```

`mix spectra.gen` fails when a check fails. It writes `generator/targets/prism/out/colors.ex`, which is not kept in git: the Prism target's test (`targets/prism/test/colors_test.exs`) holds every value it builds, so a change shows in a pull request.

To paste into Prism, copy the groups in that file over the three color groups in Prism's `design/lib/tokens.ex`. Prism's colors have one value, so the file holds the light values, with each role's dark value as a comment. Pasting works once Prism's 0.9.0 renames are in: today's `components.ex` and shadows still name the old colors.

To check the output against Prism's schema, with a checkout of Prism's `develop`:

```sh
cd generator/targets/prism/check
PRISM=/path/to/prism mix test
```

## Generate the Estudio output

```sh
cd generator
mix spectra.gen                  # writes targets/estudio/out/ (and Prism's)
mix test targets/estudio/test    # Estudio's Palette and Roles against its values
```

Estudio's two apps get one system, light and dark, from the generator's platform writers (see below):

- `EstudioColorSystem.swift`, for SwiftUI on iOS and macOS: `enum EstudioColorSystem`, with `Palette` (each color as `0xRRGGBB`) and each role as a `Color` that follows the appearance (`EstudioColorSystem.primary`). It needs SwiftUI alone.
- `EstudioColorSystem.kt`, in package `nl.applike.estudio`: `object EstudioColorSystem`, with `Palette` (each a Compose `Color`), each role as `fun primary(dark: Boolean)`, and `colorScheme(dark)`, Material 3's `ColorScheme` of the roles for `MaterialTheme(colorScheme = …)`.

To use them, copy each file into its app: the Swift file into the Xcode target, the Kotlin one into `android/app/src/main/java/`. The Estudio target's test (`targets/estudio/test/colors_test.exs`) holds every value; `lib/colors.ex` says where each key color comes from.

## Platform writers

A target that writes for an app's own platforms can use the generator's writers instead of its own, with options, in `generator/config/config.exs`:

```elixir
acme_apple: [writer: {Spectra.Generator.Writers.Apple, []}, inputs: [Acme.Colors], out: "targets/acme/out"],
acme_android: [writer: {Spectra.Generator.Writers.Android, package: "org.acme"}, inputs: [Acme.Colors], out: "targets/acme/out"]
```

Each writes one file per input, named after the input in CamelCase (`type:` sets it). Targets may share a folder, but not a file. A writer's header line is a comment in its file's language (`#`, or `//` for Swift and Kotlin).

## Add a target

A target needs its folder and its entry in `generator/config/config.exs`, nothing else:

- `generator/targets/<target>/lib/`: its inputs (a module that uses `Spectra.Generator.Inputs`) and, if it has one, its writer. The generator's dev and test builds compile every `targets/*/lib`.
- `generator/targets/<target>/test/`: its tests, with the values its inputs must build, and a `test_helper.exs` holding `ExUnit.start()`. `mix test` runs every `targets/*/test`, and stops for every target when one of them lacks its `test_helper.exs`.
- Its entry in `config.exs`: writer, inputs and `out: "targets/<target>/out"`. Every `targets/*/out/` is gitignored.

CI's "Targets: tests and generated output" job runs every target's tests and `mix spectra.gen`, so it covers a new target too.

## Repository layout

| Path | What |
|---|---|
| `generator/lib/` | The generic generator (Mix app `spectra_generator`): `contract.ex` and `inputs.ex` (the DSLs), `rules.ex`, `hct.ex` and `hct/` (the port), `contrast.ex`, `system.ex` (the build), `checks.ex`, `header.ex`, `writers/` (the Apple and Android writers), `mix/tasks/spectra.gen.ex`. Its tests are in `generator/test/`; `test/golden/` holds material-color-utilities' values the port is checked against. |
| `generator/targets/prism/` | The Prism target: `lib/prism.ex` (the writer) and `lib/tokens.ex.eex` (its template), `lib/colors.ex` (its inputs, Prism's colors), `test/` (the writer's and the colors' tests), `check/` (a Mix project that compiles the output in Prism's own schema), and `out/` (the generated output, gitignored). |
| `generator/targets/estudio/` | The Estudio target: `lib/colors.ex` (its inputs, Estudio's colors), `test/` (the colors' test), and `out/` (the generated Swift and Kotlin, gitignored). Its writers are the generator's. |
| `generator/config/config.exs` | The contract, and each target's writer, inputs and output folder, for `mix spectra.gen`. |
| `contract/` | The contract (`spectra_contract`), and its property test: inputs of one to three random colors pass every check, but for the light misses of their own colors. |
| `LICENSES/`, `NOTICE` | The licence of the ported HCT files, and which files they are. |

In its own dev and test builds the generator also compiles the targets' `lib/` and the contract, which the inputs build from; as the contract's dependency it is `lib/` alone.

## Licence

Spectra has none yet. The HCT port's files are material-color-utilities' and stay under its Apache-2.0 licence (`LICENSES/Apache-2.0.txt`); `NOTICE` lists them.
