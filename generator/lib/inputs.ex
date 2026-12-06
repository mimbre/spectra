defmodule Spectra.Generator.Inputs do
  @moduledoc """
  The DSL of a system's inputs: the key colors a target gives a contract, and
  what it keeps of its own. Spectra builds a color system from them.

      use Spectra.Generator.Inputs, contract: MyApp.Contract

      color :primary, "#1A73E8", as: :blue     # an input of the contract; `as:` names its hue
      neutral grey(), as: :grey                # or tinted(:primary, chroma: 4)
      darkest "#202124"
      lightest "#FFFFFF"

      # Light values the inputs keep instead of the contract's: a color, or a tone of
      # the role's own palette.
      light primary_container: "#E8F0FE", surface_container: tone(96)

      # White stays on these fills: they get no on-color of their own.
      white_on [:warning]

      # Light contrast misses the inputs keep, each with its ratio (two decimals,
      # rounded down). Dark has no exceptions.
      accept :on_accent, on: :warning, ratio: 2.44

  Everything but the contract's required inputs is optional: what the inputs
  leave out, the contract's defaults give. A name the contract doesn't know
  fails at compile time, on its line.

  `new/2` makes the same data from plain values, for inputs that aren't a
  module (one to three colors a user picks).

  ## The inputs as data

  `__inputs__/0` returns

      %{name: atom, file: path | nil, contract: module, colors: [%{input, hex, as}],
        neutral: %{value, as} | nil, darkest: hex | nil, lightest: hex | nil,
        light: [{role, value}], dark: [{role, value}], white_on: [accent],
        accept: [%{role, on, ratio}]}
  """

  import Spectra.Generator.Rules, only: [fail!: 3, hex?: 1, name?: 1]

  alias Spectra.Generator.Contract

  defmacro __using__(opts) do
    quote do
      import Spectra.Generator.Inputs
      import Spectra.Generator.Rules, only: [tone: 1, grey: 0, tinted: 2]
      Module.register_attribute(__MODULE__, :spectra_inputs, accumulate: true)
      @spectra_inputs_opts unquote(opts)
      @before_compile Spectra.Generator.Inputs
    end
  end

  @doc "A color for one of the contract's accent or status inputs. Option: `as:`, its hue's name."
  defmacro color(input, hex, opts \\ []),
    do: node(:color, [input: input, hex: hex], opts, __CALLER__)

  @doc "The neutral: `grey()` or `tinted(input, chroma: c)`. Option: `as:`."
  defmacro neutral(value, opts \\ []), do: node(:neutral, [value: value], opts, __CALLER__)

  @doc "The darkest color, for text in light and the page in dark."
  defmacro darkest(hex), do: node(:darkest, [hex: hex], [], __CALLER__)

  @doc "The lightest color, the light page."
  defmacro lightest(hex), do: node(:lightest, [hex: hex], [], __CALLER__)

  @doc "Light values the inputs keep: `role: \"#RRGGBB\"` or `role: tone(t)`."
  defmacro light(values), do: node(:light, [values: values], [], __CALLER__)

  @doc "Dark values the inputs keep, in place of the contract's: as `light/1`."
  defmacro dark(values), do: node(:dark, [values: values], [], __CALLER__)

  @doc "The accents that keep white text in light, so get no on-color of their own."
  defmacro white_on(accents), do: node(:white_on, [accents: accents], [], __CALLER__)

  @doc "A light contrast miss the inputs keep: `role`, `on:` a role, `ratio:`."
  defmacro accept(role, opts), do: node(:accept, [role: role], opts, __CALLER__)

  defp node(type, args, opts, caller) do
    quote do
      @spectra_inputs %{
        type: unquote(type),
        args: unquote(args),
        opts: unquote(opts),
        line: unquote(caller.line)
      }
    end
  end

  defmacro __before_compile__(env) do
    opts = Module.get_attribute(env.module, :spectra_inputs_opts)
    nodes = env.module |> Module.get_attribute(:spectra_inputs) |> Enum.reverse()
    fail = fn line, message -> fail!(env.file, line, message) end
    contract = opts[:contract]

    unless is_atom(contract) and match?({:module, _}, Code.ensure_compiled(contract)) and
             function_exported?(contract, :__contract__, 0),
           do: fail.(env.line, "use Spectra.Generator.Inputs, contract: names a contract module")

    name = Keyword.get_lazy(opts, :name, fn -> default_name(env.module) end)
    inputs = build!(nodes, contract, name, env.file, fail)

    quote do
      @doc "The inputs as plain data, for the generator."
      def __inputs__, do: unquote(Macro.escape(inputs))
    end
  end

  defp default_name(module),
    do: module |> Module.split() |> List.last() |> Macro.underscore() |> String.to_atom()

  @doc """
  Inputs from plain values, checked as an inputs module is. `values` is a
  keyword list: one entry per input color (`primary: "#00696E"`), and
  optionally `neutral:`, `darkest:`, `lightest:`, `light:`, `dark:`, `white_on:` and
  `name:` (default `:inputs`). Raises `ArgumentError` on a mistake.
  """
  def new(contract, values) do
    names =
      for %{name: n, kind: k} <- contract.__contract__().inputs, k in [:accent, :status], do: n

    {colors, rest} = Keyword.split(values, names)

    nodes =
      Enum.map(colors, fn {input, hex} ->
        %{type: :color, args: [input: input, hex: hex], opts: [], line: 0}
      end) ++
        for {key, value} <- rest, key != :name do
          case key do
            :neutral ->
              %{type: :neutral, args: [value: value], opts: [], line: 0}

            key when key in [:darkest, :lightest] ->
              %{type: key, args: [hex: value], opts: [], line: 0}

            mode when mode in [:light, :dark] ->
              %{type: mode, args: [values: value], opts: [], line: 0}

            :white_on ->
              %{type: :white_on, args: [accents: value], opts: [], line: 0}

            other ->
              raise ArgumentError, "unknown input #{inspect(other)}"
          end
        end

    build!(nodes, contract, Keyword.get(values, :name, :inputs), nil, fn _, message ->
      raise ArgumentError, message
    end)
  end

  defp build!(nodes, contract_module, name, file, fail) do
    contract = contract_module.__contract__()
    inputs = Map.new(contract.inputs, &{&1.name, &1.kind})
    roles = Contract.role_names(contract)

    empty = %{
      name: name,
      file: file,
      contract: contract_module,
      colors: [],
      neutral: nil,
      darkest: nil,
      lightest: nil,
      light: [],
      dark: [],
      white_on: [],
      accept: []
    }

    given =
      Enum.reduce(nodes, empty, fn node, given ->
        check(
          node,
          given,
          %{inputs: inputs, roles: roles, accents: contract.accents},
          &fail.(node.line, &1)
        )
      end)

    given = %{given | colors: Enum.reverse(given.colors), accept: Enum.reverse(given.accept)}

    for %{name: input, kind: :accent, default: nil} <- contract.inputs,
        not Enum.any?(given.colors, &(&1.input == input)),
        do: fail.(1, "the inputs give no #{input}; the contract requires it")

    for mode <- [:light, :dark],
        {role, _} <- Map.fetch!(given, mode),
        accent <- given.white_on,
        role == Contract.on(accent) do
      fail.(1, "#{mode}: #{role} is kept, but white_on #{inspect(accent)} means it has no #{role}")
    end

    hues =
      Enum.map(given.colors, & &1.as) ++
        if(given.neutral, do: [given.neutral.as], else: [:neutral])

    case hues -- Enum.uniq(hues) do
      [] -> :ok
      [hue | _] -> fail.(1, "two hues are named #{inspect(hue)}; give each its own as:")
    end

    given
  end

  defp check(%{type: type, args: args, opts: opts}, given, contract, fail) do
    unless Keyword.keyword?(opts), do: fail.("#{type}: options must be a keyword list")

    case type do
      :color ->
        input = args[:input]
        what = "color #{inspect(input)}"
        keys!(opts, [:as], fail, what)

        if Map.get(contract.inputs, input) not in [:accent, :status],
          do: fail.("#{what}: not an accent or status input of the contract")

        if Enum.any?(given.colors, &(&1.input == input)), do: fail.("#{what} is given twice")
        hex!(args[:hex], fail, what)
        as = Keyword.get(opts, :as, input)
        unless name?(as), do: fail.("#{what}: as: is a snake_case atom")
        %{given | colors: [%{input: input, hex: args[:hex], as: as} | given.colors]}

      :neutral ->
        keys!(opts, [:as], fail, "neutral")
        if given.neutral, do: fail.("neutral is given twice")
        accents = for {n, k} <- contract.inputs, k == :accent, do: n

        case args[:value] do
          :grey ->
            :ok

          {:tinted, from, [chroma: c]} when is_number(c) ->
            if from in accents, do: :ok, else: fail.("neutral: tinted names an accent input")

          other ->
            fail.("neutral: grey() or tinted(input, chroma: c), got #{inspect(other)}")
        end

        as = Keyword.get(opts, :as, :neutral)
        unless name?(as), do: fail.("neutral: as: is a snake_case atom")
        %{given | neutral: %{value: args[:value], as: as}}

      anchor when anchor in [:darkest, :lightest] ->
        if Map.fetch!(given, anchor), do: fail.("#{anchor} is given twice")
        hex!(args[:hex], fail, "#{anchor}")
        Map.put(given, anchor, args[:hex])

      mode when mode in [:light, :dark] ->
        values = args[:values]
        kept = Map.fetch!(given, mode)
        unless Keyword.keyword?(values), do: fail.("#{mode}: a keyword list of role: value")

        for {role, value} <- values do
          unless role in contract.roles,
            do: fail.("#{mode}: #{inspect(role)} is not a role of the contract")

          if Keyword.has_key?(kept, role) or Enum.count(values, &(elem(&1, 0) == role)) > 1,
            do: fail.("#{mode}: #{inspect(role)} is given twice")

          case value do
            {:tone, t, []} when is_number(t) and t >= 0 and t <= 100 -> :ok
            hex -> hex!(hex, fail, "#{mode}: #{role}")
          end
        end

        Map.put(given, mode, kept ++ values)

      :white_on ->
        accents = args[:accents]

        unless is_list(accents) and Enum.all?(accents, &(&1 in contract.accents)),
          do: fail.("white_on: names accents of the contract, got #{inspect(accents)}")

        %{given | white_on: Enum.uniq(given.white_on ++ accents)}

      :accept ->
        role = args[:role]
        what = "accept #{inspect(role)}"
        keys!(opts, [:on, :ratio], fail, what)

        for r <- [role, opts[:on]],
            r not in contract.roles,
            do: fail.("#{what}: #{inspect(r)} is not a role of the contract")

        unless is_number(opts[:ratio]) and opts[:ratio] >= 1,
          do: fail.("#{what}: ratio: is the pair's contrast, two decimals")

        accept = %{role: role, on: opts[:on], ratio: opts[:ratio]}

        if Enum.any?(given.accept, &(&1.role == role and &1.on == opts[:on])),
          do: fail.("#{what} on #{inspect(opts[:on])} is given twice")

        %{given | accept: [accept | given.accept]}
    end
  end

  defp keys!(opts, allowed, fail, what) do
    case Keyword.keys(opts) -- allowed do
      [] -> :ok
      extra -> fail.("#{what}: unknown option #{Enum.map_join(extra, ", ", &inspect/1)}")
    end
  end

  defp hex!(hex, fail, what),
    do:
      unless(hex?(hex),
        do: fail.("#{what}: write colors as \"#RRGGBB\" (upper case), got #{inspect(hex)}")
      )
end
