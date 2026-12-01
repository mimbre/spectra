import Config

# The contract `mix spectra.gen` builds from, and each target: its writer, the inputs it
# builds a system for (each a module that uses Spectra.Generator.Inputs), and the folder
# its generated files go to, one per input.
config :spectra_generator,
  contract: Spectra.Contract,
  targets: [
    prism: [
      writer: Spectra.Targets.Prism,
      inputs: [Spectra.Targets.Prism.Colors],
      out: "targets/prism/out"
    ]
  ]
