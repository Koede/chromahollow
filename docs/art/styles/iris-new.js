// Iris, new look. Every pixel is typed here by hand, in layers from back to front.
// "." is empty. Colors are the studio's Hollow Ink ramps. Each layer gets a one-pixel ink edge.
const legend = {
  k: "#120e1b",
  A: "#1f1b2e", B: "#3a3550", C: "#5d5770", D: "#87809a", E: "#c9c6da",   // hood and cloak
  F: "#746d88", G: "#a8a2b6", H: "#ccc6d4", I: "#f3f0f6",                 // scarf and hair
  n: "#0b0811", o: "#211a2e",                                             // shade inside the hood
  s: "#968896", S: "#d2c4be", T: "#ebe1d9",                               // skin
  p: "#151220", q: "#28222c", r: "#403846", t: "#5c5363",                 // legs and boots
  w: "#6f6678", W: "#a1979c", V: "#c7beb9",                               // wraps
  x: "#06050a", y: "#1b1824", z: "#77748e",                               // black axe
  h: "#403842", j: "#625866",                                             // haft
  m: "#61667f", M: "#9ba1b6", N: "#d3d7e4", O: "#ffffff",                 // blade
  u: "#a59ea6", U: "#ddd5c8", Y: "#f4eee2",                               // shield
  e: "#ff4438", f: "#ffc2b8", g: "#8e2f3e",                               // eye
};

const layers = [];
const layer = (x, y, rows) => layers.push({ x, y, rows });

/* her friend's war axe: far too big for her, and she carries it anyway */
layer(14, 22, [
  "yhj",
  ".yhj", "..yhj", "...yhj", "....yhj", ".....yhj", "......yhj", ".......yhj", "........yhj",
  ".........yhj", "..........yhj", "...........yhj", "............yhj", ".............yhj",
  "..............yhj", "...............yhj", "................yhj", ".................yhj",
  "..................yhj", "...................yhj", "....................yhj", ".....................yhj",
  "......................yhj", ".......................yhj", "........................yhj",
  ".........................yhj", "..........................yhj", "...........................yhj",
  "............................yhj", ".............................yhj", "..............................yhj",
  "...............................yhj", "................................yhj", ".................................yhj",
  "..................................yhj", "...................................yhj", "....................................yhj",
  ".....................................yhj", "......................................yhj", ".......................................yhj",
  "........................................yhj", ".........................................yhj", "..........................................yhj",
  "...........................................zzz", "............................................zz",
]);
layer(1, 3, [
  "..........zz",
  "........zzyyz",
  "......zzyyyyyz",
  ".....zyyxxxxyz",
  "....zyxxxxxxxyz",
  "...zyxxxxxxxxxz",
  "..zyxxxxxxxxxxyz",
  "..zxxxxxxxxxxxxyz",
  ".zyxxxxxxxxxxxxxyyz",
  ".zxxxxxxxxxxxxxxxxyyz",
  "zyxxxxxxxxxxxxxxxxxxyy",
  "zyxxxxxxxxxxxxxxxxxxxyz",
  "zxxxxxxxxxxxxxxxxxxxxyz",
  "zxxxxxxxxxxyyxxxxxxxxy",
  "zxxxxxxxxy...zyxxxxxy",
  "zxxxxxxy.......zyxxx",
  "zyxxxxy..........yx",
  ".zxxxy",
  ".zyxy",
  "..zy",
  "..z",
]);
layer(17, 19, ["zNz", ".zmz", "..zz"]);
/* scarf tail, streaming behind in a long S */
layer(0, 38, [
  "..........................HHHIIHH",
  "......................HHHHHHHHHHHHH",
  "...................HHHGGGGGGGGGGGGGG",
  ".HHH.............HHGGGGGGGGGGGGFFGGG",
  "HHGGHHH........HHGGGGGGGFFFFFFFFGG",
  ".GGGGGGHHHHHHHHGGGGGFFFF....FFF",
  "..FFGGGGGGGGGGGGGFFF",
  "....FFFGGGGGGGFFF",
  "..HH...FFFFFFF",
  "..GG",
]);
/* second, shorter end of the scarf */
layer(10, 47, [
  "..........GGGGG",
  "......GGGGGGFFF",
  "...GGGGFFFFF",
  ".GGGFFF",
  "GGFF.F",
  "F.F",
]);

