defmodule Spectra.PrismCheck.MixProject do
  use Mix.Project

  # Prism's generator, from a checkout of novasoftwarefoundation/prism: CI checks it out
  # beside Spectra's; elsewhere set PRISM to the checkout.
  @prism System.get_env("PRISM", "../../../prism")

  def project do
    [
      app: :spectra_prism_check,
      version: "0.1.0",
      description: "Checks that the Prism target's files paste into Prism's design",
      elixir: "~> 1.19",
      deps: [{:prism_generator, path: Path.join(@prism, "generator")}]
    ]
  end
end
