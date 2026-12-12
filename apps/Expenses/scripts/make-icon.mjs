// Draws the Expenses app icon: a lagoon-blue gradient with a donut chart of four slices.
// No dependencies. Run from anywhere:  node apps/Expenses/scripts/make-icon.mjs
// Writes Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png (1024×1024, RGB, no alpha).

import { writeFileSync } from "node:fs";
import { deflateSync } from "node:zlib";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const SIZE = 1024;
const SAMPLES = 4; // per axis, 16 samples per pixel for smooth edges
const here = dirname(fileURLToPath(import.meta.url));
const output = join(here, "..", "Resources", "Assets.xcassets", "AppIcon.appiconset", "AppIcon.png");

const rgb = (hex) => [0, 2, 4].map((i) => parseInt(hex.slice(i, i + 2), 16));
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
const clamp = (v, lo = 0, hi = 1) => Math.min(hi, Math.max(lo, v));
const smooth = (e0, e1, x) => {
  const t = clamp((x - e0) / (e1 - e0));
  return t * t * (3 - 2 * t);
};

const top = rgb("19A9D4");
const bottom = rgb("054468");
const shadowColor = rgb("032B44");

// Donut
const cx = 512;
const cy = 500;
const outer = 322;
const inner = 182;
const gap = 0.085; // radians between slices
const TAU = Math.PI * 2;
const slices = [
  { share: 0.4, color: rgb("FFFFFF") },
  { share: 0.25, color: rgb("FFD166") },
  { share: 0.2, color: rgb("FF8C69") },
  { share: 0.15, color: rgb("86E3BE") },
];
let start = -0.5; // the first slice starts a little before 12 o'clock
for (const slice of slices) {
  slice.from = start + gap / 2;
  slice.to = start + slice.share * TAU - gap / 2;
  start += slice.share * TAU;
}

function angleOf(x, y) {
  // 0 at 12 o'clock, growing clockwise, in [-0.5, TAU - 0.5)
  let a = Math.atan2(x - cx, cy - y);
  while (a < -0.5) a += TAU;
  while (a >= TAU - 0.5) a -= TAU;
  return a;
}

function sample(x, y) {
  // Background: diagonal gradient with a soft glow at the top left.
  let color = mix(top, bottom, clamp((x * 0.55 + y * 0.85) / (SIZE * 1.4)));
  const glow = 0.16 * (1 - smooth(0, 620, Math.hypot(x - 230, y - 170)));
  color = mix(color, [255, 255, 255], glow);

  // Soft shadow of the ring, shifted down.
  const sd = Math.hypot(x - cx, y - (cy + 26));
  const outside = Math.max(inner - sd, sd - outer, 0);
  const shadow = 0.32 * (1 - smooth(0, 52, outside));
  color = mix(color, shadowColor, shadow);

  // Ring slices.
  const d = Math.hypot(x - cx, y - cy);
  if (d >= inner && d <= outer) {
    const a = angleOf(x, y);
    for (const slice of slices) {
      if (a >= slice.from && a <= slice.to) {
        // A light top edge gives the ring some depth.
        const shade = 0.07 * smooth(inner, outer, d) * (0.3 + 0.7 * smooth(cy - 280, cy + 280, y));
        return mix(slice.color, [0, 0, 0], shade);
      }
    }
  }
  return color;
}

const rowLength = SIZE * 3 + 1;
const raw = Buffer.alloc(rowLength * SIZE);
for (let py = 0; py < SIZE; py++) {
  raw[py * rowLength] = 0; // filter: none
  for (let px = 0; px < SIZE; px++) {
    const sum = [0, 0, 0];
    for (let sy = 0; sy < SAMPLES; sy++) {
      for (let sx = 0; sx < SAMPLES; sx++) {
        const c = sample(px + (sx + 0.5) / SAMPLES, py + (sy + 0.5) / SAMPLES);
        sum[0] += c[0];
        sum[1] += c[1];
        sum[2] += c[2];
      }
    }
    const n = SAMPLES * SAMPLES;
    const offset = py * rowLength + 1 + px * 3;
    raw[offset] = Math.round(sum[0] / n);
    raw[offset + 1] = Math.round(sum[1] / n);
    raw[offset + 2] = Math.round(sum[2] / n);
  }
}

const crcTable = new Uint32Array(256).map((_, n) => {
  let c = n;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});
function crc32(buffer) {
  let c = 0xffffffff;
  for (const byte of buffer) c = crcTable[(c ^ byte) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}
function chunk(type, data) {
  const length = Buffer.alloc(4);
  length.writeUInt32BE(data.length);
  const body = Buffer.concat([Buffer.from(type, "ascii"), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body));
  return Buffer.concat([length, body, crc]);
}

const header = Buffer.alloc(13);
header.writeUInt32BE(SIZE, 0);
header.writeUInt32BE(SIZE, 4);
header[8] = 8; // bit depth
header[9] = 2; // RGB, no alpha
header[10] = 0;
header[11] = 0;
header[12] = 0;

const png = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  chunk("IHDR", header),
  chunk("IDAT", deflateSync(raw, { level: 9 })),
  chunk("IEND", Buffer.alloc(0)),
]);
writeFileSync(output, png);
console.log(`Wrote ${output} (${png.length} bytes)`);
