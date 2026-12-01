defmodule Spectra.Contract.MixProject do
  use Mix.Project

  def project do
    [
      app: :spectra_contract,
      version: "0.1.0",
      description: "Spectra's contract: the color system, without its colors",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  # StreamData for the property test that builds systems from random colors.
  defp deps do
    [
      {:spectra_generator, path: "../generator"},
      {:stream_data, "~> 1.1", only: :test}
    ]
  end
end
