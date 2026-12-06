defmodule Spectra.Generator.System do
  @moduledoc """
  Builds a color system from its inputs (`Spectra.Generator.Inputs`) and the
  contract they name: the key colors with the contract's defaults for what the
  inputs leave out, the Roles in every mode by the contract's rules, the
  Palette they use, and the checks' findings (`Spectra.Generator.Checks`).

  The inputs are built first, each after the ones it reads (`resolve/4`): a
  color the inputs give reads nothing; a derived accent reads its source, the
  lightest color and, with `apart:`, the accent and status colors that aren't
  derived; a harmonized status reads its accent; a tinted neutral its accent;
  darkest and lightest the neutral. The contract refuses defaults that would
  read each other in a circle; inputs that close one (a neutral they tint
  toward an accent the contract derives) raise here.

  A pure function from plain data to plain data, so inputs made at runtime
  (`Spectra.Generator.Inputs.new/2`) build the same way as an inputs module.

  A color a rule generates in a hue takes one of the inputs' own colors where
  that one, in the same hue, has the same name (hue and rounded tone): the
  inputs' color is kept, and one name never stands for two colors.

  ## The system as data

      %{name: name, contract: module, files: [path], modes: [:light, :dark],
        level: name, inputs: [input], palette: [color], darkest: name,
        lightest: name, roles: [role], findings: [finding]}

  - `input`: `%{name, kind, hex, as, given}`, `given` false where the contract's
    default made it;
  - `color`: `%{name, hue, tone, hex}`, named by its hue (the input's `as:`) and
    its tone rounded (`:blue_51`), in the order of the inputs, then by tone;
  - `role`: `%{name, group, values: %{light: color, dark: color}}`, each value
    a palette color's name, in the contract's order;
  - `finding`: see `Spectra.Generator.Checks`.
  """

  alias Spectra.Generator.Checks
  alias Spectra.Generator.Contract
  alias Spectra.Generator.Contrast
  alias Spectra.Generator.Hct
  alias Spectra.Generator.Hct.Color

  @modes [:light, :dark]

  @doc "The system of `source`, a target's inputs (`__inputs__/0`), as described in the module doc."
  def build(source) do
    contract = source.contract.__contract__()
    level = hd(contract.contrast)
    inputs = inputs(contract, source, level)

    ctx = %{
      contract: contract,
      source: source,
      level: level,
      inputs: inputs,
      own: own(contract, source, inputs),
      lo: Float.ceil(inputs.darkest.tone),
      hi: Float.floor(inputs.lightest.tone)
    }

    {roles, light} = evaluate(ctx, :light, expand(contract, source), %{})
    {roles, dark} = evaluate(ctx, :dark, roles, light)
    roles = flat(roles)
    values = %{light: light, dark: dark}

    {palette, names, collisions} = name_palette(ctx, roles, values)

    system = %{
      name: source.name,
      contract: source.contract,
      files: Enum.reject([contract.file, source.file], &is_nil/1),
      modes: @modes,
      level: level.name,
      inputs:
        for i <- contract.inputs do
          Map.take(Map.fetch!(inputs, i.name), [:name, :kind, :hex, :as, :given])
        end,
      palette: palette,
      darkest: Map.fetch!(names, {inputs.darkest.hex, inputs.neutral.as}),
      lightest: Map.fetch!(names, {inputs.lightest.hex, inputs.neutral.as}),
      roles:
        for r <- roles do
          %{
            name: r.name,
            group: r.group,
            values: Map.new(@modes, &{&1, Map.fetch!(names, key(values[&1][r.name]))})
          }
        end
    }

    hex =
      Map.new(@modes, fn mode -> {mode, Map.new(values[mode], fn {r, v} -> {r, v.hex} end)} end)

    Map.put(system, :findings, Checks.run(system, ctx, hex, collisions))
  end

  # ------------------------------------------------------------ inputs

  # Every input, each after the ones it reads: a derived accent reads its source and the
  # lightest color, a harmonized status its accent, a tinted neutral its accent, and the
  # darkest and lightest the neutral.
  defp inputs(contract, source, level) do
    by_name = Map.new(contract.inputs, &{&1.name, &1})
    colors = Map.new(source.colors, &{&1.input, &1})
    env = %{by_name: by_name, colors: colors, source: source, level: level}
    Enum.reduce(contract.inputs, %{}, &resolve(&1.name, &2, env, []))
  end

  defp resolve(name, acc, env, path) do
    cond do
      Map.has_key?(acc, name) ->
        acc

      name in path ->
        raise ArgumentError,
              "the inputs read each other in a circle: #{Enum.map_join(Enum.reverse([name | path]), " → ", &inspect/1)}"

      true ->
        input = Map.fetch!(env.by_name, name)
        acc = Enum.reduce(reads(input, env), acc, &resolve(&1, &2, env, [name | path]))
        Map.put(acc, name, input(input, acc, env))
    end
  end

  defp reads(%{kind: kind} = input, env) when kind in [:accent, :status] do
    case {env.colors[input.name], input.default} do
      {nil, {:derive, from, opts}} ->
        [from, :lightest] ++ if(opts[:apart], do: others(input, env), else: [])

      {nil, {:hct, _, _, _}} ->
        List.wrap(input.harmonize)

      _ ->
        []
    end
  end

  defp reads(%{kind: :neutral} = input, env) do
    case if(env.source.neutral, do: env.source.neutral.value, else: input.default) do
      {:tinted, from, _} -> [from]
      _ -> []
    end
  end

  defp reads(_anchor, _env), do: [:neutral]

  # The accent and status colors a derived one keeps apart from: every one but the derived.
  defp others(input, env) do
    for {name, %{kind: kind} = other} <- env.by_name,
        kind in [:accent, :status],
        name != input.name,
        env.colors[name] != nil or not match?({:derive, _, _}, other.default),
        do: name
  end

  defp input(%{kind: kind} = input, acc, env) when kind in [:accent, :status] do
    case env.colors[input.name] do
      %{hex: hex, as: as} -> color(input, hex, as, true)
      nil -> color(input, default(input, acc, env.level), input.name, false)
    end
  end

  defp input(%{kind: :neutral} = input, acc, env) do
    {value, as} =
      if env.source.neutral,
        do: {env.source.neutral.value, env.source.neutral.as},
        else: {input.default, :neutral}

    {hue, chroma} =
      case value do
        :grey -> {0.0, 0.0}
        {:tinted, from, chroma: c} -> {acc[from].hue, c}
      end

    %{
      name: :neutral,
      kind: :neutral,
      hue: hue,
      chroma: chroma,
      as: as,
      hex: nil,
      given: env.source.neutral != nil
    }
  end

  defp input(%{kind: anchor, default: {:neutral_tone, t}} = input, acc, env) do
    neutral = acc.neutral

    case Map.fetch!(env.source, anchor) do
      nil -> color(input, Hct.tone(neutral.hue, neutral.chroma, t), neutral.as, false)
      hex -> color(input, hex, neutral.as, true)
    end
  end

  defp color(input, hex, as, given) do
    {hue, chroma, tone} = Hct.from_hex(hex)

    %{
      name: input.name,
      kind: input.kind,
      hex: hex,
      hue: hue,
      chroma: chroma,
      tone: tone,
      as: as,
      given: given
    }
  end

  defp default(%{default: {:hct, h, c, t}, harmonize: toward}, acc, _level) do
    hex = Hct.to_hex(h, c, t)
    if toward, do: Hct.harmonize(hex, acc[toward].hex), else: hex
  end

  # The input's hue turned, at `tone:`, or else at the lightest tone where the lightest
  # color as text on it reads.
  defp default(%{default: {:derive, from, opts}}, acc, level) do
    source = acc[from]
    hue = Color.sanitize_degrees(source.hue + Keyword.get(opts, :turn, 0) * 1.0)
    chroma = Keyword.get(opts, :chroma, source.chroma)

    case opts[:tone] do
      nil ->
        Enum.find_value(100..0//-1, fn t ->
          hex = Hct.tone(hue, chroma, t)
          if Contrast.ratio(acc.lightest.hex, hex) >= level.text, do: hex
        end)

      t ->
        case opts[:apart] do
          nil -> Hct.tone(hue, chroma, t)
          d -> apart_from(hue, chroma, t, d, acc)
        end
    end
  end

  # The first of tone `t`, 5 darker, … down to 20, that is ΔE `d` from every accent and
  # status color made so far; the farthest one when none is.
  defp apart_from(hue, chroma, t, d, acc) do
    others = for {_, %{kind: kind, hex: hex}} <- acc, kind in [:accent, :status], do: hex
    nearest = fn hex -> Enum.min(Enum.map(others, &Hct.distance(hex, &1)), fn -> 100.0 end) end
    tones = Enum.map(t..min(t, 20)//-5, &Hct.tone(hue, chroma, &1))
    Enum.find(tones, &(nearest.(&1) >= d)) || Enum.max_by(tones, nearest)
  end

  # The inputs' own colors by hue and rounded tone: the key colors given, and the light
  # and dark values kept, each in the hue of the role it is for.
  defp own(contract, source, inputs) do
    from_inputs =
      for {_, %{given: true, hex: hex} = i} <- inputs, is_binary(hex), do: {i.as, hex}

    from_kept =
      for {role, "#" <> _ = hex} <- source.light ++ source.dark,
          do: {palette_of(%{inputs: inputs}, role_palette(contract, role)).as, hex}

    Enum.reduce(from_inputs ++ from_kept, %{}, fn {as, hex}, acc ->
      Map.put_new(acc, {as, round(Hct.tone(hex))}, hex)
    end)
  end

  # The palette a role's `tone/1` reads: its accent's for an accent and its container,
  # the neutral's for the others (as `expand/2` gives them).
  defp role_palette(contract, role),
    do: Enum.find(contract.accents, :neutral, &(role in [&1, Contract.container(&1)]))

  # ------------------------------------------------------------ roles

  # The contract's declarations as roles; `on_accents` stays a declaration until the
  # light accents are known.
  defp expand(contract, source) do
    overrides = %{light: Map.new(source.light), dark: Map.new(source.dark)}

    Enum.flat_map(contract.roles, fn d ->
      role = fn name, palette ->
        %{
          name: name,
          group: d.group,
          palette: palette,
          kind: d.kind,
          light: Map.get(overrides.light, name, d.light),
          dark: Map.get(overrides.dark, name, d.dark)
        }
      end

      case d.kind do
        :role ->
          [role.(d.name, :neutral)]

        :accents ->
          [%{kind: :accent_set, roles: Enum.map(d.names, &role.(&1, &1))}]

        :containers ->
          Enum.map(contract.accents, &Map.put(role.(Contract.container(&1), &1), :accent, &1))

        :on_accents ->
          [Map.put(d, :overrides, overrides)]
      end
    end)
  end

  # Evaluates every role in `mode`, in order. Returns the roles (with `on_accents`
  # expanded) and their values, `%{role => %{hex, hue}}`. The accents are one set, so
  # in dark they move apart before the roles after them read them.
  defp evaluate(ctx, mode, roles, light) do
    {roles, values} =
      Enum.reduce(roles, {[], %{}}, fn
        %{kind: :accent_set, roles: accents} = set, {done, values} ->
          values = Enum.reduce(accents, values, &put_value(ctx, mode, &1, &2, light))
          values = if mode == :dark, do: apart(ctx, accents, values), else: values
          {[set | done], values}

        %{kind: :on_accents} = d, {done, values} ->
          on =
            for accent <- ctx.contract.accents,
                accent not in ctx.source.white_on,
                Contrast.ratio(ctx.inputs.lightest.hex, values[accent].hex) < d.below do
              name = Contract.on(accent)

              %{
                name: name,
                group: d.group,
                palette: :neutral,
                kind: :on,
                light: Map.get(d.overrides.light, name, d.light),
                dark: Map.get(d.overrides.dark, name, d.dark)
              }
            end

          {Enum.reverse(on) ++ done,
           Enum.reduce(on, values, &put_value(ctx, mode, &1, &2, light))}

        role, {done, values} ->
          {[role | done], put_value(ctx, mode, role, values, light)}
      end)

    {Enum.reverse(roles), values}
  end

  defp put_value(ctx, mode, role, values, light) do
    rule = if mode == :light, do: role.light, else: role.dark
    Map.put(values, role.name, rule(ctx, rule, role, values, light))
  end

  # The roles in order, the accents' set opened.
  defp flat(roles),
    do: Enum.flat_map(roles, &if(&1.kind == :accent_set, do: &1.roles, else: [&1]))

  # A role's value by its rule: `values` are the mode's values so far, `light` the light
  # values (for a dark rule that reads them).
  defp rule(ctx, anchor, _role, _values, _light) when anchor in [:lightest, :darkest],
    do: %{hex: ctx.inputs[anchor].hex, hue: ctx.inputs.neutral.as}

  defp rule(ctx, :input, role, _values, _light) do
    input = ctx.inputs[role.palette]
    %{hex: input.hex, hue: input.as}
  end

  defp rule(ctx, "#" <> _ = hex, role, _values, _light),
    do: %{hex: hex, hue: palette_of(ctx, role.palette).as}

  defp rule(ctx, {:tone, t, opts}, role, values, light) do
    cond do
      # An accent at `keep_from` or above keeps its light value in dark.
      kept?(ctx, role, opts) ->
        light[role.name]

      opts[:until] ->
        container_until(ctx, role, t, opts, values)

      true ->
        tone(ctx, role.palette, t)
    end
  end

  defp rule(ctx, {:neutral_tone, t}, _role, _values, _light), do: tone(ctx, :neutral, t)

  defp rule(ctx, {:from, anchor, n}, _role, _values, _light) do
    t = round(ctx.inputs[anchor].tone) + n
    tone(ctx, :neutral, t |> max(0) |> min(100))
  end

  defp rule(ctx, {:reach, level, opts}, _role, values, _light),
    do: reach(ctx, level, Enum.map(List.wrap(opts[:on]), &values[&1].hex))

  defp rule(ctx, {:light_or_reach, level, opts}, role, values, light) do
    backgrounds = Enum.map(List.wrap(opts[:on]), &values[&1].hex)
    need = Map.fetch!(ctx.level, level)
    own = light[role.name]

    if Enum.all?(backgrounds, &(Contrast.ratio(own.hex, &1) >= need)),
      do: own,
      else: reach(ctx, level, backgrounds)
  end

  # Tone `t` of the container's palette, moved `step` at a time, within the darkest and
  # lightest, until its accent reads on it; the last tone tried when none does.
  defp container_until(ctx, role, t, opts, values) do
    fg = values[role.accent].hex
    need = Map.fetch!(ctx.level, opts[:until])

    t
    |> Stream.iterate(&(&1 + opts[:step]))
    |> Stream.take_while(&(&1 >= ctx.lo and &1 <= ctx.hi))
    |> Stream.map(&tone(ctx, role.palette, &1))
    |> Enum.reduce_while(nil, fn v, _ ->
      if Contrast.ratio(fg, v.hex) >= need, do: {:halt, v}, else: {:cont, v}
    end)
    |> Kernel.||(tone(ctx, role.palette, t))
  end

  # The neutral tone nearest the first background that reaches `level` on every one,
  # moving away from it (darker on a light background); the darkest or lightest color
  # when none does.
  defp reach(ctx, level, [first | _] = backgrounds) do
    need = Map.fetch!(ctx.level, level)
    start = round(Hct.tone(first))

    {stop, anchor} =
      if Hct.tone(first) >= 50,
        do: {trunc(ctx.lo), :darkest},
        else: {trunc(ctx.hi), :lightest}

    Enum.find_value(start..stop//if(stop < start, do: -1, else: 1), fn t ->
      v = tone(ctx, :neutral, t)
      if Enum.all?(backgrounds, &(Contrast.ratio(v.hex, &1) >= need)), do: v
    end) || %{hex: ctx.inputs[anchor].hex, hue: ctx.inputs.neutral.as}
  end

  # Two accents whose dark values land within ΔE `d` of each other move apart: the
  # earlier to `lo`, the later to `hi`. Accents that kept their light value stay.
  defp apart(ctx, roles, values) do
    accents = for %{dark: {:tone, _, opts}} = r <- roles, opts[:apart], do: {r, opts}

    pairs =
      for {{a, opts}, i} <- Enum.with_index(accents),
          {{b, _}, j} <- Enum.with_index(accents),
          i < j,
          not kept?(ctx, a, opts) and not kept?(ctx, b, opts),
          {d, _, _} = opts[:apart],
          Hct.distance(values[a.name].hex, values[b.name].hex) < d,
          do: {a, b, opts[:apart]}

    Enum.reduce(pairs, values, fn {a, b, {_, lo, hi}}, acc ->
      acc
      |> Map.put(a.name, tone(ctx, a.palette, lo))
      |> Map.put(b.name, tone(ctx, b.palette, hi))
    end)
  end

  defp kept?(ctx, role, opts),
    do: opts[:keep_from] != nil and ctx.inputs[role.palette].tone >= opts[:keep_from]

  # Tone `t` of a palette, or the inputs' own color of that name.
  defp tone(ctx, palette, t) do
    p = palette_of(ctx, palette)

    case Map.fetch(ctx.own, {p.as, round(t)}) do
      {:ok, hex} -> %{hex: hex, hue: p.as}
      :error -> %{hex: Hct.tone(p.hue, p.chroma, t), hue: p.as}
    end
  end

  defp palette_of(ctx, name), do: Map.fetch!(ctx.inputs, name)

  # ------------------------------------------------------------ palette

  defp key(%{hex: hex, hue: hue}), do: {hex, hue}

  # Every color the roles use, and the darkest and lightest, each named by its hue and
  # tone. Returns the palette, `{hex, hue} => name`, and the names given to two colors
  # (two of the inputs' own colors, as generated ones take the inputs').
  defp name_palette(ctx, roles, values) do
    used =
      [ctx.inputs.darkest, ctx.inputs.lightest]
      |> Enum.map(&{&1.hex, ctx.inputs.neutral.as})
      |> Kernel.++(for mode <- @modes, r <- roles, do: key(values[mode][r.name]))
      |> Enum.uniq()

    order =
      ctx.contract.inputs
      |> Enum.filter(&(&1.kind in [:accent, :status, :neutral]))
      |> Enum.map(&ctx.inputs[&1.name].as)
      |> Enum.uniq()
      |> Enum.with_index()
      |> Map.new()

    palette =
      used
      |> Enum.map(fn {hex, hue} ->
        tone = Hct.tone(hex)
        %{name: :"#{hue}_#{round(tone)}", hue: hue, tone: round(tone), hex: hex, exact: tone}
      end)
      |> Enum.sort_by(&{Map.fetch!(order, &1.hue), &1.exact})

    collisions =
      palette
      |> Enum.group_by(& &1.name)
      |> Enum.filter(fn {_, colors} -> length(colors) > 1 end)
      |> Enum.map(fn {name, colors} -> {name, Enum.map(colors, & &1.hex)} end)

    names = Map.new(palette, &{{&1.hex, &1.hue}, &1.name})
    {palette |> Enum.uniq_by(& &1.name) |> Enum.map(&Map.delete(&1, :exact)), names, collisions}
  end
end
