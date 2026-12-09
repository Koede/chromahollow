// Iris, drawn by hand. Layers are typed pixel by pixel, back to front; each gets an ink edge
// where it meets empty space, so the outer silhouette is outlined and parts stay separate.
const legend = {
  k: "#120e1b",
  A: "#1f1b2e", B: "#3a3550", C: "#5d5770", D: "#87809a", E: "#c9c6da",
  F: "#746d88", G: "#a8a2b6", H: "#ccc6d4", I: "#f3f0f6",
  n: "#0b0811", o: "#211a2e",
  s: "#968896", S: "#d2c4be", T: "#ebe1d9",
  p: "#151220", q: "#28222c", r: "#403846", t: "#5c5363",
  w: "#6f6678", W: "#a1979c", V: "#c7beb9",
  x: "#06050a", y: "#1b1824", z: "#77748e",
  h: "#403842", j: "#625866",
  m: "#61667f", M: "#9ba1b6", N: "#d3d7e4", O: "#ffffff",
  u: "#a59ea6", U: "#ddd5c8", Y: "#f4eee2",
  e: "#ff4438", f: "#ffc2b8", g: "#8e2f3e",
};
const layers = [];
const L = (x, y, rows) => layers.push({ x, y, rows });
const rep = (n, rows) => Array.from({ length: n }, (_, i) => rows[i % rows.length]);

/* Sable's axe, far too big for her, hung across the small of her back */
L(10, 46, [
  "jjjjjjjjWWjjjjjjjjjjjjjj",
  "hhhhhhhhwwhhhhhhhhhhhhhh",
]);
L(2, 42, [
  "....zzzz",
  "...zyyyyz",
  "..zyxxxxyz",
  "..zxxxxxxy",
  "..zxxxxxxy",
  ".zyxxxxxxy",
  ".zxxxxxxxxy",
  "zyxxxxxxxxxy",
  "zxxxxxxxxxxxy",
  "zxxxxxxxxxxxxy",
  "zxxxxxxxxxxxxxy",
  "zxxxxxxxxxxxxxxy",
  "zxxxxxxxxxxxxxxyz",
  "zyxxxxxxxxxxxxyyz",
  ".zyyxxxxxxxyyzz",
  "..zzyyyyyyzzz",
  "....zzzzzzz",
]);

/* far leg, back and braced */
L(22, 52, [
  ".........qqqqqqq",
  "........qqqqqqqr",
  "........qqqqqqr",
  ".......qqqqqqqr",
  ".......qqqqqqr",
  "......qqqqqqqr",
  "......qqqqqqr",
  ".....qqqqqqqr",
  ".....qqqqqqr",
  ".....qqqqqqr",
  "....qqqqqqqr",
  "....qqqqqqr",
  "....qqqqqqr",
  "....qqqqqqr",
  "....qqqqqqr",
  ...rep(11, ["....wWWWWWw", "....wwWWWWw", "....qwwwwwq"]),
  "...pqqqqqr",
  "...pqqqqqrr",
  "...pqqqqqqrr",
  "...pqqqqqqqrr",
  "..ppqqqqqqqqrr",
  "..ppqqqqqqqqqrr",
  "..pppqqqqqqqqqr",
  "..ppppppppppppp",
  "..ppppppppppppp",
]);
/* near leg, stepped forward, a patch on the knee */
L(36, 50, [
  "rrrrrrrr",
  "rrrrrrrrt",
  ".rrrrrrrtt",
  ".rrrrrrrrtt",
  "..rrrrrrrtt",
  "..rrrrrrrrtt",
  "...rrrrrrrtt",
  "...rrrrrrrrtt",
  "....rrrrrrrtt",
  "....rrrrrrrtt",
  ".....rrrrrrtt",
  ".....rrrrrrtt",
  ".....rCCCCCtt",
  ".....rCDCDCtt",
  ".....rCCCCCtt",
  ".....rrrrrrtt",
  ...rep(12, [".....WVVVVVW", ".....wWVVVVW", ".....wwwWWWw"]),
  "....qrrrrrrtt",
  "....qrrrrrrtt",
  "....qrrrrrrrtt",
  "....qrrrrrrrrtt",
  "....qrrrrrrrrrtt",
  "....qqrrrrrrrrrtt",
  "....qqqrrrrrrrrrtt",
  "....pppppppppppppp",
  "....pppppppppppppp",
]);

