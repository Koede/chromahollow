// Renders hand-typed pixel drawings to a PNG.
//   node draw.js a.js [b.js ...] -o out.png [--height 640]
// A drawing file is: module.exports = { name, note, legend: {"x": "#rrggbb"}, rows: ["..x..", ...] }
// "." and " " are empty. Each drawing is shown magnified, with an actual-size copy (2x) under it.
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

function load(file) {
  const full = path.resolve(file);
  delete require.cache[full];
  const d = require(full);
  const w = Math.max(...d.rows.map(r => r.length)), h = d.rows.length;
  const px = new Array(w * h).fill(null);
  const colors = new Set();
  d.rows.forEach((row, y) => [...row].forEach((ch, x) => {
    if (ch === "." || ch === " ") return;
    const hex = d.legend[ch];
    if (!/^#[0-9a-f]{6}$/i.test(hex || "")) throw new Error(`${file}: row ${y} column ${x}: '${ch}' has no #rrggbb color in the legend`);
    colors.add(hex);
    px[y * w + x] = [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16));
  }));
  const ragged = d.rows.filter(r => r.length !== w).length;
  console.log(`${path.basename(file)}: ${w}x${h}, ${colors.size} colors${ragged ? `, ${ragged} rows shorter than ${w}` : ""}`);
  return { w, h, px, name: d.name };
}

const crcTable = Array.from({ length: 256 }, (_, n) => {
  for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1;
  return n >>> 0;
});
function chunk(type, data) {
  const body = Buffer.concat([Buffer.from(type), data]);
  let c = 0xffffffff;
  for (const b of body) c = crcTable[(c ^ b) & 255] ^ (c >>> 8);
  const out = Buffer.alloc(body.length + 8);
  out.writeUInt32BE(data.length, 0);
  body.copy(out, 4);
  out.writeUInt32BE((c ^ 0xffffffff) >>> 0, out.length - 4);
  return out;
}
function png(W, H, rgb) {
  const raw = Buffer.alloc((W * 3 + 1) * H);
  for (let y = 0; y < H; y++) rgb.copy(raw, y * (W * 3 + 1) + 1, y * W * 3, (y + 1) * W * 3);
  const head = Buffer.alloc(13);
  head.writeUInt32BE(W, 0);
  head.writeUInt32BE(H, 4);
  head[8] = 8;
  head[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", head), chunk("IDAT", zlib.deflateSync(raw)), chunk("IEND", Buffer.alloc(0))]);
}

const DIGITS = ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001", "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"];

function sheet(drawings, target) {
  const gap = 32, label = 48;
  const cells = drawings.map(d => {
    const k = Math.max(2, Math.floor(target / d.h));
    return { d, k, w: Math.max(d.w * k, d.w * 2, 120), big: d.h * k, small: d.h * 2 };
  });
  const bigH = Math.max(...cells.map(c => c.big)), smallH = Math.max(...cells.map(c => c.small));
  const perRow = drawings.length > 4 ? Math.ceil(drawings.length / 2) : drawings.length;
  const rows = [];
  for (let i = 0; i < cells.length; i += perRow) rows.push(cells.slice(i, i + perRow));
  const rowH = label + bigH + gap + smallH + gap;
  const W = Math.max(...rows.map(r => r.reduce((a, c) => a + c.w + gap, gap))), H = rows.length * rowH + gap;
  const rgb = Buffer.alloc(W * H * 3);
  const rect = (x, y, w, h, c) => {
    for (let j = Math.max(0, y); j < Math.min(H, y + h); j++)
      for (let i = Math.max(0, x); i < Math.min(W, x + w); i++) rgb.set(c, (j * W + i) * 3);
  };
  rect(0, 0, W, H, [46, 41, 60]);
  const paint = (d, k, x, y) => d.px.forEach((c, i) => { if (c) rect(x + (i % d.w) * k, y + Math.floor(i / d.w) * k, k, k, c); });
  let n = 0;
  rows.forEach((row, r) => {
    let x = gap;
    const y = gap + r * rowH;
    for (const c of row) {
      n++;
      [...String(n)].forEach((ch, p) => [...DIGITS[+ch]].forEach((bit, i) => { if (bit === "1") rect(x + p * 28 + (i % 3) * 7, y + Math.floor(i / 3) * 7, 7, 7, [243, 236, 221]); }));
      paint(c.d, c.k, x + Math.floor((c.w - c.d.w * c.k) / 2), y + label + bigH - c.big);
      paint(c.d, 2, x + Math.floor((c.w - c.d.w * 2) / 2), y + label + bigH + gap + smallH - c.small);
      x += c.w + gap;
    }
  });
  return png(W, H, rgb);
}

const args = process.argv.slice(2);
const files = [];
let out = "sheet.png", height = 640;
for (let i = 0; i < args.length; i++) {
  if (args[i] === "-o") out = args[++i];
  else if (args[i] === "--height") height = +args[++i];
  else files.push(args[i]);
}
fs.writeFileSync(out, sheet(files.map(load), height));
console.log("wrote " + path.resolve(out));
