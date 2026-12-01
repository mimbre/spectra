import Config

# The contract `mix spectra.gen` builds from, and each target: its writer (a module, or
# one of the generator's writers with its options), the inputs it builds a system for
# (each a module that uses Spectra.Generator.Inputs), and the folder its generated files
# go to, one per input.
config :spectra_generator,
  contract: Spectra.Contract,
  targets: [
    prism: [
      writer: Spectra.Targets.Prism,
      inputs: [Spectra.Targets.Prism.Colors],
      out: "targets/prism/out"
    ],
    # Estudio's two apps, from one system: SwiftUI for iOS and macOS, Compose for Android.
    estudio_apple: [
      writer: {Spectra.Generator.Writers.Apple, []},
      inputs: [Spectra.Targets.Estudio.Colors],
      out: "targets/estudio/out"
    ],
    estudio_android: [
      writer: {Spectra.Generator.Writers.Android, package: "nl.applike.estudio"},
      inputs: [Spectra.Targets.Estudio.Colors],
      out: "targets/estudio/out"
    ]
  ]
