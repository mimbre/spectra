defmodule Spectra.Generator.Checks do
  @moduledoc """
  The checks a built system must pass (color-system.md section 9). Each
  returns findings, `%{check, severity, message}` plus the check's own keys;
  `severity` is `:error`, or `:accepted` for a light miss the inputs keep.

  - `:completeness`: every role a component draws exists, with a value in every
    mode.
  - `:contrast`: every pair the components draw, in every mode, at the
    contract's level (`text`, `muted`, `mark`). Dark has no exceptions. A light
    miss is an error unless the inputs accept it with that ratio; an accepted
    pair that passes now, or that no component draws, is an error too, so the
    list stays true. Keys: `mode`, `kind`, `role`, `on`, `ratio`, `need`,
    `components`.
  - `:bounds`: every palette color lies within the darkest and lightest
    color's tones.
  - `:inputs`: every light value the inputs keep is for a role the system has
    (an `on_<accent>` exists only for an accent white doesn't read on).
  - `:palette`: no name is given to two colors.
  - `:derived`: an accent the contract derived doesn't look like another accent
    or a status color: ΔE at least 5, where colors start to look alike (the
    `apart` rule's line in Spectra's contract).
  """

  alias Spectra.Generator.Contract
  alias Spectra.Generator.Contrast
  alias Spectra.Generator.Hct

  @distinct 5.0

  @doc "The errors among a system's findings."
  def errors(system), do: Enum.filter(system.findings, &(&1.severity == :error))

  @doc false
  # Called by `Spectra.Generator.System.build/1`: `hex` is `%{mode => %{role => hex}}`.
  def run(system, ctx, hex, collisions) do
    roles = Enum.map(system.roles, & &1.name)
    pairs = pairs(ctx.contract, roles)

    completeness(pairs, roles, system.modes, hex) ++
      contrast(pairs, roles, system.modes, hex, ctx) ++
      bounds(system, ctx) ++
      palette(collisions) ++
      derived(ctx) ++
      kept(ctx.source, roles)
  end

  @doc """
  The pairs a contract's components draw, with these roles:
  `[%{kind, role, on, components}]`, each pair once. In a component for each
  accent, `:on` is the accent's own on-color where it has one, else the one
  the contract's `on_accents` names `otherwise:`. Elsewhere `:on` as the role
  is the on-color of the accent it is drawn on.
  """
  def pairs(contract, roles) do
    otherwise = Enum.find_value(contract.roles, &(&1.kind == :on_accents && &1.otherwise))

    for c <- contract.components,
        accent <- if(c.each_accent, do: contract.accents, else: [nil]),
        p <- c.pairs,
        on <- p.on do
      role = resolve(p.role, accent || on, roles, otherwise)
      {%{kind: p.kind, role: role, on: resolve(on, accent, roles, otherwise)}, c.name}
    end
    |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
    |> Enum.map(fn {pair, components} -> Map.put(pair, :components, Enum.uniq(components)) end)
    |> Enum.sort_by(&{&1.role, &1.on, &1.kind})
  end

  defp resolve(:accent, accent, _, _), do: accent
  defp resolve(:container, accent, _, _), do: Contract.container(accent)

  defp resolve(:on, accent, roles, otherwise),
    do: if(Contract.on(accent) in roles, do: Contract.on(accent), else: otherwise)

  defp resolve(name, _, _, _), do: name

  defp completeness(pairs, roles, modes, hex) do
    missing =
      for p <- pairs, name <- [p.role, p.on], name not in roles, uniq: true do
        error(
          :completeness,
          "#{name} is drawn by #{Enum.join(p.components, ", ")} but isn't a role",
          role: name
        )
      end

    unset =
      for mode <- modes, name <- roles, not Map.has_key?(hex[mode], name) do
        error(:completeness, "#{name} has no #{mode} value", role: name, mode: mode)
      end

    missing ++ unset
  end

  defp contrast(pairs, roles, modes, hex, ctx) do
    accepted = ctx.source.accept

    findings =
      for mode <- modes,
          p <- pairs,
          p.role in roles and p.on in roles,
          need = Map.fetch!(ctx.level, p.kind),
          ratio = Contrast.ratio(hex[mode][p.role], hex[mode][p.on]),
          ratio < need do
        shown = Contrast.rounded(ratio)
        accept = mode == :light && Enum.find(accepted, &(&1.role == p.role and &1.on == p.on))

        {severity, note} =
          cond do
            accept && accept.ratio == shown -> {:accepted, ", accepted"}
            accept -> {:error, ", accepted at #{accept.ratio}: update the accept"}
            true -> {:error, ""}
          end

        %{
          check: :contrast,
          severity: severity,
          mode: mode,
          kind: p.kind,
          role: p.role,
          on: p.on,
          ratio: shown,
          need: need,
          components: p.components,
          message:
            "#{mode}: #{p.role} on #{p.on} is #{shown}:1, #{p.kind} needs #{need}:1 (#{Enum.join(p.components, ", ")})#{note}"
        }
      end

    stale =
      for a <- accepted,
          not Enum.any?(findings, &(&1.mode == :light and &1.role == a.role and &1.on == a.on)) do
        error(
          :contrast,
          "accept #{a.role} on #{a.on}: no component draws a miss there now; remove it",
          role: a.role,
          on: a.on
        )
      end

    findings ++ stale
  end

  defp bounds(system, ctx) do
    {lo, hi} = {ctx.inputs.darkest.tone, ctx.inputs.lightest.tone}

    for color <- system.palette, tone = Hct.tone(color.hex), tone < lo or tone > hi do
      error(
        :bounds,
        "#{color.name} #{color.hex} lies outside #{system.darkest}…#{system.lightest}",
        color: color.name
      )
    end
  end

  defp palette(collisions) do
    for {name, hexes} <- collisions,
        do: error(:palette, "#{name} names #{Enum.join(hexes, " and ")}", color: name)
  end

  defp derived(ctx) do
    colors = for i <- ctx.contract.inputs, i.kind in [:accent, :status], do: ctx.inputs[i.name]

    for %{kind: :accent, given: false} = a <- colors,
        b <- colors,
        b.name != a.name,
        d = Hct.distance(a.hex, b.hex),
        d < @distinct do
      error(
        :derived,
        "#{a.name} (derived) is ΔE #{Float.round(d, 1)} from #{b.name}; give it, or tune the contract",
        role: a.name
      )
    end
  end

  defp kept(source, roles) do
    for mode <- [:light, :dark], {role, _} <- Map.fetch!(source, mode), role not in roles do
      error(
        :inputs,
        "#{mode}: #{role} is kept, but the system has no #{role}; remove it",
        role: role
      )
    end
  end

  defp error(check, message, extra),
    do: Map.merge(%{check: check, severity: :error, message: message}, Map.new(extra))
end