/* far leg */
layer(31, 66, [
  ".qqqq",
  ".qqqqq",
  "qqqqq",
  "qqqq",
  "qqqq",
  "qqqq",
  ".qqq",
  ".qqq",
  ".www",
  ".qww",
  ".wwq",
  ".qww",
  ".www",
  "qqqq",
  "qqqq",
  "qrrr",
  "qqrrr",
  "qqqrrrr",
  "pppqqqqq",
  "pppppppp",
]);
/* near leg, stepped forward */
layer(40, 65, [
  "rrrrr",
  "rrrrrr",
  ".rrrrrt",
  "..rrrrtt",
  "...rrrrt",
  "....rrrt",
  "....rrrt",
  "....rrtt",
  "....WWVV",
  "....wWWV",
  "....VVWw",
  "....wWVV",
  ".....WWV",
  "....rrttt",
  "....qrrtt",
  "....qrrrt",
  "....qrrrtt",
  "....qrrrrrttt",
  "....qqqrrrrrtt",
  "....pppqqqqqqq",
  "....pppppppppp",
]);

/* ragged cape and tunic */
layer(19, 43, [
  ".............BBBCCCCCCCCDD",
  "...........BBCCCCCCCCCCDDDDE",
  ".........BBCCCCCCCCCCCCCDDDDE",
  "........BCCCCCCBCCCCCCCCCDDDDE",
  ".......BCCCCCCBBCCCCCCCCCCDDDE",
  "......BCCCCCCBBCCCCCCCBCCCDDDDE",
  ".....BCCCCCCCBCCCCCCCBBCCCCDDDE",
  ".....BCCCCCCBBCCCCCCCBCCCCCCDDE",
  "....BCCCCCCCBCCCCCCCBBCCCCCCDDDE",
  "...BCCCCCCCBBCCCCCCCBCCCCCCCCDDE",
  "...BCCCCCCCBCCCCCCCBBCCCBCCCCDDE",
  "..BCCCCCCCBBCCCCCCCBCCCCBCCCCDDE",
  "..BCCCCCCCBCCCCCCCCBCCCCBBCCCCDE",
  ".BCCCCCCCBBCCCCCCCBBCCCCCBCCCCDE",
  ".BCCCCBCCBCCCCCBCCBCCCCCCBBCCCCD",
  "BCCCCBBCCBCCCCBBCCBCCCBCCCBCCCCD",
  "BCCCBB.BCBBCCBB.BCBCCBBBCCBCCBCC",
  "BCCBB...BCBCBB...BBCCB..BCBCBB.BC",
  "BCB.....BCB.B.....BCB....BBCB...B",
  "BB.......BB........BB.....BB",
  "B.........B.........B......B",
]);
/* belt and strap across the chest */
layer(33, 47, [
  "rt",
  ".rt",
  "..rt",
  "...rt",
  "....rt",
  ".....rt",
  "......rt",
  ".......rt",
  "........rt",
  ".........rt",
  "..qrrrrrrrrrrtt",
  "..qqqqqqqqrUUrr",
  "............uu",
]);

