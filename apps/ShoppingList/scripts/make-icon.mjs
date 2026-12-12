// Draws the ShoppingList app icon: 1024×1024 RGB PNG without transparency.
// Usage: node apps/ShoppingList/scripts/make-icon.mjs
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { deflateSync } from "node:zlib";

const SIZE = 1024;
const SAMPLES = 4; // per axis, for smooth edges
const OUTPUT = join(
  dirname(fileURLToPath(import.meta.url)),
  "..", "Resources", "Assets.xcassets", "AppIcon.appiconset", "AppIcon.png",
);

const rgb = (hex) => [(hex >> 16) & 255, (hex >> 8) & 255, hex & 255];
const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
const clamp01 = (v) => Math.min(1, Math.max(0, v));

const BG_LIGHT = rgb(0x3dbb76);
const BG_DARK = rgb(0x0c5434);
const WHITE = rgb(0xffffff);
const CREAM = rgb(0xffe7b3);
const SLOT = rgb(0x2b8d59);
const TANGERINE = rgb(0xf5891f);
const SHADOW = rgb(0x073822);

const CX = 512;

function background(x, y) {
  const t = clamp01((y * 0.8 + x * 0.35) / (SIZE * 1.15));
  const base = mix(BG_LIGHT, BG_DARK, t);
  const glow = clamp01(1 - Math.hypot(x - 300, y - 180) / 620);
  return mix(base, WHITE, glow * glow * 0.18);
}

function segmentDistance(px, py, ax, ay, bx, by) {
  const dx = bx - ax;
  const dy = by - ay;
  const t = clamp01(((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy));
  return Math.hypot(px - (ax + t * dx), py - (ay + t * dy));
}

function roundedRect(x, y, left, top, right, bottom, r) {
  if (x < left || x > right || y < top || y > bottom) return false;
  const nx = Math.max(left + r - x, 0, x - (right - r));
  const ny = Math.max(top + r - y, 0, y - (bottom - r));
  return nx * nx + ny * ny <= r * r;
}

// Basket body: a trapezoid with rounded bottom corners.
const BODY_TOP = 520;
const BODY_BOTTOM = 806;
const HW_TOP = 334;
const HW_BOTTOM = 262;
const CORNER = 58;
const halfWidth = (y) => HW_TOP + ((HW_BOTTOM - HW_TOP) * (y - BODY_TOP)) / (BODY_BOTTOM - BODY_TOP);
const CORNER_Y = BODY_BOTTOM - CORNER;
const CORNER_X = halfWidth(CORNER_Y) - CORNER;

function basketBody(x, y) {
  if (y < BODY_TOP || y > BODY_BOTTOM) return false;
  const dx = Math.abs(x - CX);
  if (dx > halfWidth(y)) return false;
  if (y > CORNER_Y && dx > CORNER_X) return Math.hypot(dx - CORNER_X, y - CORNER_Y) <= CORNER;
  return true;
}

function handle(x, y) {
  if (y > 500) return false;
  const d = Math.hypot(x - CX, y - 500);
  return d >= 198 && d <= 246;
}

const BADGE_X = 742;
const BADGE_Y = 318;

// Painted in order; later shapes cover earlier ones.
const shapes = [
  { color: SHADOW, alpha: 0.28, inside: (x, y) => ((x - CX) / 300) ** 2 + ((y - 838) / 28) ** 2 <= 1 },
  { color: WHITE, alpha: 1, inside: handle },
  { color: WHITE, alpha: 1, inside: basketBody },
  ...[-200, -100, 0, 100, 200].map((offset) => ({
    color: SLOT,
    alpha: 1,
    inside: (x, y) => roundedRect(x, y, CX + offset - 21, 598, CX + offset + 21, 748, 21),
  })),
  { color: CREAM, alpha: 1, inside: (x, y) => roundedRect(x, y, 138, 446, 886, 540, 47) },
  { color: WHITE, alpha: 1, inside: (x, y) => Math.hypot(x - BADGE_X, y - BADGE_Y) <= 152 },
  { color: TANGERINE, alpha: 1, inside: (x, y) => Math.hypot(x - BADGE_X, y - BADGE_Y) <= 130 },
  {
    color: WHITE,
    alpha: 1,
    inside: (x, y) =>
      segmentDistance(x, y, 676, 322, 724, 370) <= 20 || segmentDistance(x, y, 724, 370, 810, 280) <= 20,
  },
];

const stride = SIZE * 3 + 1;
const raw = Buffer.alloc(stride * SIZE);
const step = 1 / SAMPLES;
const count = SAMPLES * SAMPLES;
for (let py = 0; py < SIZE; py++) {
  raw[py * stride] = 0; // PNG filter: none
  for (let px = 0; px < SIZE; px++) {
    let r = 0;
    let g = 0;
    let b = 0;
    for (let sy = 0; sy < SAMPLES; sy++) {
      for (let sx = 0; sx < SAMPLES; sx++) {
        const x = px + (sx + 0.5) * step;
        const y = py + (sy + 0.5) * step;
        let c = background(x, y);
        for (const shape of shapes) {
          if (shape.inside(x, y)) c = shape.alpha === 1 ? shape.color : mix(c, shape.color, shape.alpha);
        }
        r += c[0];
        g += c[1];
        b += c[2];
      }
    }
    const o = py * stride + 1 + px * 3;
    raw[o] = Math.round(r / count);
    raw[o + 1] = Math.round(g / count);
    raw[o + 2] = Math.round(b / count);
  }
}

const crcTable = new Uint32Array(256).map((_, n) => {
  let c = n;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});

function crc32(buffer) {
  let c = 0xffffffff;
  for (const byte of buffer) c = crcTable[(c ^ byte) & 255] ^ (c >>> 8);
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
const png = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  chunk("IHDR", header),
  chunk("IDAT", deflateSync(raw, { level: 9 })),
  chunk("IEND", Buffer.alloc(0)),
]);

mkdirSync(dirname(OUTPUT), { recursive: true });
writeFileSync(OUTPUT, png);
console.log(`Wrote ${OUTPUT} (${png.length} bytes)`);
