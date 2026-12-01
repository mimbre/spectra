defmodule Spectra.Generator.HctTest do
  use ExUnit.Case, async: true

  alias Spectra.Generator.Contrast
  alias Spectra.Generator.Hct
  alias Spectra.Generator.Hct.Cam16

  # Written by test/golden/gen.mjs from material-color-utilities; see its package.json.
  @golden "test/golden/hct.json" |> File.read!() |> JSON.decode!()

  # The port does the original's double operations in the original's order, so floats
  # match to the last bits or nearly; colors match exactly.
  @delta 1.0e-9

  test "the golden values come from material-color-utilities 0.4.0" do
    assert @golden["version"] == "0.4.0"
  end

  test "the default viewing conditions" do
    vc = Cam16.viewing_conditions()

    for {key, value} <- @golden["viewing_conditions"], key != "rgb_d" do
      assert_in_delta Map.fetch!(vc, String.to_atom(key)), value, @delta, key
    end

    for {ours, theirs} <-
          Enum.zip(Tuple.to_list(vc.rgb_d), @golden["viewing_conditions"]["rgb_d"]) do
      assert_in_delta ours, theirs, @delta
    end
  end

  test "a color's hue, chroma and tone" do
    for [hex, hue, chroma, tone] <- @golden["colors"] do
      {h, c, t} = Hct.from_hex(hex)
      # Hue is undefined without chroma; the original's comes from rounding noise.
      if chroma > 1.0e-6, do: assert_in_delta(h, hue, @delta, hex)
      assert_in_delta c, chroma, @delta, hex
      assert_in_delta t, tone, @delta, hex
    end
  end

  test "the color of a hue, chroma and tone" do
    mismatches =
      for [h, c, t, hex] <- @golden["solve"], Hct.to_hex(h, c, t) != hex, do: {h, c, t, hex}

    assert mismatches == []
  end

  test "tonal palettes, tone 99 of a yellow included" do
    for [hex, tones] <- @golden["palettes"] do
      {h, c, _} = Hct.from_hex(hex)
      assert Enum.map(0..100, &Hct.tone(h, c, &1)) == tones, hex
    end
  end

  test "harmonize" do
    for [a, b, expected] <- @golden["harmonize"], do: assert(Hct.harmonize(a, b) == expected)
  end

  test "CAM16-UCS distance" do
    for [a, b, d] <- @golden["distance"], do: assert_in_delta(Hct.distance(a, b), d, @delta)
  end

  # Ours reads luminance from the color, the original from its tone: the same Y, so the
  # same ratio but for rounding.
  test "contrast ratios" do
    for [a, b, ratio] <- @golden["contrast"],
        do: assert_in_delta(Contrast.ratio(a, b), ratio, 1.0e-6)
  end
end
