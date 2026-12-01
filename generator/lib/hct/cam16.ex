# Ported from material-color-utilities 0.4.0 (TypeScript): hct/viewing_conditions.ts and
# hct/cam16.ts. Copyright 2021 Google LLC. Licensed under the Apache License, Version 2.0
# (the "License"); you may not use this file except in compliance with the License. You
# may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0 (a copy
# is in LICENSES/Apache-2.0.txt). Unless required by applicable law or agreed to in
# writing, software distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License
# for the specific language governing permissions and limitations under the License.
#
# Changed for Spectra: ported to Elixir. Only what HCT uses: the default viewing
# conditions, reading a color in them (`from_rgb/1`), and CAM16-UCS's distance. Colors are
# made by `Spectra.Generator.Hct.Solver`.
defmodule Spectra.Generator.Hct.Cam16 do
  @moduledoc false

  alias Spectra.Generator.Hct.Color

  defstruct [:hue, :chroma, :j, :q, :m, :s, :jstar, :astar, :bstar]

  @doc """
  The default viewing conditions (material-color-utilities' `ViewingConditions.DEFAULT`)
  as a map: `n`, `aw`, `nbb`, `ncb`, `c`, `nc`, `rgb_d`, `fl`, `fl_root`, `z`.
  """
  def viewing_conditions do
    case :persistent_term.get({__MODULE__, :vc}, nil) do
      nil ->
        vc = make_viewing_conditions()
        :persistent_term.put({__MODULE__, :vc}, vc)
        vc

      vc ->
        vc
    end
  end

  defp make_viewing_conditions do
    {xw, yw, zw} = Color.white_point_d65()
    adapting_luminance = 200.0 / :math.pi() * Color.y_from_lstar(50.0) / 100.0
    background_lstar = 50.0
    surround = 2.0

    r_w = xw * 0.401288 + yw * 0.650173 + zw * -0.051461
    g_w = xw * -0.250268 + yw * 1.204414 + zw * 0.045854
    b_w = xw * -0.002079 + yw * 0.048952 + zw * 0.953127

    f = 0.8 + surround / 10.0

    c =
      if f >= 0.9,
        do: Color.lerp(0.59, 0.69, (f - 0.9) * 10.0),
        else: Color.lerp(0.525, 0.59, (f - 0.8) * 10.0)

    d = f * (1.0 - 1.0 / 3.6 * :math.exp((-adapting_luminance - 42.0) / 92.0))
    d = d |> max(0.0) |> min(1.0)
    nc = f

    rgb_d =
      {d * (100.0 / r_w) + 1.0 - d, d * (100.0 / g_w) + 1.0 - d, d * (100.0 / b_w) + 1.0 - d}

    k = 1.0 / (5.0 * adapting_luminance + 1.0)
    k4 = k * k * k * k
    k4f = 1.0 - k4
    fl = k4 * adapting_luminance + 0.1 * k4f * k4f * Color.cbrt(5.0 * adapting_luminance)
    n = Color.y_from_lstar(background_lstar) / yw
    z = 1.48 + :math.sqrt(n)
    nbb = 0.725 / :math.pow(n, 0.2)

    {rd, gd, bd} = rgb_d
    rf = :math.pow(fl * rd * r_w / 100.0, 0.42)
    gf = :math.pow(fl * gd * g_w / 100.0, 0.42)
    bf = :math.pow(fl * bd * b_w / 100.0, 0.42)
    ra = 400.0 * rf / (rf + 27.13)
    ga = 400.0 * gf / (gf + 27.13)
    ba = 400.0 * bf / (bf + 27.13)
    aw = (2.0 * ra + ga + 0.05 * ba) * nbb

    %{
      n: n,
      aw: aw,
      nbb: nbb,
      ncb: nbb,
      c: c,
      nc: nc,
      rgb_d: rgb_d,
      fl: fl,
      fl_root: :math.pow(fl, 0.25),
      z: z
    }
  end

  @doc "The CAM16 of a color 0xRRGGBB."
  def from_rgb(rgb) do
    vc = viewing_conditions()
    red_l = Color.linearized(Color.red(rgb))
    green_l = Color.linearized(Color.green(rgb))
    blue_l = Color.linearized(Color.blue(rgb))
    x = 0.41233895 * red_l + 0.35762064 * green_l + 0.18051042 * blue_l
    y = 0.2126 * red_l + 0.7152 * green_l + 0.0722 * blue_l
    z = 0.01932141 * red_l + 0.11916382 * green_l + 0.95034478 * blue_l

    r_c = 0.401288 * x + 0.650173 * y - 0.051461 * z
    g_c = -0.250268 * x + 1.204414 * y + 0.045854 * z
    b_c = -0.002079 * x + 0.048952 * y + 0.953127 * z

    {rgb_d0, rgb_d1, rgb_d2} = vc.rgb_d
    r_d = rgb_d0 * r_c
    g_d = rgb_d1 * g_c
    b_d = rgb_d2 * b_c

    r_af = :math.pow(vc.fl * abs(r_d) / 100.0, 0.42)
    g_af = :math.pow(vc.fl * abs(g_d) / 100.0, 0.42)
    b_af = :math.pow(vc.fl * abs(b_d) / 100.0, 0.42)
    r_a = Color.signum(r_d) * 400.0 * r_af / (r_af + 27.13)
    g_a = Color.signum(g_d) * 400.0 * g_af / (g_af + 27.13)
    b_a = Color.signum(b_d) * 400.0 * b_af / (b_af + 27.13)

    a = (11.0 * r_a + -12.0 * g_a + b_a) / 11.0
    b = (r_a + g_a - 2.0 * b_a) / 9.0
    u = (20.0 * r_a + 20.0 * g_a + 21.0 * b_a) / 20.0
    p2 = (40.0 * r_a + 20.0 * g_a + b_a) / 20.0

    atan_degrees = :math.atan2(b, a) * 180.0 / :math.pi()
    hue = Color.sanitize_degrees(atan_degrees)
    hue_radians = hue * :math.pi() / 180.0

    ac = p2 * vc.nbb
    j = 100.0 * :math.pow(ac / vc.aw, vc.c * vc.z)
    q = 4.0 / vc.c * :math.sqrt(j / 100.0) * (vc.aw + 4.0) * vc.fl_root

    hue_prime = if hue < 20.14, do: hue + 360, else: hue
    e_hue = 0.25 * (:math.cos(hue_prime * :math.pi() / 180.0 + 2.0) + 3.8)
    p1 = 50000.0 / 13.0 * e_hue * vc.nc * vc.ncb
    t = p1 * :math.sqrt(a * a + b * b) / (u + 0.305)
    alpha = :math.pow(t, 0.9) * :math.pow(1.64 - :math.pow(0.29, vc.n), 0.73)

    c = alpha * :math.sqrt(j / 100.0)
    m = c * vc.fl_root
    s = 50.0 * :math.sqrt(alpha * vc.c / (vc.aw + 4.0))
    jstar = (1.0 + 100.0 * 0.007) * j / (1.0 + 0.007 * j)
    mstar = 1.0 / 0.0228 * :math.log(1.0 + 0.0228 * m)

    %__MODULE__{
      hue: hue,
      chroma: c,
      j: j,
      q: q,
      m: m,
      s: s,
      jstar: jstar,
      astar: mstar * :math.cos(hue_radians),
      bstar: mstar * :math.sin(hue_radians)
    }
  end

  @doc "CAM16-UCS's color difference ΔE between two CAM16s."
  def distance(%__MODULE__{} = a, %__MODULE__{} = b) do
    dj = a.jstar - b.jstar
    da = a.astar - b.astar
    db = a.bstar - b.bstar
    d_e_prime = :math.sqrt(dj * dj + da * da + db * db)
    1.41 * :math.pow(d_e_prime, 0.63)
  end
end
