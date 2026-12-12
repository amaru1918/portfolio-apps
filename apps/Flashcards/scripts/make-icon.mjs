// Draws the Flashcards app icon: 1024×1024 RGB PNG without transparency.
// Two cards on an indigo background; the front card shows a "repeat" arrow
// and the five Leitner boxes.
// Usage: node apps/Flashcards/scripts/make-icon.mjs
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
const rad = (deg) => (deg * Math.PI) / 180;

const BG_LIGHT = rgb(0x6461f0);
const BG_DARK = rgb(0x1d1a63);
const WHITE = rgb(0xffffff);
const PAPER = rgb(0xfbfaff);
const MARIGOLD = rgb(0xffb938);
const INK = rgb(0x3e3bb8);
const SHADOW = rgb(0x0d0b3a);
const BOXES = [0xe5534b, 0xf08a3c, 0xe8b923, 0x2ea89f, 0x2fa866].map(rgb);

function background(x, y) {
  const t = clamp01((x * 0.45 + y * 0.85) / (SIZE * 1.2));
  const base = mix(BG_LIGHT, BG_DARK, t);
  const glow = clamp01(1 - Math.hypot(x - 260, y - 200) / 640);
  return mix(base, WHITE, glow * glow * 0.16);
}

// Converts a point into the coordinates of a card centred at (cx, cy) and turned by `angle` degrees.
function local(x, y, cx, cy, angle) {
  const dx = x - cx;
  const dy = y - cy;
  const c = Math.cos(rad(-angle));
  const s = Math.sin(rad(-angle));
  return [dx * c - dy * s, dx * s + dy * c];
}

function roundedRect(lx, ly, halfW, halfH, r) {
  const ax = Math.abs(lx);
  const ay = Math.abs(ly);
  if (ax > halfW || ay > halfH) return false;
  const nx = Math.max(ax - (halfW - r), 0);
  const ny = Math.max(ay - (halfH - r), 0);
  return nx * nx + ny * ny <= r * r;
}

function sign(px, py, ax, ay, bx, by) {
  return (px - bx) * (ay - by) - (ax - bx) * (py - by);
}

function triangle(px, py, a, b, c) {
  const d1 = sign(px, py, a[0], a[1], b[0], b[1]);
  const d2 = sign(px, py, b[0], b[1], c[0], c[1]);
  const d3 = sign(px, py, c[0], c[1], a[0], a[1]);
  const negative = d1 < 0 || d2 < 0 || d3 < 0;
  const positive = d1 > 0 || d2 > 0 || d3 > 0;
  return !(negative && positive);
}

const HALF_W = 250;
const HALF_H = 320;
const CORNER = 66;
const BACK = { cx: 448, cy: 468, angle: -14 };
const FRONT = { cx: 566, cy: 552, angle: 8 };

// "Repeat" arrow on the front card, in card coordinates.
const RING_X = 0;
const RING_Y = -62;
const RING_R = 132;
const RING_T = 46;
const GAP_FROM = 282; // degrees, clockwise from +x (y points down)
const GAP_TO = 345;
const polar = (r, deg) => [RING_X + r * Math.cos(rad(deg)), RING_Y + r * Math.sin(rad(deg))];
const ARROW = [polar(RING_R + RING_T * 1.05, GAP_FROM), polar(RING_R - RING_T * 1.05, GAP_FROM), polar(RING_R, GAP_FROM + 27)];

function ring(lx, ly) {
  const r = Math.hypot(lx - RING_X, ly - RING_Y);
  if (Math.abs(r - RING_R) > RING_T / 2) return false;
  const deg = ((Math.atan2(ly - RING_Y, lx - RING_X) * 180) / Math.PI + 360) % 360;
  return deg < GAP_FROM || deg > GAP_TO;
}

function frontArt(lx, ly) {
  if (ring(lx, ly) || triangle(lx, ly, ...ARROW)) return INK;
  for (let i = 0; i < 5; i++) {
    const bx = (i - 2) * 78;
    if (roundedRect(lx - bx, ly - 208, 29, 29, 13)) return BOXES[i];
  }
  return null;
}

function paint(x, y) {
  let c = background(x, y);

  const [bx, by] = local(x, y, BACK.cx, BACK.cy, BACK.angle);
  if (roundedRect(bx, by, HALF_W, HALF_H, CORNER)) c = MARIGOLD;

  const [sx, sy] = local(x, y, FRONT.cx + 14, FRONT.cy + 26, FRONT.angle);
  if (roundedRect(sx, sy, HALF_W, HALF_H, CORNER)) c = mix(c, SHADOW, 0.32);

  const [fx, fy] = local(x, y, FRONT.cx, FRONT.cy, FRONT.angle);
  if (roundedRect(fx, fy, HALF_W, HALF_H, CORNER)) c = frontArt(fx, fy) ?? PAPER;

  return c;
}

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
        const c = paint(px + (sx + 0.5) * step, py + (sy + 0.5) * step);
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
