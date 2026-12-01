defmodule Spectra.Brands.MixProject do
  use Mix.Project

  def project do
    [
      app: :spectra_brands,
      version: "0.1.0",
      description: "The brands Spectra builds color systems for, and their targets",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  defp deps do
    [
      {:spectra_generator, path: "../generator"},
      {:spectra_contract, path: "../contract"}
    ]
  end
end
