defmodule Spectra.Generator.MixProject do
  use Mix.Project

  def project do
    [
      app: :spectra_generator,
      version: "0.1.0",
      description:
        "Builds a color system from a brand-free contract and a brand's colors, and writes it per target",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: []
    ]
  end

  def application do
    [extra_applications: [:logger, :eex]]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]
end
