# Spectra

Spectra generates color systems: a Palette of hues and tones, Roles built on it in light and dark, and contrast checks. It is brand-free: a brand gives one to three colors, and Spectra derives the rest.

It implements the color system written for Prism, Nova's UI framework. Spectra may later replace Prism's colors, step by step.

## Three layers

| Layer | What | Where |
|---|---|---|
| **Generator** | Builds a color system from the contract and a brand's colors, checks it, and writes it per target: the contract and brand DSLs, HCT (Google's color space, ported from material-color-utilities), the rules, the checks, and `mix spectra.gen` | `generator/` |
| **Contract** | The color system without a brand, written in the DSL: what a brand gives, the Roles and how each is derived per mode, the pairs the Components draw, the contrast they need | `contract/` |
| **Targets** | The files generated for each target. Today one: Prism, a block to paste into Prism's design (`design/lib/tokens.ex`) | `targets/` |

A **brand** is the input, not a layer: its colors, and what it keeps of its own (light values, accepted contrast misses). Brands live in `brands/`; the first is Eyra.

```
contract/lib/contract.ex ─┐
                          ├─ mix spectra.gen ─ checks ─ targets/prism/eyra.ex
brands/lib/eyra.ex ───────┘
```

## Use

Elixir and Erlang as in `.tool-versions`.

```sh
cd brands
mix deps.get
mix spectra.gen          # build every brand, check it, write targets/
mix spectra.gen --check  # CI: fails when a check fails or a generated file is out of date
mix test                 # Eyra's Palette and Roles against its spec
```

`brands/config/config.exs` names the contract, the brands and the target folders. To paste into Prism, copy the groups in `targets/prism/<brand>.ex` over the color groups in Prism's `design/lib/tokens.ex`. Prism's colors have one value, so the file holds the light values, with each role's dark value as a comment. Pasting works once Prism's 0.9.0 renames are in: today's `components.ex` and shadows still name the old colors.

## Repository layout

| Path | What |
|---|---|
| `generator/` | The generator (Mix app `spectra_generator`): `contract.ex` and `brand.ex` (the DSLs), `rules.ex`, `hct.ex` and `hct/` (the port), `contrast.ex`, `system.ex` (the build), `checks.ex`, `prism.ex` (the Prism target), `mix/tasks/spectra.gen.ex`. `test/golden/` holds material-color-utilities' values the port is checked against. |
| `contract/` | The contract (`spectra_contract`), and its property test: brands of one to three random colors pass every check, but for the light misses of the brand's own colors. |
| `brands/` | The brands (`spectra_brands`), the config of `mix spectra.gen`, and each brand's tests. |
| `targets/prism/` | The Prism target's files, one per brand. `check/` compiles them in Prism's own schema (CI checks out Prism's `develop`). |
| `LICENSES/`, `NOTICE` | The licence of the ported HCT files, and which files they are. |

## Licence

Spectra has none yet. The HCT port's files are material-color-utilities' and stay under its Apache-2.0 licence (`LICENSES/Apache-2.0.txt`); `NOTICE` lists them.
