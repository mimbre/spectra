defmodule Spectra.Generator.MixProject do
  use Mix.Project

  def project do
    [
      app: :spectra_generator,
      version: "0.1.0",
      description:
        "Builds a color system from a contract and a target's inputs, and writes it for the target",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      test_paths: test_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: []
    ]
  end

  def application do
    [extra_applications: [:logger, :eex]]
  end

  # lib/ is the generic generator. In its own dev and test builds it also compiles each
  # target's helper code (targets/<target>/lib: the writer and its inputs) and the contract
  # those inputs build from (../contract/lib), for `mix spectra.gen`. As a dependency (the
  # contract project's, compiled in :prod) it is lib/ alone. So contract/lib must stay free
  # of dependencies: this build doesn't have the contract project's deps.
  # A target is found by its folder: each targets/<target>/lib and targets/<target>/test,
  # sorted so the order is the same everywhere.
  @targets Path.wildcard(Path.join(__DIR__, "targets/*/lib"))
           |> Enum.map(&Path.relative_to(&1, __DIR__))
           |> Enum.sort()
  @target_tests Path.wildcard(Path.join(__DIR__, "targets/*/test"))
                |> Enum.map(&Path.relative_to(&1, __DIR__))
                |> Enum.sort()
  @contract Path.expand("../contract/lib", __DIR__)
  defp elixirc_paths(:test), do: ["lib", "test/support", @contract | @targets]
  defp elixirc_paths(:dev), do: ["lib", @contract | @targets]
  defp elixirc_paths(_), do: ["lib"]

  defp test_paths(_), do: ["test" | @target_tests]
end
