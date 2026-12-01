# Ported from material-color-utilities 0.4.0 (TypeScript): utils/color_utils.ts and
# utils/math_utils.ts. Copyright 2021 Google LLC. Licensed under the Apache License,
# Version 2.0 (the "License"); you may not use this file except in compliance with the
# License. You may obtain a copy of the License at
# http://www.apache.org/licenses/LICENSE-2.0. Unless required by applicable law or
# agreed to in writing, software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or
# implied. See the License for the specific language governing permissions and
# limitations under the License.
#
# Changed for Spectra: ported to Elixir, operation for operation, so results match the
# original's (test/golden). Colors are integers 0xRRGGBB, without alpha.
defmodule Spectra.Generator.Hct.Color do
  @moduledoc false

  @srgb_to_xyz {
    {0.41233895, 0.35762064, 0.18051042},
    {0.2126, 0.7152, 0.0722},
    {0.01932141, 0.11916382, 0.95034478}
  }

  @xyz_to_srgb {
    {3.2413774792388685, -1.5376652402851851, -0.49885366846268053},
    {-0.9691452513005321, 1.8758853451067872, 0.04156585616912061},
    {0.05562093689691305, -0.20395524564742123, 1.0571799111220335}
  }

  @white_point_d65 {95.047, 100.0, 108.883}

  def white_point_d65, do: @white_point_d65

  @doc "`\"#RRGGBB\"` to 0xRRGGBB."
  def from_hex("#" <> hex), do: String.to_integer(hex, 16)

  @doc "0xRRGGBB to `\"#RRGGBB\"`, upper case."
  def to_hex(rgb),
    do: "#" <> (rgb |> Integer.to_string(16) |> String.pad_leading(6, "0"))

  def from_rgb(r, g, b), do: Bitwise.bor(Bitwise.bor(Bitwise.bsl(r, 16), Bitwise.bsl(g, 8)), b)

  def red(rgb), do: rgb |> Bitwise.bsr(16) |> Bitwise.band(255)
  def green(rgb), do: rgb |> Bitwise.bsr(8) |> Bitwise.band(255)
  def blue(rgb), do: Bitwise.band(rgb, 255)

  def from_linrgb({r, g, b}), do: from_rgb(delinearized(r), delinearized(g), delinearized(b))

  def from_xyz(x, y, z) do
    {{m00, m01, m02}, {m10, m11, m12}, {m20, m21, m22}} = @xyz_to_srgb
    linear_r = m00 * x + m01 * y + m02 * z
    linear_g = m10 * x + m11 * y + m12 * z
    linear_b = m20 * x + m21 * y + m22 * z
    from_rgb(delinearized(linear_r), delinearized(linear_g), delinearized(linear_b))
  end

  def xyz(rgb) do
    r = linearized(red(rgb))
    g = linearized(green(rgb))
    b = linearized(blue(rgb))
    matrix_multiply({r, g, b}, @srgb_to_xyz)
  end

  def from_lstar(lstar) do
    component = delinearized(y_from_lstar(lstar))
    from_rgb(component, component, component)
  end

  @doc "The color's L*, HCT's tone."
  def lstar(rgb) do
    {_, y, _} = xyz(rgb)
    116.0 * lab_f(y / 100.0) - 16.0
  end

  def y_from_lstar(lstar), do: 100.0 * lab_invf((lstar + 16.0) / 116.0)

  def lstar_from_y(y), do: lab_f(y / 100.0) * 116.0 - 16.0

  def linearized(component) do
    normalized = component / 255.0

    if normalized <= 0.040449936,
      do: normalized / 12.92 * 100.0,
      else: :math.pow((normalized + 0.055) / 1.055, 2.4) * 100.0
  end

  def delinearized(component) do
    normalized = component / 100.0

    delinearized =
      if normalized <= 0.0031308,
        do: normalized * 12.92,
        else: 1.055 * :math.pow(normalized, 1.0 / 2.4) - 0.055

    clamp_int(0, 255, js_round(delinearized * 255.0))
  end

  defp lab_f(t) do
    e = 216.0 / 24389.0
    kappa = 24389.0 / 27.0
    if t > e, do: :math.pow(t, 1.0 / 3.0), else: (kappa * t + 16) / 116
  end

  defp lab_invf(ft) do
    e = 216.0 / 24389.0
    kappa = 24389.0 / 27.0
    ft3 = ft * ft * ft
    if ft3 > e, do: ft3, else: (116 * ft - 16) / kappa
  end

  # ------------------------------------------------------------ math_utils

  def signum(n) when n < 0, do: -1
  def signum(n) when n == 0, do: 0
  def signum(_), do: 1

  def lerp(start, stop, amount), do: (1.0 - amount) * start + amount * stop

  def clamp_int(min, _max, input) when input < min, do: min
  def clamp_int(_min, max, input) when input > max, do: max
  def clamp_int(_min, _max, input), do: input

  def clamp_double(min, max, input), do: input |> max(min) |> min(max)

  def sanitize_degrees(degrees) do
    degrees = :math.fmod(degrees, 360.0)
    if degrees < 0, do: degrees + 360.0, else: degrees
  end

  def rotation_direction(from, to),
    do: if(sanitize_degrees(to - from) <= 180.0, do: 1.0, else: -1.0)

  def difference_degrees(a, b), do: 180.0 - abs(abs(a - b) - 180.0)

  def matrix_multiply({r0, r1, r2}, {{m00, m01, m02}, {m10, m11, m12}, {m20, m21, m22}}) do
    {r0 * m00 + r1 * m01 + r2 * m02, r0 * m10 + r1 * m11 + r2 * m12,
     r0 * m20 + r1 * m21 + r2 * m22}
  end

  # JavaScript's Math.round: half up, toward +∞.
  def js_round(x), do: trunc(Float.floor(x + 0.5))

  # JavaScript's Math.cbrt, correctly rounded where :math.pow(x, 1/3) is not: one
  # Newton step from the power.
  def cbrt(x) when x == 0, do: 0.0

  def cbrt(x) do
    y = :math.pow(abs(x), 1.0 / 3.0)
    y = y - (y * y * y - abs(x)) / (3.0 * y * y)
    if x < 0, do: -y, else: y
  end
end