/* a short capelet cut from old sailcloth, torn behind */
L(14, 26, [
  "................BBCCCC",
  "..............BBCCCCCCC",
  ".............BCCCCCCCCCC",
  "............BCCCCCCCCCCCD",
  "...........BCCCCBCCCCCCCDD",
  "..........BCCCCBCCCCCCCCCDD",
  ".........BCCCCBCCCCCCCCCCDDD",
  "........BCCCCBCCCCCCCCCCCDDD",
  ".......BCCCCBBCCCCCCCCCCCCDDD",
  "......BCCCCBBCCCCCCBCCCCCCDDD",
  ".....BCCCCBBCCCCCCBBCCCCCCCDD",
  "....BCCCCBBCCCCCCBBCCCCCCCCDD",
  "...BCCCCBBCCCCCCBBCCCCCCCCCDD",
  "..BCCCBBBCCCCCBBBCCCCCCCCCCDD",
  ".BCCBB.BCCCCBB.BCCCCCCCCCCCD",
  ".BCB...BCCCBB..BCCCCBCCCCCD",
  "BCB.....BCBB...BCCCB.BCCCCD",
  "BB......BB.....BCCB...BCCD",
  "B.......B.......BB.....BCD",
  "........................B",
]);
/* quilted jacket, belted, its skirt in tatters */
L(30, 30, [
  "......CCDDE",
  ".....BCCDDDE",
  ...rep(9, [".....BCDBCDDE"]),
  "....BBCDBCDDE",
  "...BBCCDBCDDE",
  "..BBCCCDBCDDE",
  ".BBCCCCDBCDDE",
  "BBCCCCCDBCDDEE",
  "pqqqqqqqqrrUrrt",
  "pqqqqqqqqqrrrrt",
  "BCCDBCCDBCCDBCDE",
  "BCCDBCCDBCCDBCDE",
  "BCCDBCCDBCCDBCDE",
  "BCCDBCCDBCCDBCDDE",
  "BCCDBCCDBCCDBCCDE",
  "BCC.BCCDB.CDBCC.E",
  "BC...CCD...DBC",
  "B.....C......B",
]);

/* the long scarf, thrown back over her shoulder */
L(0, 16, [
  "...........HHHH",
  ".........HHHHHHHH",
  "......HHHHGGGGHHHHH",
  "....HHGGGGGGGGGGHHHHH",
  "...HGGGGFFFFFFGGGGGHHHHH",
  "..HGGGFFF......FFGGGGGHHHHH",
  ".GGGFF............FFGGGGGHHHHH",
  ".GGF................FFFGGGGGHHHHH",
  "GGF.....................FFGGGGGHHHHH",
  "GF.F........................FFGGGGHHH",
  "F.F.F...............................FG",
  "F.F",
  "..F",
]);

/* padded hood with a short stiff peak, a seam down its crown */
L(28, 3, [
  "..........BBCCCCCC",
  ".......BBCCCCCCCCCCD",
  ".....BBCCCCCCACCCCCDD",
  "....BCCCCCCCCACCCCCDDD",
  "...BCCCCCCCCCCACCCCCDDD",
  "..BCCCCCCCCCCCACCCCCCDDD",
  "..BCCCCCCCCCCCCACCCCCCDD",
  ".BCCCCCCCCCCCCCACCCCCCDDD",
  ".BCCCCCCCCCCCCCCACCCCCCDD",
  ".BCCCCCCCCCCCCCCACCCCCCDDDD",
  "BBCCCCCCCCCCCCCCCADDDDDDDEEEEE",
  "BCCCCCCACCCCCCAAAAAAAAAAAAAAAA",
  "BCCCCCCACCCCCA",
  "BCCCCCCCACCCCA",
  "BCCCCCCCACCCCA",
  "BBCCCCCCACCCCA",
  ".BCCCCCCACCCCA",
  ".BCCCCCCACCCCA",
  ".BBCCCCCACCCDA",
  "..BCCCCCACCCDA",
  "..BBCCCCACCDA",
  "...BBCCCCCCDA",
  "....BBCCCCDA",
  ".....BBBBBB",
]);
/* her face, shaded under the peak */
L(41, 15, [
  "osssssssssssss",
  "ossSSSSSSSSSSSs",
  "osSSSSSSSSSSSSSs",
  "osSSSSSSSSSSSSST",
  "osSSSSSSSSSSSSSTT",
  "osSSSSSSSSSSSSSST",
  "osSSSSSSSSSSSSSs",
  "osSSSSSSSSSSSSs",
  "osSSSSSSSSSsSSS",
  "ossSSSSSSSSSSs",
  ".ossSSSSSSSs",
  "..osssssss",
]);
/* the one eye, and a plaster on her cheek */
L(43, 18, [
  ".kkkkk",
  "kgeefg",
  "kgeeeg",
  ".ggggs",
]);
L(45, 22, ["VV", "VVV"]);
/* pale fringe falling over the other eye */
L(42, 15, [
  "GHHHHHHHHHHHHHG",
  ".GHHHG.GHHHHHHG",
  "..GG...GHHHHHHG",
  ".......GHHHIHHG",
  "........GHHIHG",
  "........GHHHHG",
  ".........GHHG",
  ".........GHG",
  "..........G",
]);

