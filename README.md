# Spectra

Spectra generates color systems: a Palette of hues and tones, Roles built on it in light and dark, and contrast checks. Its inputs are a few key colors, one to three of them; Spectra derives the rest.

It implements the color system written for Prism, Nova's UI framework. Spectra may later replace Prism's colors, step by step.

## Three layers

| Layer | What | Where |
|---|---|---|
| **Generator** | Builds a color system from the contract and a target's inputs, checks it, and writes it for the target: the contract and inputs DSLs, HCT (Google's color space, ported from material-color-utilities), the rules, the checks, and `mix spectra.gen`. Generic: it names no target | `generator/lib/` |
| **Contract** | The color system without its colors, written in the DSL: its inputs and their defaults, the Roles and how each is derived per mode, the pairs the Components draw, the contrast they need | `contract/` |
| **Targets** | Each target's code: its writer, and the inputs it supplies. Today one: Prism, which supplies Prism's colors and gets a block to paste into Prism's design (`design/lib/tokens.ex`) | `generator/targets/prism/` |

```
contract/lib/contract.ex ───────────────┐
                                        ├─ mix spectra.gen ─ checks ─ generator/targets/prism/out/colors.ex
generator/targets/prism/lib/colors.ex ──┘                             (generated, not in git)
```

## Generate the Prism output

Elixir and Erlang as in `.tool-versions`.

```sh
cd generator
mix spectra.gen   # build the system of each target's inputs, check it, write targets/prism/out/
mix test          # the generator's tests, and Prism's Palette and Roles against the planned values
```

`mix spectra.gen` fails when a check fails. It writes `generator/targets/prism/out/colors.ex`, which is not kept in git: the Prism target's test (`targets/prism/test/colors_test.exs`) holds every value it builds, so a change shows in a pull request.

To paste into Prism, copy the groups in that file over the three color groups in Prism's `design/lib/tokens.ex`. Prism's colors have one value, so the file holds the light values, with each role's dark value as a comment. Pasting works once Prism's 0.9.0 renames are in: today's `components.ex` and shadows still name the old colors.

To check the output against Prism's schema, with a checkout of Prism's `develop`:

```sh
cd generator/targets/prism/check
PRISM=/path/to/prism mix test
```

## Repository layout

| Path | What |
|---|---|
| `generator/lib/` | The generic generator (Mix app `spectra_generator`): `contract.ex` and `inputs.ex` (the DSLs), `rules.ex`, `hct.ex` and `hct/` (the port), `contrast.ex`, `system.ex` (the build), `checks.ex`, `header.ex`, `mix/tasks/spectra.gen.ex`. Its tests are in `generator/test/`; `test/golden/` holds material-color-utilities' values the port is checked against. |
| `generator/targets/prism/` | The Prism target: `lib/prism.ex` (the writer) and `lib/tokens.ex.eex` (its template), `lib/colors.ex` (its inputs, Prism's colors), `test/` (the writer's and the colors' tests), `check/` (a Mix project that compiles the output in Prism's own schema), and `out/` (the generated output, gitignored). |
| `generator/config/config.exs` | The contract, and each target's writer, inputs and output folder, for `mix spectra.gen`. |
| `contract/` | The contract (`spectra_contract`), and its property test: inputs of one to three random colors pass every check, but for the light misses of their own colors. |
| `LICENSES/`, `NOTICE` | The licence of the ported HCT files, and which files they are. |

In its own dev and test builds the generator also compiles the targets' `lib/` and the contract, which the inputs build from; as the contract's dependency it is `lib/` alone.

## Licence

Spectra has none yet. The HCT port's files are material-color-utilities' and stay under its Apache-2.0 licence (`LICENSES/Apache-2.0.txt`); `NOTICE` lists them.
