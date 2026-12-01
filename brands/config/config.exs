import Config

# The contract, the brands `mix spectra.gen` builds a system for, and the folder of
# each target. A target writes one file per brand.
config :spectra_generator,
  contract: Spectra.Contract,
  brands: [Spectra.Brands.Eyra],
  targets: [prism: "../targets/prism"]