/* scarf wound twice around her neck */
L(33, 25, [
  "....GHHHHHHHHHHHHHG",
  "..GHHHIIIHHHHHIIIHHG",
  ".GHHHIIIIHHHHHIIIIHHG",
  "GGHHHHHHHGGGHHHHHHHHG",
  "GGGGHHHHGGGGGGHHHHHGG",
  ".FGGGGGGGFFFGGGGGGGF",
  "..FFFFFFFF...FFFFFF",
]);
/* hood drawstring toggles */
L(43, 32, ["E.E", "D.D"]);

/* small round white shield, strapped on her far arm */
L(47, 29, [
  "....uuuu",
  "..uuUUUUu",
  ".uUUUUYYYu",
  ".uUUUUUYYYu",
  "uUUUUUUUYYu",
  "uUUUUUUUYYu",
  "uUUUuUUUUYu",
  "uUUuUUUUUYu",
  "uUUUUUUUUUu",
  "uUUUUUUUUUu",
  "uuUUUUUUUUu",
  ".uuUUUUUUu",
  ".uuuUUUUUu",
  "..uuuuuuu",
  "....uuu",
]);

/* plain gray sword, held low and forward */
L(45, 45, [
  "z",
  ".z",
  "..z.....",
  "........z",
  ".......z",
  "......mNO",
  "........mNO",
  ".........mMNO",
  "...........mNO",
  "............mNO",
  ".............mMNO",
  "...............mNO",
  "................mNO",
  ".................mMNO",
  "...................mNO",
  "....................mNN",
  ".....................mM",
  "......................m",
]);
/* near arm, sleeve then bound forearm and fist */
L(37, 31, [
  "..CDDE",
  ".BCDDE",
  ".BCDDE",
  ".BCDDE",
  ".BCDDE",
  ".BCCDE",
  ".BCCDE",
  ".BCCDDE",
  ".BCCDDE",
  "..BCCDE",
  "..wWWVV",
  "..wWWVVV",
  "...wwWVVV",
  "....wWWVVV",
  ".....wwWVVV",
  "......wWWVVV",
  ".......wwWVVV",
  "........wWVVVV",
  "........wwWVVV",
  ".........wwWW",
]);

const W = 72, H = 90;
const grid = Array.from({ length: H }, () => new Array(W).fill("."));
for (const l of layers) {
  const mine = new Set();
  l.rows.forEach((row, j) => [...row].forEach((ch, i) => {
    const x = l.x + i, y = l.y + j;
    if (ch === "." || x < 0 || y < 0 || x >= W || y >= H) return;
    grid[y][x] = ch;
    mine.add(y * W + x);
  }));
  for (const p of mine) {
    const x = p % W, y = (p - x) / W;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const a = x + dx, b = y + dy;
      if (a < 0 || b < 0 || a >= W || b >= H || mine.has(b * W + a) || grid[b][a] !== ".") continue;
      grid[b][a] = "k";
    }
  }
}
module.exports = { name: "Iris", note: "Padded peaked hood, quilted jacket, sailcloth capelet, axe across her back.", legend, rows: grid.map(r => r.join("")) };
