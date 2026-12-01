defmodule Mix.Tasks.Spectra.Gen do
  @shortdoc "Builds every brand's color system and writes it for every target"
  @moduledoc """
      mix spectra.gen [--check]

  Builds the color system of every configured brand from the contract, runs the
  checks, and writes each target's files:

      config :spectra_generator,
        contract: MyApp.Contract,
        brands: [MyApp.Brands.Acme],
        targets: [prism: "../targets/prism"]

  `contract` is a module that uses `Spectra.Generator.Contract`, and every brand
  (a module that uses `Spectra.Generator.Brand`) must name it. `targets` maps
  each target to its folder. The targets are:

  - `prism`: `Spectra.Generator.Prism`, a brand's Palette and Roles to paste
    into Prism's design.

  A check's error fails the task and lists every error; the brand's accepted
  light misses are counted. Each file starts with a `Spectra.Generator.Header`
  line; a file in a target's folder with that header that no brand writes now
  (a removed brand's) is left over, and the task removes it. Files without the
  header are never touched.

  With `--check`, nothing is written: the task fails when a file would change
  or is left over, for CI.
  """
  use Mix.Task

  alias Spectra.Generator.Checks
  alias Spectra.Generator.Header
  alias Spectra.Generator.System

  @requirements ["compile"]

  @targets %{prism: Spectra.Generator.Prism}

  @impl true
  def run(args) do
    {opts, rest} = OptionParser.parse!(args, strict: [check: :boolean])
    if rest != [], do: Mix.raise("unexpected argument #{Enum.join(rest, " ")}")

    contract = config!(:contract)
    targets = targets!()
    systems = Enum.map(brands!(contract), &System.build(&1.__brand__()))

    case for s <- systems, f <- Checks.errors(s), do: "#{s.brand}: #{f.message}" do
      [] -> :ok
      errors -> Mix.raise("the checks fail:\n  " <> Enum.join(errors, "\n  "))
    end

    for s <- systems do
      # A pair can miss as text and as a mark at once: one accept, counted once.
      accepted =
        for(%{severity: :accepted} = f <- s.findings, uniq: true, do: {f.role, f.on})
        |> length()

      Mix.shell().info("#{s.brand}: checks pass; #{accepted} light misses accepted")
    end

    files =
      for {target, dir} <- targets,
          s <- systems,
          module = Map.fetch!(@targets, target),
          {path, body} <- module.files(s) do
        sources = Enum.map(s.files, &relative(&1, dir))
        {Path.join(dir, path), Header.put(sources, body, module.indent())}
      end

    leftovers = leftovers(targets, files)

    if opts[:check] do
      stale =
        for({path, body} <- files, File.read(path) != {:ok, body}, do: path) ++
          for path <- leftovers, do: "#{path} (no longer generated)"

      if stale != [],
        do: Mix.raise("out of date, run mix spectra.gen: #{Enum.join(stale, ", ")}")

      Mix.shell().info("All generated files are up to date.")
    else
      for path <- leftovers do
        Mix.shell().info([:red, "* removing ", :reset, Path.relative_to_cwd(path)])
        File.rm!(path)
      end

      Enum.each(files, &write!/1)
    end
  end

  defp write!({path, body}) do
    if File.exists?(path) and not Header.exact?(path),
      do: Mix.raise("#{path} has no generated header; not overwriting a hand-written file")

    if File.read(path) != {:ok, body} do
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, body)
      Mix.shell().info([:green, "* writing ", :reset, Path.relative_to_cwd(path)])
    end
  end

  # Files with the header in a target's folder that no brand writes now.
  defp leftovers(targets, files) do
    written = MapSet.new(files, fn {path, _} -> Path.expand(path) end)

    for {_target, dir} <- targets,
        {:ok, names} <- [File.ls(dir)],
        name <- Enum.sort(names),
        path = Path.join(dir, name),
        match?({:ok, %File.Stat{type: :regular}}, File.lstat(path)),
        Path.expand(path) not in written,
        Header.exact?(path),
        do: path
  end

  # A source file as seen from the folder that holds both it and the target:
  # `contract/lib/contract.ex` for a contract in `contract/` and a target in `targets/prism`.
  defp relative(file, dir) do
    file = Path.expand(file)
    root = common_root(Path.split(file), Path.split(Path.expand(dir)))
    Path.relative_to(file, Path.join(root))
  end

  defp common_root([same | a], [same | b]), do: [same | common_root(a, b)]
  defp common_root(_, _), do: []

  defp config!(key) do
    module =
      Application.get_env(:spectra_generator, key) ||
        Mix.raise("no #{key}: set config :spectra_generator, #{key}: MODULE")

    unless Code.ensure_loaded?(module) and function_exported?(module, :__contract__, 0),
      do:
        Mix.raise(
          "#{inspect(module)} is not a contract (a module that uses Spectra.Generator.Contract)"
        )

    module
  end

  defp brands!(contract) do
    brands = Application.get_env(:spectra_generator, :brands, [])
    if brands == [], do: Mix.raise("no brands: set config :spectra_generator, brands: [MODULE]")

    for brand <- brands do
      unless Code.ensure_loaded?(brand) and function_exported?(brand, :__brand__, 0),
        do:
          Mix.raise(
            "#{inspect(brand)} is not a brand (a module that uses Spectra.Generator.Brand)"
          )

      if brand.__brand__().contract != contract,
        do:
          Mix.raise(
            "#{inspect(brand)} is a brand of #{inspect(brand.__brand__().contract)}, not of #{inspect(contract)}"
          )

      brand
    end
  end

  defp targets! do
    targets = Application.get_env(:spectra_generator, :targets, [])

    if targets == [],
      do: Mix.raise("no targets: set config :spectra_generator, targets: [prism: PATH]")

    for {target, _} <- targets, not Map.has_key?(@targets, target) do
      Mix.raise("unknown target #{inspect(target)}; known: #{inspect(Map.keys(@targets))}")
    end

    targets
  end
end
