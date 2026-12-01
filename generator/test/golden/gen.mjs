// Writes the golden values of Spectra's HCT port (hct.json) from material-color-utilities.
// Bundled with esbuild: the package's own imports lack file extensions, which Node refuses.
import {
  Blend, Cam16, Contrast, Hct, TonalPalette, ViewingConditions, argbFromHex, hexFromArgb,
} from '@material/material-color-utilities';

const hex = (argb) => hexFromArgb(argb).toUpperCase();

// A seeded random, so the file only changes with the package.
let seed = 20261201;
const random = () => ((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648);
const randomHex = () => '#' + Math.floor(random() * 0x1000000).toString(16).padStart(6, '0').toUpperCase();

// Black, white, greys, the primaries and secondaries, and a few yellows (tone 99 of a
// yellow palette is special).
const named = ['#000000', '#FFFFFF', '#1E1E1E', '#808080', '#AAAAAA', '#FF0000', '#00FF00', '#0000FF',
  '#FFFF00', '#00FFFF', '#FF00FF', '#F2C94C', '#E8D44D', '#FFF59D', '#6750A4', '#00696E', '#B3261E', '#C0FFEE'];
const grid = [];
for (const r of [0, 51, 102, 153, 204, 255]) for (const g of [0, 51, 102, 153, 204, 255]) for (const b of [0, 51, 102, 153, 204, 255])
  grid.push('#' + [r, g, b].map((c) => c.toString(16).padStart(2, '0')).join('').toUpperCase());
const randoms = Array.from({ length: 300 }, randomHex);
const colors = [...named, ...grid, ...randoms];

const vc = ViewingConditions.DEFAULT;

const out = {
  version: '0.4.0',
  viewing_conditions: { n: vc.n, aw: vc.aw, nbb: vc.nbb, c: vc.c, nc: vc.nc, rgb_d: vc.rgbD, fl: vc.fl, fl_root: vc.fLRoot, z: vc.z },
  // hex → [hue, chroma, tone]
  colors: colors.map((h) => { const c = Hct.fromInt(argbFromHex(h)); return [h, c.hue, c.chroma, c.tone]; }),
  // [hue, chroma, tone] → hex
  solve: [],
  // a palette from a color: [hex, [tone 0, …, tone 100]]
  palettes: [...named, ...randoms.slice(0, 30)].map((h) => {
    const p = TonalPalette.fromInt(argbFromHex(h));
    return [h, Array.from({ length: 101 }, (_, t) => hex(p.tone(t)))];
  }),
  harmonize: [],
  distance: [],
  contrast: [],
};

for (let h = 0; h < 360; h += 15)
  for (const c of [0, 4, 8, 16, 24, 36, 48, 64, 84, 120, 200])
    for (const t of [0, 0.5, 5, 10, 13, 20, 25, 30, 40, 50, 51.2, 62, 70, 75, 80, 85.4, 90, 94, 98, 99.5, 100])
      out.solve.push([h, c, t, hex(Hct.from(h, c, t).toInt())]);

for (let i = 0; i + 1 < randoms.length; i += 2) {
  const [a, b] = [randoms[i], randoms[i + 1]];
  out.harmonize.push([a, b, hex(Blend.harmonize(argbFromHex(a), argbFromHex(b)))]);
  out.distance.push([a, b, Cam16.fromInt(argbFromHex(a)).distance(Cam16.fromInt(argbFromHex(b)))]);
  out.contrast.push([a, b, Contrast.ratioOfTones(Hct.fromInt(argbFromHex(a)).tone, Hct.fromInt(argbFromHex(b)).tone)]);
}

console.log(JSON.stringify(out));
