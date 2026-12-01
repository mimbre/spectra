# Used by "mix format". The contract and inputs DSLs are written without parentheses,
# here and in a project that uses them (`import_deps: [:spectra_generator]`).
dsl = [
  # contract
  inputs: 1,
  accent: 1,
  accent: 2,
  status: 2,
  neutral: 1,
  darkest: 1,
  lightest: 1,
  contrast: 2,
  group: 2,
  role: 2,
  accents: 2,
  on_accents: 1,
  containers: 1,
  component: 2,
  component: 3,
  text: 2,
  muted: 2,
  mark: 2,
  # inputs
  color: 2,
  color: 3,
  neutral: 2,
  light: 1,
  white_on: 1,
  accept: 2
]

[
  inputs: [
    "{mix,.formatter}.exs",
    "{config,lib,test}/**/*.{ex,exs}",
    "targets/*/{lib,test}/**/*.{ex,exs}"
  ],
  locals_without_parens: dsl,
  export: [locals_without_parens: dsl]
]