/* hood, shoved back off her forehead and sagging behind */
layer(19, 7, [
  "................CCCCDDDDDDDEE",
  "............CCCCCCCCCCDDDDDDDEE",
  ".........CCCCCCCCCCCCCCCDDDDDEE",
  ".......BCCCCCCCCCCCCCCCCCDDDEE",
  ".....BBCCCCCCCCCCCCCCCCCDDDEE",
  "....BBCCCCCCCCBCCCCCCCCDDDEE",
  "...BBCCCCCCCBBCCCCCCCCDDDEE",
  "..BBCCCCCCCBBCCCCCCCCCDDEE",
  "..BCCCCCCCBBCCCCCCCCCDDDE",
  ".BBCCCCCCBBCCCCCCCCCCDDEE",
  ".BCCCCCCCBCCCCCCCCCCCDDE",
  ".BCCCCCCBBCCCCCCCCCCDDDE",
  "BBCCCCCCBCCCCCCCCCCCDDE",
  "BCCCCCCBBCCCCCCCCCCCDDE",
  "BCCCCCBBCCCCCCCCCCCDDDE",
  "BCCCCBBBCCCCCCCCCCCCDDE",
  "BCCCBB.BCCCCCCCCCCCCDDE",
  "BCCBB..BBCCCCCCCCCCCDDEE",
  "BCCB....BBCCCCCCCCCCDDDEE",
  "BCB......BBCCCCCCCCCCDDDEE",
  "BCB.......BBBCCCCCCCCCDDDE",
  "BB..........BBBCCCCCCCCDDE",
  "B.............BBBCCCCCCDE",
  "...............BBBBBBBBB",
]);
/* a patch someone sewed on for her */
layer(26, 14, [
  "AAAAAAA",
  "ADDDDDA.",
  "ADCDCDA",
  "ADDDDDA",
  "ADCDCDA",
  "AAAAAAA",
]);

/* her face */
layer(38, 17, [
  "......sSSSSSSSSS",
  "....ssSSSSSSSSSSSS",
  "...sSSSSSSSSSSSSSSS",
  "..sSSSSSSSSSSSSSSSSS",
  "..sSSSSSSSSSSSSSSSSS",
  ".ssSSSSSSSSSSSSSSTTS",
  ".sSSSSSSSSSSSSSSSTTS",
  ".sSSSSSSSSSSSSSSSTTS",
  ".sSSSSSSSSSSSSSSTTTS",
  ".sSSSSSSSSSSSSSSTTTS",
  ".sSSSSSSSSSSSSSSTTTSS",
  ".ssSSSSSSSSSSSSSTTTTSs",
  ".ssSSSSSSSSSSSSSSTTSsS",
  "..sSSSSSSSSSSSSSSSsss",
  "..ssSSSSSSSSSSSSSSSS",
  "...sSSSSSSSSSSsssSSS",
  "...ssSSSSSSSSSSSSSS",
  "....ssSSSSSSSSSSSS",
  ".....ssssSSSSSSSs",
  "........ssssssss",
]);
/* brow, lashes, the one eye she lets you see, and a set mouth */
layer(44, 23, [
  "...AAAA",
  ".AAA..AA",
  "",
  ".AAAAAAA",
  "AOOgeeOA",
  ".OOefeO",
  ".OOeeeO",
  "..sgggs",
]);
layer(53, 36, ["...q", "qqq"]);
/* a scrape on her cheek, taped up */
layer(41, 32, [
  "..VOO",
  ".VOwO",
  "VOwOV",
  "OOOV",
  "OV",
]);

