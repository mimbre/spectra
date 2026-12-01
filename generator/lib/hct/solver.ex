# Ported from material-color-utilities 0.4.0 (TypeScript): hct/hct_solver.ts. Copyright
# 2021 Google LLC. Licensed under the Apache License, Version 2.0 (the "License"); you may
# not use this file except in compliance with the License. You may obtain a copy of the
# License at http://www.apache.org/licenses/LICENSE-2.0 (a copy is in
# LICENSES/Apache-2.0.txt). Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
# WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the
# specific language governing permissions and limitations under the License.
#
# Changed for Spectra: ported to Elixir, operation for operation.
defmodule Spectra.Generator.Hct.Solver do
  @moduledoc false

  alias Spectra.Generator.Hct.Cam16
  alias Spectra.Generator.Hct.Color

  @scaled_discount_from_linrgb {
    {0.001200833568784504, 0.002389694492170889, 0.0002795742885861124},
    {0.0005891086651375999, 0.0029785502573438758, 0.0003270666104008398},
    {0.00010146692491640572, 0.0005364214359186694, 0.0032979401770712076}
  }

  @linrgb_from_scaled_discount {
    {1373.2198709594231, -1100.4251190754821, -7.278681089101213},
    {-271.815969077903, 559.6580465940733, -32.46047482791194},
    {1.9622899599665666, -57.173814538844006, 308.7233197812385}
  }

  @y_from_linrgb {0.2126, 0.7152, 0.0722}

  @critical_planes {
    0.015176349177441876,
    0.045529047532325624,
    0.07588174588720938,
    0.10623444424209313,
    0.13658714259697685,
    0.16693984095186062,
    0.19729253930674434,
    0.2276452376616281,
    0.2579979360165119,
    0.28835063437139563,
    0.3188300904430532,
    0.350925934958123,
    0.3848314933096426,
    0.42057480301049466,
    0.458183274052838,
    0.4976837250274023,
    0.5391024159806381,
    0.5824650784040898,
    0.6277969426914107,
    0.6751227633498623,
    0.7244668422128921,
    0.775853049866786,
    0.829304845476233,
    0.8848452951698498,
    0.942497089126609,
    1.0022825574869039,
    1.0642236851973577,
    1.1283421258858297,
    1.1946592148522128,
    1.2631959812511864,
    1.3339731595349034,
    1.407011200216447,
    1.4823302800086415,
    1.5599503113873272,
    1.6398909516233677,
    1.7221716113234105,
    1.8068114625156377,
    1.8938294463134073,
    1.9832442801866852,
    2.075074464868551,
    2.1693382909216234,
    2.2660538449872063,
    2.36523901573795,
    2.4669114995532007,
    2.5710888059345764,
    2.6777882626779785,
    2.7870270208169257,
    2.898822059350997,
    3.0131901897720907,
    3.1301480604002863,
    3.2497121605402226,
    3.3718988244681087,
    3.4967242352587946,
    3.624204428461639,
    3.754355295633311,
    3.887192587735158,
    4.022731918402185,
    4.160988767090289,
    4.301978482107941,
    4.445716283538092,
    4.592217266055746,
    4.741496401646282,
    4.893568542229298,
    5.048448422192488,
    5.20615066083972,
    5.3666897647573375,
    5.5300801301023865,
    5.696336044816294,
    5.865471690767354,
    6.037501145825082,
    6.212438385869475,
    6.390297286737924,
    6.571091626112461,
    6.7548350853498045,
    6.941541251256611,
    7.131223617812143,
    7.323895587840543,
    7.5195704746346665,
    7.7182615035334345,
    7.919981813454504,
    8.124744458384042,
    8.332562408825165,
    8.543448553206703,
    8.757415699253682,
    8.974476575321063,
    9.194643831691977,
    9.417930041841839,
    9.644347703669503,
    9.873909240696694,
    10.106627003236781,
    10.342513269534024,
    10.58158024687427,
    10.8238400726681,
    11.069304815507364,
    11.317986476196008,
    11.569896988756009,
    11.825048221409341,
    12.083451977536606,
    12.345119996613247,
    12.610063955123938,
    12.878295467455942,
    13.149826086772048,
    13.42466730586372,
    13.702830557985108,
    13.984327217668513,
    14.269168601521828,
    14.55736596900856,
    14.848930523210871,
    15.143873411576273,
    15.44220572664832,
    15.743938506781891,
    16.04908273684337,
    16.35764934889634,
    16.66964922287304,
    16.985093187232053,
    17.30399201960269,
    17.62635644741625,
    17.95219714852476,
    18.281524751807332,
    18.614349837764564,
    18.95068293910138,
    19.290534541298456,
    19.633915083172692,
    19.98083495742689,
    20.331304511189067,
    20.685334046541502,
    21.042933821039977,
    21.404114048223256,
    21.76888489811322,
    22.137256497705877,
    22.50923893145328,
    22.884842241736916,
    23.264076429332462,
    23.6469514538663,
    24.033477234264016,
    24.42366364919083,
    24.817520537484558,
    25.21505769858089,
    25.61628489293138,
    26.021211842414342,
    26.429848230738664,
    26.842203703840827,
    27.258287870275353,
    27.678110301598522,
    28.10168053274597,
    28.529008062403893,
    28.96010235337422,
    29.39497283293396,
    29.83362889318845,
    30.276079891419332,
    30.722335150426627,
    31.172403958865512,
    31.62629557157785,
    32.08401920991837,
    32.54558406207592,
    33.010999283389665,
    33.4802739966603,
    33.953417292456834,
    34.430438229418264,
    34.911345834551085,
    35.39614910352207,
    35.88485700094671,
    36.37747846067349,
    36.87402238606382,
    37.37449765026789,
    37.87891309649659,
    38.38727753828926,
    38.89959975977785,
    39.41588851594697,
    39.93615253289054,
    40.460400508064545,
    40.98864111053629,
    41.520882981230194,
    42.05713473317016,
    42.597404951718396,
    43.141702194811224,
    43.6900349931913,
    44.24241185063697,
    44.798841244188324,
    45.35933162437017,
    45.92389141541209,
    46.49252901546552,
    47.065252796817916,
    47.64207110610409,
    48.22299226451468,
    48.808024568002054,
    49.3971762874833,
    49.9904556690408,
    50.587870934119984,
    51.189430279724725,
    51.79514187861014,
    52.40501387947288,
    53.0190544071392,
    53.637271562750364,
    54.259673423945976,
    54.88626804504493,
    55.517063457223934,
    56.15206766869424,
    56.79128866487574,
    57.43473440856916,
    58.08241284012621,
    58.734331877617365,
    59.39049941699807,
    60.05092333227251,
    60.715611475655585,
    61.38457167773311,
    62.057811747619894,
    62.7353394731159,
    63.417162620860914,
    64.10328893648692,
    64.79372614476921,
    65.48848194977529,
    66.18756403501224,
    66.89098006357258,
    67.59873767827808,
    68.31084450182222,
    69.02730813691093,
    69.74813616640164,
    70.47333615344107,
    71.20291564160104,
    71.93688215501312,
    72.67524319850172,
    73.41800625771542,
    74.16517879925733,
    74.9167682708136,
    75.67278210128072,
    76.43322770089146,
    77.1981124613393,
    77.96744375590167,
    78.74122893956174,
    79.51947534912904,
    80.30219030335869,
    81.08938110306934,
    81.88105503125999,
    82.67721935322541,
    83.4778813166706,
    84.28304815182372,
    85.09272707154808,
    85.90692527145302,
    86.72564993000343,
    87.54890820862819,
    88.3767072518277,
    89.2090541872801,
    90.04595612594655,
    90.88742016217518,
    91.73345337380438,
    92.58406282226491,
    93.43925555268066,
    94.29903859396902,
    95.16341895893969,
    96.03240364439274,
    96.9059996312159,
    97.78421388448044,
    98.6670533535366,
    99.55452497210776
  }

  @doc "The color 0xRRGGBB nearest to HCT hue, chroma and tone (L*)."
  def solve(hue, chroma, lstar) do
    if chroma < 0.0001 or lstar < 0.0001 or lstar > 99.9999 do
      Color.from_lstar(lstar)
    else
      hue = Color.sanitize_degrees(hue * 1.0)
      hue_radians = hue / 180 * :math.pi()
      y = Color.y_from_lstar(lstar)

      case find_result_by_j(hue_radians, chroma, y) do
        nil -> y |> bisect_to_limit(hue_radians) |> Color.from_linrgb()
        exact -> exact
      end
    end
  end

  defp sanitize_radians(angle), do: :math.fmod(angle + :math.pi() * 8, :math.pi() * 2)

  defp true_delinearized(component) do
    normalized = component / 100.0

    delinearized =
      if normalized <= 0.0031308,
        do: normalized * 12.92,
        else: 1.055 * :math.pow(normalized, 1.0 / 2.4) - 0.055

    delinearized * 255.0
  end

  defp chromatic_adaptation(component) do
    af = :math.pow(abs(component), 0.42)
    Color.signum(component) * 400.0 * af / (af + 27.13)
  end

  defp hue_of(linrgb) do
    {s0, s1, s2} = Color.matrix_multiply(linrgb, @scaled_discount_from_linrgb)
    r_a = chromatic_adaptation(s0)
    g_a = chromatic_adaptation(s1)
    b_a = chromatic_adaptation(s2)
    a = (11.0 * r_a + -12.0 * g_a + b_a) / 11.0
    b = (r_a + g_a - 2.0 * b_a) / 9.0
    :math.atan2(b, a)
  end

  defp in_cyclic_order?(a, b, c), do: sanitize_radians(b - a) < sanitize_radians(c - a)

  defp intercept(source, mid, target), do: (mid - source) / (target - source)

  defp lerp_point({s0, s1, s2}, t, {t0, t1, t2}),
    do: {s0 + (t0 - s0) * t, s1 + (t1 - s1) * t, s2 + (t2 - s2) * t}

  defp set_coordinate(source, coordinate, target, axis),
    do: lerp_point(source, intercept(elem(source, axis), coordinate, elem(target, axis)), target)

  defp bounded?(x), do: 0.0 <= x and x <= 100.0

  defp nth_vertex(y, n) do
    {k_r, k_g, k_b} = @y_from_linrgb
    coord_a = if rem(n, 4) <= 1, do: 0.0, else: 100.0
    coord_b = if rem(n, 2) == 0, do: 0.0, else: 100.0

    cond do
      n < 4 ->
        {g, b} = {coord_a, coord_b}
        r = (y - g * k_g - b * k_b) / k_r
        if bounded?(r), do: {r, g, b}, else: nil

      n < 8 ->
        {b, r} = {coord_a, coord_b}
        g = (y - r * k_r - b * k_b) / k_g
        if bounded?(g), do: {r, g, b}, else: nil

      true ->
        {r, g} = {coord_a, coord_b}
        b = (y - r * k_r - g * k_g) / k_b
        if bounded?(b), do: {r, g, b}, else: nil
    end
  end

  defp bisect_to_segment(y, target_hue) do
    initial = %{
      left: {-1.0, -1.0, -1.0},
      right: {-1.0, -1.0, -1.0},
      left_hue: 0.0,
      right_hue: 0.0
    }

    state =
      Enum.reduce(0..11, {initial, false, true}, fn n, {s, initialized, uncut} = acc ->
        case nth_vertex(y, n) do
          nil ->
            acc

          mid ->
            mid_hue = hue_of(mid)

            cond do
              not initialized ->
                {%{left: mid, right: mid, left_hue: mid_hue, right_hue: mid_hue}, true, uncut}

              uncut or in_cyclic_order?(s.left_hue, mid_hue, s.right_hue) ->
                if in_cyclic_order?(s.left_hue, target_hue, mid_hue),
                  do: {%{s | right: mid, right_hue: mid_hue}, true, false},
                  else: {%{s | left: mid, left_hue: mid_hue}, true, false}

              true ->
                acc
            end
        end
      end)

    {s, _, _} = state
    {s.left, s.right}
  end

  defp midpoint({a0, a1, a2}, {b0, b1, b2}), do: {(a0 + b0) / 2, (a1 + b1) / 2, (a2 + b2) / 2}

  defp critical_plane_below(x), do: trunc(Float.floor(x - 0.5))
  defp critical_plane_above(x), do: trunc(Float.ceil(x - 0.5))

  defp bisect_to_limit(y, target_hue) do
    {left, right} = bisect_to_segment(y, target_hue)
    left_hue = hue_of(left)

    {left, _, right} =
      Enum.reduce(0..2, {left, left_hue, right}, fn axis, {left, _left_hue, right} = acc ->
        l = elem(left, axis)
        r = elem(right, axis)

        if l != r do
          {l_plane, r_plane} =
            if l < r,
              do:
                {critical_plane_below(true_delinearized(l)),
                 critical_plane_above(true_delinearized(r))},
              else:
                {critical_plane_above(true_delinearized(l)),
                 critical_plane_below(true_delinearized(r))}

          bisect_planes(acc, axis, target_hue, l_plane, r_plane, 0)
        else
          acc
        end
      end)

    midpoint(left, right)
  end

  defp bisect_planes(acc, _axis, _target_hue, _l_plane, _r_plane, 8), do: acc

  defp bisect_planes(acc, _axis, _target_hue, l_plane, r_plane, _i)
       when abs(r_plane - l_plane) <= 1,
       do: acc

  defp bisect_planes({left, left_hue, right}, axis, target_hue, l_plane, r_plane, i) do
    m_plane = trunc(Float.floor((l_plane + r_plane) / 2.0))
    mid = set_coordinate(left, elem(@critical_planes, m_plane), right, axis)
    mid_hue = hue_of(mid)

    if in_cyclic_order?(left_hue, target_hue, mid_hue),
      do: bisect_planes({left, left_hue, mid}, axis, target_hue, l_plane, m_plane, i + 1),
      else: bisect_planes({mid, mid_hue, right}, axis, target_hue, m_plane, r_plane, i + 1)
  end

  defp inverse_chromatic_adaptation(adapted) do
    adapted_abs = abs(adapted)
    base = max(0, 27.13 * adapted_abs / (400.0 - adapted_abs))
    Color.signum(adapted) * :math.pow(base, 1.0 / 0.42)
  end

  defp find_result_by_j(hue_radians, chroma, y) do
    vc = Cam16.viewing_conditions()
    t_inner_coeff = 1 / :math.pow(1.64 - :math.pow(0.29, vc.n), 0.73)
    e_hue = 0.25 * (:math.cos(hue_radians + 2.0) + 3.8)
    p1 = e_hue * (50000.0 / 13.0) * vc.nc * vc.ncb
    h_sin = :math.sin(hue_radians)
    h_cos = :math.cos(hue_radians)
    consts = {vc, t_inner_coeff, p1, h_sin, h_cos}
    iterate_j(:math.sqrt(y) * 11.0, chroma, y, consts, 0)
  end

  # `nil` where the original returns 0: here 0 is black, a valid answer.
  defp iterate_j(_j, _chroma, _y, _consts, 5), do: nil

  defp iterate_j(j, chroma, y, {vc, t_inner_coeff, p1, h_sin, h_cos} = consts, round) do
    j_normalized = j / 100.0
    alpha = if chroma == 0.0 or j == 0.0, do: 0.0, else: chroma / :math.sqrt(j_normalized)
    t = :math.pow(alpha * t_inner_coeff, 1.0 / 0.9)
    ac = vc.aw * :math.pow(j_normalized, 1.0 / vc.c / vc.z)
    p2 = ac / vc.nbb
    gamma = 23.0 * (p2 + 0.305) * t / (23.0 * p1 + 11 * t * h_cos + 108.0 * t * h_sin)
    a = gamma * h_cos
    b = gamma * h_sin
    r_a = (460.0 * p2 + 451.0 * a + 288.0 * b) / 1403.0
    g_a = (460.0 * p2 - 891.0 * a - 261.0 * b) / 1403.0
    b_a = (460.0 * p2 - 220.0 * a - 6300.0 * b) / 1403.0

    scaled =
      {inverse_chromatic_adaptation(r_a), inverse_chromatic_adaptation(g_a),
       inverse_chromatic_adaptation(b_a)}

    {l0, l1, l2} = linrgb = Color.matrix_multiply(scaled, @linrgb_from_scaled_discount)
    {k_r, k_g, k_b} = @y_from_linrgb
    fnj = k_r * l0 + k_g * l1 + k_b * l2

    cond do
      l0 < 0 or l1 < 0 or l2 < 0 ->
        nil

      fnj <= 0 ->
        nil

      round == 4 or abs(fnj - y) < 0.002 ->
        if l0 > 100.01 or l1 > 100.01 or l2 > 100.01, do: nil, else: Color.from_linrgb(linrgb)

      true ->
        iterate_j(j - (fnj - y) * j / (2 * fnj), chroma, y, consts, round + 1)
    end
  end
end
