defmodule Spectra.Generator.System do
  @moduledoc """
  Builds a color system from a brand (`Spectra.Generator.Brand`) and the
  contract it names: the brand's inputs with the contract's defaults for what
  it leaves out, the Roles in every mode by the contract's rules, the Palette
  they use, and the checks' findings (`Spectra.Generator.Checks`).

  A pure function from plain data to plain data, so a brand made at runtime
  (`Spectra.Generator.Brand.new/2`) builds the same way as a brand module.

  ## The system as data

      %{brand: name, contract: module, files: [path], modes: [:light, :dark],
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

  @doc "The system of `brand`, as described in the module doc."
  def build(brand) do
    contract = brand.contract.__contract__()
    level = hd(contract.contrast)
    inputs = inputs(contract, brand, level)

    ctx = %{
      contract: contract,
      brand: brand,
      level: level,
      inputs: inputs,
      lo: Float.ceil(inputs.darkest.tone),
      hi: Float.floor(inputs.lightest.tone)
    }

    {roles, light} = evaluate(ctx, :light, expand(contract, brand), %{})
    {roles, dark} = evaluate(ctx, :dark, roles, light)
    roles = flat(roles)
    values = %{light: light, dark: dark}

    {palette, names, collisions} = palette(ctx, roles, values)

    system = %{
      brand: brand.name,
      contract: brand.contract,
      files: Enum.reject([contract.file, brand.file], &is_nil/1),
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

  defp inputs(contract, brand, level) do
    given = Map.new(brand.colors, &{&1.input, &1})

    Enum.reduce(contract.inputs, %{}, fn input, acc ->
      value =
        case input.kind do
          kind when kind in [:accent, :status] ->
            case given[input.name] do
              %{hex: hex, as: as} -> color(input, hex, as, true)
              nil -> color(input, default(input, acc, level), input.name, false)
            end

          :neutral ->
            {value, as} =
              if brand.neutral,
                do: {brand.neutral.value, brand.neutral.as},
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
              given: brand.neutral != nil
            }

          anchor ->
            neutral = acc.neutral

            {hex, given} =
              case {Map.fetch!(brand, anchor), input.default} do
                {nil, {:neutral_tone, t}} -> {Hct.tone(neutral.hue, neutral.chroma, t), false}
                {nil, hex} -> {hex, false}
                {hex, _} -> {hex, true}
              end

            color(input, hex, neutral.as, given)
        end

      Map.put(acc, input.name, value)
    end)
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

  # The input's hue turned, at the lightest tone where white text on it reads.
  defp default(%{default: {:derive, from, opts}}, acc, level) do
    source = acc[from]
    hue = Color.sanitize_degrees(source.hue + Keyword.get(opts, :turn, 0) * 1.0)
    chroma = Keyword.get(opts, :chroma, source.chroma)

    Enum.find_value(100..0//-1, fn t ->
      hex = Hct.tone(hue, chroma, t)
      if Contrast.ratio("#FFFFFF", hex) >= level.text, do: hex
    end)
  end

  defp default(%{default: hex}, _acc, _level), do: hex

  # ------------------------------------------------------------ roles

  # The contract's declarations as roles; `on_accents` stays a declaration until the
  # light accents are known.
  defp expand(contract, brand) do
    overrides = Map.new(brand.light)

    Enum.flat_map(contract.roles, fn d ->
      role = fn name, palette ->
        %{
          name: name,
          group: d.group,
          palette: palette,
          kind: d.kind,
          light: Map.get(overrides, name, d.light),
          dark: d.dark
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
          values =
            Enum.reduce(accents, values, fn r, acc ->
              Map.put(acc, r.name, rule(ctx, mode, rule_of(r, mode), r, acc, light))
            end)

          values = if mode == :dark, do: apart(ctx, accents, values), else: values
          {[set | done], values}

        %{kind: :on_accents} = d, {done, values} ->
          on =
            for accent <- ctx.contract.accents,
                accent not in ctx.brand.white_on,
                Contrast.ratio(ctx.inputs.lightest.hex, values[accent].hex) < d.below do
              name = Contract.on(accent)

              %{
                name: name,
                group: d.group,
                palette: :neutral,
                kind: :on,
                light: Map.get(d.overrides, name, d.light),
                dark: d.dark
              }
            end

          values =
            Enum.reduce(on, values, fn r, acc ->
              Map.put(acc, r.name, rule(ctx, mode, rule_of(r, mode), r, acc, light))
            end)

          {Enum.reverse(on) ++ done, values}

        role, {done, values} ->
          {[role | done],
           Map.put(values, role.name, rule(ctx, mode, rule_of(role, mode), role, values, light))}
      end)

    {Enum.reverse(roles), values}
  end

  # The roles in order, the accents' set opened.
  defp flat(roles),
    do: Enum.flat_map(roles, &if(&1.kind == :accent_set, do: &1.roles, else: [&1]))

  defp rule_of(role, :light), do: role.light
  defp rule_of(role, :dark), do: role.dark

  defp rule(ctx, _mode, anchor, _role, _values, _light) when anchor in [:lightest, :darkest],
    do: %{hex: ctx.inputs[anchor].hex, hue: ctx.inputs.neutral.as}

  defp rule(ctx, _mode, :input, role, _values, _light) do
    input = ctx.inputs[role.palette]
    %{hex: input.hex, hue: input.as}
  end

  defp rule(ctx, _mode, "#" <> _ = hex, role, _values, _light),
    do: %{hex: hex, hue: palette(ctx, role.palette).as}

  defp rule(ctx, _mode, {:tone, t, opts}, role, values, light) do
    cond do
      # An accent at `keep_from` or above keeps its light value in dark.
      opts[:keep_from] && ctx.inputs[role.palette].tone >= opts[:keep_from] ->
        light[role.name]

      opts[:until] ->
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

      true ->
        tone(ctx, role.palette, t)
    end
  end

  defp rule(ctx, _mode, {:neutral_tone, t}, _role, _values, _light), do: tone(ctx, :neutral, t)

  defp rule(ctx, _mode, {:from, anchor, n}, _role, _values, _light) do
    t = round(ctx.inputs[anchor].tone) + n
    tone(ctx, :neutral, t |> max(0) |> min(100))
  end

  defp rule(ctx, _mode, {:reach, level, opts}, _role, values, _light),
    do: reach(ctx, level, Enum.map(List.wrap(opts[:on]), &values[&1].hex))

  defp rule(ctx, _mode, {:light_or_reach, level, opts}, role, values, light) do
    backgrounds = Enum.map(List.wrap(opts[:on]), &values[&1].hex)
    need = Map.fetch!(ctx.level, level)
    own = light[role.name]

    if Enum.all?(backgrounds, &(Contrast.ratio(own.hex, &1) >= need)),
      do: own,
      else: reach(ctx, level, backgrounds)
  end

  # The neutral tone nearest the first background that reaches `level` on every one,
  # moving away from it (darker on a light background); the darkest or lightest color
  # when none does.
  defp reach(ctx, level, [first | _] = backgrounds) do
    need = Map.fetch!(ctx.level, level)
    start = round(Hct.tone(first))

    {stop, anchor} =
      if Hct.tone(first) >= 50, do: {trunc(ctx.lo), :darkest}, else: {trunc(ctx.hi), :lightest}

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
    do: opts[:keep_from] && ctx.inputs[role.palette].tone >= opts[:keep_from]

  defp tone(ctx, palette, t) do
    p = palette(ctx, palette)
    %{hex: Hct.tone(p.hue, p.chroma, t), hue: p.as}
  end

  defp palette(ctx, name), do: Map.fetch!(ctx.inputs, name)

  # ------------------------------------------------------------ palette

  defp key(%{hex: hex, hue: hue}), do: {hex, hue}

  # Every color the roles use, and the darkest and lightest, each named by its hue and
  # tone. Returns the palette, `{hex, hue} => name`, and the names given to two colors.
  defp palette(ctx, roles, values) do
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
