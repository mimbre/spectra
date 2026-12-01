defmodule Mix.Tasks.Spectra.Gen do
  @shortdoc "Builds the color system of every target's inputs and writes the target's files"
  @moduledoc """
      mix spectra.gen

  For every configured target, builds the color system of each of its inputs
  from the contract, runs the checks, and writes the target's files:

      config :spectra_generator,
        contract: MyApp.Contract,
        targets: [
          acme: [writer: MyApp.Targets.Acme, inputs: [MyApp.Targets.Acme.Colors], out: "out/acme"],
          acme_ios: [writer: {Spectra.Generator.Writers.Apple, []}, inputs: [...], out: "out/ios"]
        ]

  - `contract`: a module that uses `Spectra.Generator.Contract`.
  - `writer`: the target's module: `files/1` takes a built system
    (`Spectra.Generator.System`) and gives `[{path, body}]`; `indent/0` the
    indent of the header line; optionally `comment/0`, the header's comment
    syntax (`"#"`, the default, or `"//"`). Or `{module, opts}`, for a writer
    any target can use (`Spectra.Generator.Writers.Apple` and `.Android`): then
    `files/2` takes the system and `opts`.
  - `inputs`: modules that use `Spectra.Generator.Inputs` and name the contract.
  - `out`: the folder the target's files go to, one or more per input. Targets
    may share a folder, but not a file.

  The generator names no target: they live in the generator's `targets/`, and
  this config names them.

  A check's error fails the task and lists every error; each input's accepted
  light misses are counted. Each file starts with a `Spectra.Generator.Header`
  line; a file in a target's folder with that header that no input writes now
  (a removed input's) is left over, and the task removes it. Files without the
  header are never touched.

  The files are generated, not kept: a target's `out` folder is gitignored, and
  an input's tests hold the values it must build.
  """
  use Mix.Task

  alias Spectra.Generator.Checks
  alias Spectra.Generator.Header
  alias Spectra.Generator.System

  @requirements ["compile"]

  @impl true
  def run(args) do
    if args != [], do: Mix.raise("unexpected argument #{Enum.join(args, " ")}")

    contract = contract!()
    targets = targets!(contract)

    built =
      for input <- targets |> Enum.flat_map(& &1.inputs) |> Enum.uniq(),
          into: %{},
          do: {input, System.build(input.__inputs__())}

    systems = Map.values(built) |> Enum.sort_by(& &1.name)

    case for s <- systems, f <- Checks.errors(s), do: "#{s.name}: #{f.message}" do
      [] -> :ok
      errors -> Mix.raise("the checks fail:\n  " <> Enum.join(errors, "\n  "))
    end

    for s <- systems do
      # A pair can miss as text and as a mark at once: one accept, counted once.
      accepted =
        for(%{severity: :accepted} = f <- s.findings, uniq: true, do: {f.role, f.on})
        |> length()

      Mix.shell().info("#{s.name}: checks pass; #{accepted} light misses accepted")
    end

    files =
      for t <- targets,
          input <- t.inputs,
          s = Map.fetch!(built, input),
          {path, body} <- written(t, s) do
        sources = relative(s.files, t.out)
        {Path.join(t.out, path), Header.put(sources, body, t.writer.indent(), comment(t.writer))}
      end

    case files
         |> Enum.frequencies_by(&Path.expand(elem(&1, 0)))
         |> Enum.filter(&(elem(&1, 1) > 1)) do
      [] -> :ok
      [{path, _} | _] -> Mix.raise("two files would be written to #{Path.relative_to_cwd(path)}")
    end

    for path <- leftovers(targets, files) do
      Mix.shell().info([:red, "* removing ", :reset, Path.relative_to_cwd(path)])
      File.rm!(path)
    end

    Enum.each(files, &write!/1)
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

  defp written(%{writer: writer, writer_opts: nil}, system), do: writer.files(system)
  defp written(%{writer: writer, writer_opts: opts}, system), do: writer.files(system, opts)

  defp comment(writer),
    do: if(function_exported?(writer, :comment, 0), do: writer.comment(), else: "#")

  # Files with the header in a target's folder that no input writes now. Targets may
  # share a folder.
  defp leftovers(targets, files) do
    written = MapSet.new(files, fn {path, _} -> Path.expand(path) end)

    for dir <- targets |> Enum.map(& &1.out) |> Enum.uniq_by(&Path.expand/1),
        {:ok, names} <- [File.ls(dir)],
        name <- Enum.sort(names),
        path = Path.join(dir, name),
        match?({:ok, %File.Stat{type: :regular}}, File.lstat(path)),
        Path.expand(path) not in written,
        Header.exact?(path),
        do: path
  end

  # The source files as seen from the folder that holds them and the target's folder:
  # `contract/lib/contract.ex` for a contract in `contract/` and a target in `generator/…`.
  defp relative(files, dir) do
    paths = Enum.map([dir | files], &Path.split(Path.expand(&1)))
    root = paths |> Enum.reduce(&common_root/2) |> Path.join()
    Enum.map(files, &Path.relative_to(Path.expand(&1), root))
  end

  defp common_root([same | a], [same | b]), do: [same | common_root(a, b)]
  defp common_root(_, _), do: []

  defp contract! do
    module =
      Application.get_env(:spectra_generator, :contract) ||
        Mix.raise("no contract: set config :spectra_generator, contract: MODULE")

    unless Code.ensure_loaded?(module) and function_exported?(module, :__contract__, 0),
      do:
        Mix.raise(
          "#{inspect(module)} is not a contract (a module that uses Spectra.Generator.Contract)"
        )

    module
  end

  defp targets!(contract) do
    targets = Application.get_env(:spectra_generator, :targets, [])

    if targets == [],
      do:
        Mix.raise(
          "no targets: set config :spectra_generator, targets: [name: [writer:, inputs:, out:]]"
        )

    for {name, opts} <- targets do
      what = "target #{inspect(name)}"

      unless Keyword.keyword?(opts) and Enum.sort(Keyword.keys(opts)) == [:inputs, :out, :writer],
        do: Mix.raise("#{what}: give writer:, inputs: and out:")

      {writer, writer_opts, arity} =
        case opts[:writer] do
          {module, writer_opts} when is_list(writer_opts) -> {module, writer_opts, 2}
          module -> {module, nil, 1}
        end

      unless is_atom(writer) and Code.ensure_loaded?(writer) and
               function_exported?(writer, :files, arity) and
               function_exported?(writer, :indent, 0),
             do:
               Mix.raise(
                 "#{what}: #{inspect(writer)} is not a writer (files/#{arity} and indent/0)"
               )

      if opts[:inputs] == [], do: Mix.raise("#{what}: inputs: names at least one input")

      for input <- opts[:inputs] do
        unless Code.ensure_loaded?(input) and function_exported?(input, :__inputs__, 0),
          do:
            Mix.raise(
              "#{what}: #{inspect(input)} is not an input (a module that uses Spectra.Generator.Inputs)"
            )

        if input.__inputs__().contract != contract,
          do:
            Mix.raise(
              "#{what}: #{inspect(input)} names #{inspect(input.__inputs__().contract)}, not #{inspect(contract)}"
            )
      end

      %{
        name: name,
        writer: writer,
        writer_opts: writer_opts,
        inputs: opts[:inputs],
        out: opts[:out]
      }
    end
  end
end