/* messy hair, one long hank hanging over the other eye */layer(37, 7, [
  "...........GGGGGG",
  "........GGGGHHHHHGG",
  ".....FFGGGHHHHHHHHHGG",
  "...FFGGGGGGGGHHHHIHHGG",
  "..FFGGGGGGGGGGGHHHIIHGG",
  ".FFFGGGFGGGGGGGGGHHIIHGG",
  ".FFGGGFFGGGGFGGGGGHHHHGG",
  "FFFGGFFGGGGFFGGGGGGHHHGGF",
  "FFGGGFGGGGFFGGGFGGGGHHGGF",
  "FFGGFFGGGFF.GGFF.GGGHHHGF",
  "FFGFFGGGFF..GFF...GGHHHGF",
  "FFGF.GGFF...FF.....GHHHGF",
  "FFF..GF............GGHHGF",
  "FF...F.............FGHHGF",
  "FF.................FGHHGF",
  "FF.................FGGHGF",
  "FF..................FGHGF",
  "FF..................FGHGF",
  "FFF.................FGHF",
  ".FF.................FGGF",
  ".FF..................FGF",
  "..FF.................FGF",
  "..F..................FF",
  "......................F",
  ".....................F",
]);
/* tufts escaping at the back, and shade under the fringe */
layer(33, 27, [
  "..FGG",
  "..FGGF",
  ".FGGF",
  ".FGF",
  "FGFFG",
  "FF.FGF",
  "F...FF",
]);
layer(43, 17, [
  "..ss.ssss..ssss",
  ".s....ss....sss",
]);
/* the cowlick that never lies flat */
layer(50, 2, [
  "....GH",
  "..GHH",
  ".GH",
  ".GG",
  "GG",
  "G",
]);
/* hood rim lying over the hair at her temple */
layer(35, 9, [
  "......DE",
  "....DDE",
  "...DDE",
  "..CDE",
  "..CDE",
  ".CDE",
  ".CDE",
  "CDE",
  "CDE",
  "CDE",
  "CDE",
  "CDE",
  "CDE",
  "CDDE",
  ".CDE",
  ".CDE",
  ".CDDE",
  "..CDE",
  "..CDDE",
  "...CDDE",
  "....CDDE",
]);

/* a knitted scarf far too long for her: it was not made for someone this size */
layer(28, 37, [
  "..HHH",
  ".GHHHHFHHH.................HHF",
  ".GHHHHFHHHHFHHHFHH....HHFHHHHF",
  "GGHHHHFHHHHFHHHFHHHHFHHHFHHHHFH",
  "GGGHHFGHHHFGHHHFHHHHFHHHFHHHHFH",
  "GGGGGFGGGGFGHHFGHHHFGHHFGHHHGFG",
  "FGGGFGGGGFGGGGFGGGGFGGGFGGGGFGG",
  "FFGGFGGGGFGGGGFGGGGFGGGFGGGGFG",
  ".FFFFGGGFGGGGFGGGGFGGGFGGGGFF",
  "...FFFFFFFFFFFFFFFFFFFFFFFFF",
]);
/* near arm: sleeve, wrapped forearm */
layer(45, 47, [
  ".CDD",
  "CCDDE",
  "CCCDE",
  "BCCDDE",
  ".BCCDDE",
  "..BCCDDE",
  "...BCCDE",
  "....wWVV",
  "....wWWVV",
  ".....VVWw",
  ".....wWVVV",
  "......wWVV",
]);
/* gray sword, held low and ready: grip and guard, then the blade */
layer(48, 55, [
  "..z",
  "...zN",
  "....hj..........",
  ".....hj",
]);
layer(50, 56, [
  "..........",
]);
layer(55, 55, [
  "......NM",
  ".....NM",
  "....NMm",
]);
layer(55, 58, [
  "MNNm",
  ".mNNM",
  "..mMNNM",
  "...mMONM",
  "....mMNOM",
  ".....mMNOM",
  "......mMNOM",
  ".......mMNOM",
  "........mMNOM",
  ".........mMNOM",
  "..........mMNNM",
  "...........mMNN",
  "............mMN",
  ".............mM",
  "..............m",
]);
/* the fist closes over the grip, wrapped thick, with a loose end */
layer(49, 55, [
  "..VVOO",
  ".WVVOOV",
  "wWVVVVV",
  "wwWVwVV",
  ".wwWWV",
  "..ww",
  ".Vw",
  ".V",
]);
/* small round white shield on her far arm */
layer(22, 54, [
  "....uUUU",
  "..uUUYYYYU",
  ".uUUUUYYYYY",
  ".uUUuuuuUYYY",
  "uUUuUUUUuUYY",
  "uUuUUzNUUuYY",
  "uUuUUmzUUuUY",
  "uUUuUUUUuUUU",
  ".uUUuuuuUUU",
  ".uuUUUUUUUU",
  "..uuUUUUUu",
  "....uuuu",
]);

const W = 76, H = 87;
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

module.exports = { name: "Iris", note: "Big hood, high-wound scarf, one eye.", legend, rows: grid.map(r => r.join("")) };
