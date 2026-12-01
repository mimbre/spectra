defmodule Spectra.Generator.Contract do
  @moduledoc """
  The DSL of a contract: a color system without its colors. A module that
  `use`s it declares its inputs (the key colors), the contrast a pair needs, the
  Roles and how each is derived per mode, and the pairs the Components draw.
  Values are rules (`Spectra.Generator.Rules`), never colors: the colors come
  from a target's inputs (`Spectra.Generator.Inputs`).

      inputs do
        accent :primary
        accent :secondary, default: derive(:primary, chroma: 16)
        status :error, default: hct(25, 84, 40), harmonize: :primary
        neutral default: grey()
        darkest default: neutral_tone(13)
        lightest default: neutral_tone(100)
      end

      contrast :standard, text: 4.5, muted: 4.5, mark: 3.0

      group "Accents" do
        accents [:primary, :secondary, :error], light: input(), dark: tone(75)
      end

      group "On accents" do
        role :on_accent, light: :lightest, dark: :darkest
        on_accents below: 3.0, otherwise: :on_accent, light: :darkest, dark: :darkest
      end

      group "Containers" do
        containers light: tone(90), dark: tone(30, until: :text, step: -5)
      end

      group "Surfaces" do
        role :surface, light: :lightest, dark: :darkest
      end

      component :button, each_accent: true do
        text :on, on: :accent
        mark :accent, on: :surface
      end

  - `accents` makes a role per accent input it names, with the accent's tonal
    palette as the one `tone/1` reads; `containers` makes `<accent>_container`
    for each of them, and `on_accents` makes `on_<accent>` for each accent whose
    light value has less than `below:` against `lightest` (white text on it
    doesn't read), unless the inputs keep white on it (`white_on`); the other
    accents take the role `otherwise:` names.
  - `text`, `muted` and `mark` in a component are the pairs it draws, a role on
    one or more roles, checked at the contrast level's `text:`, `muted:` or
    `mark:`. In a component with `each_accent: true`, `:accent`, `:container`
    and `:on` stand for each accent, its container and its on-color (its own,
    or the one `on_accents` names `otherwise:`). Elsewhere `:on` may be the role
    of a pair drawn on accents only: each accent's on-color, on that accent.
  - A role names only roles declared before it; a component names roles only.
  - Input defaults are rules too (`hct/3`, `derive/2`, `neutral_tone/1`): a
    contract holds no colors.

  Every mistake fails at compile time and points at its line.

  ## The contract as data

  Generators read `__contract__/0`:

      %{file: path, inputs: [input], contrast: [level], roles: [declaration],
        accents: [name], components: [component]}

  - `input`: `%{name, kind, default, harmonize}`, `kind` one of `:accent`,
    `:status`, `:neutral`, `:darkest`, `:lightest`;
  - `level`: `%{name, text, muted, mark}`, the first is the one checked;
  - `declaration`: `%{kind, name, names, group, light, dark, below, otherwise}`
    in the contract's order, `kind` one of `:role`, `:accents`, `:on_accents`,
    `:containers` (`name` for a role, `names` for accents, `below` and
    `otherwise` for on-colors);
  - `accents`: the accents' names, in order;
  - `component`: `%{name, each_accent, pairs: [%{kind, role, on: [role]}]}`.
  """

  import Spectra.Generator.Rules, only: [fail!: 3, name?: 1]

  @levels [:text, :muted, :mark]
  @placeholders [:accent, :container, :on]

  defmacro __using__(_opts) do
    quote do
      import Spectra.Generator.Contract
      import Spectra.Generator.Rules, except: [fail!: 3, hex?: 1, name?: 1]
      Module.register_attribute(__MODULE__, :spectra_nodes, accumulate: true)
      Module.put_attribute(__MODULE__, :spectra_where, nil)
      Module.put_attribute(__MODULE__, :spectra_group, nil)
      @before_compile Spectra.Generator.Contract
    end
  end

  @doc "The inputs, the key colors, each with its default."
  defmacro inputs(do: body), do: block(:inputs, nil, body, __CALLER__)

  @doc "An accent input. Without `default:` the inputs must give it."
  defmacro accent(name, opts \\ []), do: node(:accent, [name: name], opts, __CALLER__)

  @doc "A status input: `default:` a color, `harmonize:` the accent it turns toward."
  defmacro status(name, opts), do: node(:status, [name: name], opts, __CALLER__)

  @doc "The neutral input: `default: grey()` or `tinted(input, chroma: c)`."
  defmacro neutral(opts), do: node(:neutral, [name: :neutral], opts, __CALLER__)

  @doc "The darkest color input: `default:` a rule such as `neutral_tone(13)`."
  defmacro darkest(opts), do: node(:darkest, [name: :darkest], opts, __CALLER__)

  @doc "The lightest color input: `default:` a rule such as `neutral_tone(100)`."
  defmacro lightest(opts), do: node(:lightest, [name: :lightest], opts, __CALLER__)

  @doc "A contrast level: the ratio `text:`, `muted:` and `mark:` pairs need."
  defmacro contrast(name, opts), do: node(:contrast, [name: name], opts, __CALLER__)

  @doc "Roles under a heading, which targets write as a comment. Groups don't nest."
  defmacro group(doc, do: body), do: block(:group, doc, body, __CALLER__)

  @doc "A role: `light:` and `dark:`, a rule each."
  defmacro role(name, opts), do: node(:role, [name: name], opts, __CALLER__)

  @doc "A role per accent input in `names`, in their order: `light:` and `dark:`."
  defmacro accents(names, opts), do: node(:accents, [names: names], opts, __CALLER__)

  @doc "`on_<accent>` for each accent white text doesn't read on (`below:`)."
  defmacro on_accents(opts), do: node(:on_accents, [], opts, __CALLER__)

  @doc "`<accent>_container` for each accent: `light:` and `dark:`."
  defmacro containers(opts), do: node(:containers, [], opts, __CALLER__)

  @doc "A component and the pairs it draws. Option: `each_accent: true`."
  defmacro component(name, opts \\ [], do: body) do
    quote do
      unquote(node(:component, [name: name], opts, __CALLER__))
      unquote(block(:component, name, body, __CALLER__))
    end
  end

  @doc "A component's text: `role` on `on:` (one role or a list), at the level's `text:`."
  defmacro text(role, opts), do: node(:pair, [kind: :text, role: role], opts, __CALLER__)

  @doc "Muted text, placeholders: at the level's `muted:`."
  defmacro muted(role, opts), do: node(:pair, [kind: :muted, role: role], opts, __CALLER__)

  @doc "A border or mark: at the level's `mark:`."
  defmacro mark(role, opts), do: node(:pair, [kind: :mark, role: role], opts, __CALLER__)

  defp node(type, args, opts, caller) do
    quote do
      @spectra_nodes %{
        type: unquote(type),
        args: unquote(args),
        opts: unquote(opts),
        line: unquote(caller.line),
        where: @spectra_where,
        group: @spectra_group
      }
    end
  end

  defp block(type, value, body, caller) do
    quote do
      Spectra.Generator.Contract.__enter__(
        __MODULE__,
        __ENV__.file,
        unquote(caller.line),
        unquote(type),
        unquote(value)
      )

      unquote(body)
      @spectra_where nil
      @spectra_group nil
    end
  end

  @doc false
  def __enter__(mod, file, line, type, value) do
    if where = Module.get_attribute(mod, :spectra_where),
      do: fail!(file, line, "#{type} inside #{elem(where, 0)}: blocks don't nest")

    Module.put_attribute(mod, :spectra_where, {type, value})
    if type == :group, do: Module.put_attribute(mod, :spectra_group, value)
  end

  defmacro __before_compile__(env) do
    nodes = env.module |> Module.get_attribute(:spectra_nodes) |> Enum.reverse()
    contract = validate!(nodes, env.file)

    quote do
      @doc "The contract as plain data, for the generator."
      def __contract__, do: unquote(Macro.escape(contract))
    end
  end

  @doc """
  Every role a contract can have: its declared roles, its accents and containers,
  and the `on_<accent>` each accent may get.
  """
  def role_names(contract) do
    for d <- contract.roles, name <- declared(d, contract.accents), do: name
  end

  defp declared(%{kind: :role, name: name}, _), do: [name]
  defp declared(%{kind: :accents, names: names}, _), do: names
  defp declared(%{kind: :containers}, accents), do: Enum.map(accents, &container/1)
  defp declared(%{kind: :on_accents}, accents), do: Enum.map(accents, &on/1)

  @doc false
  def container(accent), do: :"#{accent}_container"
  @doc false
  def on(accent), do: :"on_#{accent}"

  # ------------------------------------------------------------ validation

  @state %{inputs: [], contrast: [], roles: [], accents: [], components: [], names: []}

  defp validate!(nodes, file) do
    state = Enum.reduce(nodes, @state, &check(&1, &2, file))
    inputs = Enum.reverse(state.inputs)

    for kind <- [:neutral, :darkest, :lightest],
        not Enum.any?(inputs, &(&1.kind == kind)),
        do: fail!(file, 1, "the contract has no #{kind} input; declare it in inputs")

    unless Enum.any?(inputs, &(&1.kind == :accent)),
      do: fail!(file, 1, "the contract has no accent input")

    if state.contrast == [], do: fail!(file, 1, "the contract has no contrast level")

    %{
      file: file,
      inputs: inputs,
      contrast: Enum.reverse(state.contrast),
      roles: Enum.reverse(state.roles),
      accents: state.accents,
      components:
        state.components
        |> Enum.reverse()
        |> Enum.map(&%{&1 | pairs: Enum.reverse(&1.pairs)})
    }
  end

  @input_types [:accent, :status, :neutral, :darkest, :lightest]
  @role_types [:role, :accents, :on_accents, :containers]

  defp check(%{type: type, line: line} = node, state, file) do
    fail = &fail!(file, line, &1)
    if not Keyword.keyword?(node.opts), do: fail.("#{type}: options must be a keyword list")
    where = node.where && elem(node.where, 0)

    cond do
      type in @input_types and where != :inputs ->
        fail.("#{type} #{inspect(node.args[:name])}: declare inputs inside inputs do … end")

      type not in @input_types and where == :inputs ->
        fail.("#{type} inside inputs: only accent, status, neutral, darkest and lightest")

      type == :pair and where != :component ->
        fail.("#{node.args[:kind]} #{inspect(node.args[:role])}: a pair belongs in a component")

      type in @role_types and where not in [nil, :group] ->
        fail.("#{type} inside #{where}: roles go at the top or in a group")

      true ->
        :ok
    end

    check(type, node, state, fail)
  end

  defp check(type, node, state, fail) when type in @input_types do
    name = node.args[:name]
    unless name?(name), do: fail.("#{type} #{inspect(name)}: name must be a snake_case atom")

    if Enum.any?(state.inputs, &(&1.name == name)),
      do: fail.("#{type} #{inspect(name)} is declared twice")

    allowed = if type == :status, do: [:default, :harmonize], else: [:default]
    known_keys!(node.opts, allowed, fail, "#{type} #{inspect(name)}")
    default = node.opts[:default]
    harmonize = node.opts[:harmonize]
    accents = for %{kind: :accent, name: n} <- state.inputs, do: n
    kinds = Enum.map(state.inputs, & &1.kind)

    error =
      case {type, default} do
        {:accent, nil} ->
          nil

        {:accent, {:derive, from, opts}} ->
          derive_error(from, opts, accents)

        {:accent, other} ->
          hct_error(other)

        {:status, nil} ->
          "a status needs a default:, hct(…)"

        {:status, other} ->
          hct_error(other)

        {:neutral, :grey} ->
          nil

        {:neutral, {:tinted, from, opts}} ->
          tinted_error(from, opts, accents) ||
            if derived?(state.inputs, from),
              do:
                "tinted: #{inspect(from)} is derived, and a derived accent reads the lightest color, which reads the neutral: they would read each other in a circle"

        {:neutral, _} ->
          "default: is grey() or tinted(input, chroma: c)"

        {_, {:neutral_tone, t}} ->
          if :neutral in kinds, do: tone_error(t), else: "declare neutral before it"

        {_, _} ->
          "default: is neutral_tone(t); a contract holds no colors"
      end

    error =
      error ||
        cond do
          type != :status or harmonize == nil ->
            nil

          harmonize not in accents ->
            "harmonize: names an accent input declared before it, got #{inspect(harmonize)}"

          derived?(state.inputs, harmonize, :apart) ->
            "harmonize: #{inspect(harmonize)} is derived with apart:, which reads every status: they would read each other in a circle"

          true ->
            nil
        end

    if error, do: fail.("#{type} #{inspect(name)}: #{error}")

    input = %{name: name, kind: type, default: default, harmonize: harmonize}
    %{state | inputs: [input | state.inputs]}
  end

  defp check(:contrast, node, state, fail) do
    name = node.args[:name]
    unless name?(name), do: fail.("contrast #{inspect(name)}: name must be a snake_case atom")

    if Enum.any?(state.contrast, &(&1.name == name)),
      do: fail.("contrast #{inspect(name)} is declared twice")

    if Enum.sort(Keyword.keys(node.opts)) != Enum.sort(@levels) or
         not Enum.all?(Keyword.values(node.opts), &(is_number(&1) and &1 >= 1 and &1 <= 21)),
       do: fail.("contrast #{inspect(name)}: give text:, muted: and mark:, each a ratio 1–21")

    level = Map.new([{:name, name} | node.opts])
    %{state | contrast: [level | state.contrast]}
  end

  defp check(:role, node, state, fail) do
    name = node.args[:name]
    what = "role #{inspect(name)}"
    unless name?(name), do: fail.("#{what}: name must be a snake_case atom")
    new_names!([name], state, fail)
    {light, dark} = modes!(node.opts, [], what, fail)
    rule!(light, :light, :neutral, [], state, fail, what)
    rule!(dark, :dark, :neutral, [], state, fail, what)
    declaration = %{declaration(node, :role) | name: name, light: light, dark: dark}
    %{state | roles: [declaration | state.roles], names: [name | state.names]}
  end

  defp check(:accents, node, state, fail) do
    names = node.args[:names]
    if state.accents != [], do: fail.("accents are declared twice")
    inputs = for %{kind: k, name: n} <- state.inputs, k in [:accent, :status], do: n

    unless is_list(names) and names != [] and Enum.all?(names, &(&1 in inputs)) and
             names == Enum.uniq(names),
           do: fail.("accents: name accent and status inputs, each once, got #{inspect(names)}")

    new_names!(names, state, fail)
    {light, dark} = modes!(node.opts, [], "accents", fail)
    rule!(light, :light, :accent, [], state, fail, "accents")
    rule!(dark, :dark, :accent, [:keep_from, :apart], state, fail, "accents")
    declaration = %{declaration(node, :accents) | names: names, light: light, dark: dark}

    %{
      state
      | roles: [declaration | state.roles],
        accents: names,
        names: Enum.reverse(names) ++ state.names
    }
  end

  defp check(kind, node, state, fail) when kind in [:on_accents, :containers] do
    if state.accents == [], do: fail.("#{kind}: declare the accents before it")

    if Enum.any?(state.roles, &(&1.kind == kind)),
      do: fail.("#{kind} are declared twice")

    names = Enum.map(state.accents, if(kind == :containers, do: &container/1, else: &on/1))
    new_names!(names, state, fail)
    extra = if kind == :on_accents, do: [:below, :otherwise], else: []
    {light, dark} = modes!(node.opts, extra, "#{kind}", fail)
    context = if kind == :containers, do: :accent, else: :neutral
    options = if kind == :containers, do: [:until, :step], else: []
    rule!(light, :light, context, [], state, fail, "#{kind}")
    rule!(dark, :dark, context, options, state, fail, "#{kind}")

    below = node.opts[:below]

    otherwise = node.opts[:otherwise]

    if kind == :on_accents and not (is_number(below) and below >= 1),
      do: fail.("on_accents: below: is a contrast ratio, got #{inspect(below)}")

    if kind == :on_accents and otherwise not in state.names,
      do:
        fail.(
          "on_accents: otherwise: names the on-color declared before it that the other accents take, got #{inspect(otherwise)}"
        )

    declaration = %{
      declaration(node, kind)
      | light: light,
        dark: dark,
        below: below,
        otherwise: otherwise
    }

    %{state | roles: [declaration | state.roles], names: Enum.reverse(names) ++ state.names}
  end

  defp check(:component, node, state, fail) do
    name = node.args[:name]
    what = "component #{inspect(name)}"
    unless name?(name), do: fail.("#{what}: name must be a snake_case atom")
    if Enum.any?(state.components, &(&1.name == name)), do: fail.("#{what} is declared twice")
    known_keys!(node.opts, [:each_accent], fail, what)
    each = Keyword.get(node.opts, :each_accent, false)
    unless is_boolean(each), do: fail.("#{what}: each_accent: is true or false")
    if each and state.accents == [], do: fail.("#{what}: declare the accents before it")
    component = %{name: name, each_accent: each, pairs: []}
    %{state | components: [component | state.components]}
  end

  defp check(:pair, node, state, fail) do
    [component | rest] = state.components
    %{kind: kind, role: role} = Map.new(node.args)
    what = "#{kind} #{inspect(role)}"
    known_keys!(node.opts, [:on], fail, what)
    on = List.wrap(node.opts[:on])
    if on == [], do: fail.("#{what}: on: names the roles it is drawn on")

    if :on in [role | on] and not Enum.any?(state.roles, &(&1.kind == :on_accents)),
      do: fail.("#{what}: :on stands for an accent's on-color; declare on_accents before it")

    # Outside each_accent, :on as the role is the on-color of each accent it's drawn on.
    on_each = role == :on and not component.each_accent

    if on_each and not Enum.all?(on, &(&1 in state.accents)),
      do: fail.("#{what}: :on here is each accent's on-color, so on: names accents only")

    for name <- [role | on] do
      cond do
        name in state.names ->
          :ok

        component.each_accent and name in @placeholders ->
          :ok

        on_each and name == :on ->
          :ok

        name in @placeholders ->
          fail.(
            "#{what}: #{inspect(name)} stands for an accent only in a component with each_accent: true"
          )

        true ->
          fail.(
            "#{what}: #{inspect(name)} is not a role declared before it; components name roles only"
          )
      end
    end

    pair = %{kind: kind, role: role, on: on}
    %{state | components: [%{component | pairs: [pair | component.pairs]} | rest]}
  end

  defp declaration(node, kind),
    do: %{
      kind: kind,
      name: nil,
      names: nil,
      group: node.group,
      light: nil,
      dark: nil,
      below: nil,
      otherwise: nil
    }

  defp new_names!(names, state, fail) do
    for name <- names, name in state.names, do: fail.("role #{inspect(name)} is declared twice")
  end

  defp modes!(opts, extra, what, fail) do
    known_keys!(opts, [:light, :dark | extra], fail, what)

    for mode <- [:light, :dark],
        not Keyword.has_key?(opts, mode),
        do: fail.("#{what}: missing #{mode}: (every role has a value per mode)")

    {opts[:light], opts[:dark]}
  end

  defp known_keys!(opts, allowed, fail, what) do
    case Keyword.keys(opts) -- allowed do
      [] -> :ok
      extra -> fail.("#{what}: unknown option #{Enum.map_join(extra, ", ", &inspect/1)}")
    end
  end

  # A role's rule in a mode. `context` is :accent where tone/1 reads an accent's palette;
  # `options` are the tone/2 options this declaration allows.
  defp rule!(rule, mode, context, options, state, fail, what) do
    error =
      case rule do
        anchor when anchor in [:lightest, :darkest] ->
          nil

        :input ->
          if context == :accent and mode == :light,
            do: nil,
            else: "input() is an accent's light value only"

        {:tone, t, opts} ->
          cond do
            context != :accent -> "tone/1 reads an accent's palette; use neutral_tone/1 here"
            tone_error(t) -> tone_error(t)
            true -> tone_options_error(opts, options)
          end

        {:neutral_tone, t} ->
          tone_error(t)

        {:from, anchor, n} ->
          if anchor in [:darkest, :lightest] and is_integer(n),
            do: nil,
            else: "from(:darkest | :lightest, n), n a whole number of tones"

        {type, level, opts} when type in [:reach, :light_or_reach] ->
          unknown =
            if Keyword.keyword?(opts),
              do: Enum.reject(List.wrap(opts[:on]), &(&1 in state.names)),
              else: []

          cond do
            type == :light_or_reach and mode != :dark ->
              "light_or_reach is a dark value only"

            level not in @levels ->
              "#{type}: the level is :text, :muted or :mark"

            not Keyword.keyword?(opts) or Keyword.keys(opts) != [:on] ->
              "#{type}(level, on: roles)"

            unknown != [] ->
              "#{type}: on: names roles declared before it, got #{inspect(unknown)}"

            true ->
              nil
          end

        hex when is_binary(hex) ->
          "a contract holds no colors; write a rule (the inputs give the colors)"

        other ->
          "unknown rule #{inspect(other)}"
      end

    if error, do: fail.("#{what}: #{mode}: #{error}")
  end

  defp tone_error(t),
    do:
      if(is_number(t) and t >= 0 and t <= 100,
        do: nil,
        else: "a tone is 0–100, got #{inspect(t)}"
      )

  defp tone_options_error(opts, allowed) do
    extra = if Keyword.keyword?(opts), do: Keyword.keys(opts) -- allowed, else: []

    cond do
      not Keyword.keyword?(opts) ->
        "tone options must be a keyword list"

      extra != [] ->
        "tone: option #{Enum.map_join(extra, ", ", &inspect/1)} isn't allowed here"

      Keyword.has_key?(opts, :keep_from) and tone_error(opts[:keep_from]) ->
        "keep_from: " <> tone_error(opts[:keep_from])

      Keyword.has_key?(opts, :apart) and
          not match?(
            {d, lo, hi} when is_number(d) and is_number(lo) and is_number(hi),
            opts[:apart]
          ) ->
        "apart: is {ΔE, tone of the earlier, tone of the later}"

      Keyword.has_key?(opts, :until) != Keyword.has_key?(opts, :step) ->
        "until: and step: go together"

      Keyword.has_key?(opts, :until) and opts[:until] not in @levels ->
        "until: is :text, :muted or :mark"

      Keyword.has_key?(opts, :step) and not (is_integer(opts[:step]) and opts[:step] != 0) ->
        "step: is a whole number of tones, not 0"

      true ->
        nil
    end
  end

  defp hct_error({:hct, h, c, t}) do
    if is_number(h) and is_number(c) and c >= 0 and is_number(t) and t >= 0 and t <= 100,
      do: nil,
      else: "hct(hue, chroma, tone): numbers, chroma ≥ 0, tone 0–100"
  end

  defp hct_error(_),
    do: "default: is hct(…) or derive(…); a contract holds no colors"

  defp derive_error(from, opts, accents) do
    cond do
      from not in accents ->
        "derive: names an accent input declared before it, got #{inspect(from)}"

      not Keyword.keyword?(opts) or Keyword.keys(opts) -- [:turn, :chroma, :tone, :apart] != [] ->
        "derive(input, turn: degrees, chroma: c, tone: t, apart: ΔE)"

      not Enum.all?(Keyword.values(opts), &is_number/1) ->
        "derive: turn:, chroma:, tone: and apart: are numbers"

      Keyword.has_key?(opts, :apart) and not Keyword.has_key?(opts, :tone) ->
        "derive: apart: moves tone: darker; give tone: too"

      Keyword.has_key?(opts, :tone) and tone_error(opts[:tone]) ->
        "derive: " <> tone_error(opts[:tone])

      true ->
        nil
    end
  end

  # Whether `name` is an accent the contract derives (with `option`, if given). Unless the
  # inputs give it, it reads other inputs, so they can't read it back.
  defp derived?(inputs, name, option \\ nil) do
    Enum.any?(inputs, fn
      %{name: ^name, default: {:derive, _, opts}} ->
        option == nil or Keyword.has_key?(opts, option)

      _ ->
        false
    end)
  end

  defp tinted_error(from, opts, accents) do
    cond do
      from not in accents ->
        "tinted: names an accent input declared before it"

      not (Keyword.keyword?(opts) and Keyword.keys(opts) == [:chroma] and is_number(opts[:chroma])) ->
        "tinted(input, chroma: c)"

      true ->
        nil
    end
  end
end
