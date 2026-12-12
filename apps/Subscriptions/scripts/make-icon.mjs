// Draws the Subscriptions app icon: 1024×1024 RGB PNG without transparency.
// A paper receipt with a dark calendar binding and three coloured subscription rows
// on a warm tomato background.
// Usage: node apps/Subscriptions/scripts/make-icon.mjs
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

const BG_TOP = rgb(0xff8a5c);
const BG_BOTTOM = rgb(0xb02e1c);
const WHITE = rgb(0xffffff);
const PAPER = rgb(0xfffcf7);
const BINDING = rgb(0x2a2522);
const HOLE = rgb(0xf1e9df);
const LINE = rgb(0xe2d9ce);
const SHADOW = rgb(0x5c140b);
const ROWS = [0xe4572e, 0x14a098, 0x3d74b8].map(rgb);

function background(x, y) {
  const t = clamp01((x * 0.35 + y * 0.9) / (SIZE * 1.15));
  const base = mix(BG_TOP, BG_BOTTOM, t);
  const glow = clamp01(1 - Math.hypot(x - 230, y - 170) / 620);
  return mix(base, WHITE, glow * glow * 0.18);
}

function roundedRect(lx, ly, halfW, halfH, r) {
  const ax = Math.abs(lx);
  const ay = Math.abs(ly);
  if (ax > halfW || ay > halfH) return false;
  const nx = Math.max(ax - (halfW - r), 0);
  const ny = Math.max(ay - (halfH - r), 0);
  return nx * nx + ny * ny <= r * r;
}

// The receipt, in coordinates centred on the receipt.
const CX = 512;
const CY = 528;
const HALF_W = 300;
const HALF_H = 350;
const CORNER = 64;
const TOOTH = 60; // width of one zigzag tooth along the torn bottom edge
const ZIG = 34; // depth of the teeth
const BAND = 150; // height of the dark binding at the top

function receipt(lx, ly) {
  if (Math.abs(lx) > HALF_W || ly < -HALF_H || ly > HALF_H) return false;
  // Rounded top corners.
  if (ly < -HALF_H + CORNER && Math.abs(lx) > HALF_W - CORNER) {
    const dx = Math.abs(lx) - (HALF_W - CORNER);
    const dy = ly - (-HALF_H + CORNER);
    if (dx * dx + dy * dy > CORNER * CORNER) return false;
  }
  // Torn bottom edge.
  if (ly > HALF_H - ZIG) {
    const t = (((lx + HALF_W) % TOOTH) + TOOTH) % TOOTH / TOOTH;
    const tooth = 1 - Math.abs(2 * t - 1);
    return ly <= HALF_H - ZIG + ZIG * tooth;
  }
  return true;
}

function receiptArt(lx, ly) {
  if (ly < -HALF_H + BAND) {
    for (const hx of [-150, 150]) {
      if (Math.hypot(lx - hx, ly - (-HALF_H + BAND / 2)) <= 24) return HOLE;
    }
    return BINDING;
  }
  const rowsY = [-80, 60, 200];
  for (let i = 0; i < rowsY.length; i++) {
    const y = rowsY[i];
    if (roundedRect(lx + 178, ly - y, 46, 46, 16)) return ROWS[i];
    if (roundedRect(lx - 55, ly - y + 16, 150, 13, 13)) return LINE;
    if (roundedRect(lx - 5, ly - y - 20, 100, 11, 11)) return mix(LINE, PAPER, 0.4);
  }
  return PAPER;
}

function paint(x, y) {
  let c = background(x, y);
  if (receipt(x - CX - 18, y - CY - 28)) c = mix(c, SHADOW, 0.3);
  const lx = x - CX;
  const ly = y - CY;
  if (receipt(lx, ly)) c = receiptArt(lx, ly);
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
