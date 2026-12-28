// Writes godot/red.json: the Red Kingdom as one vast battlefield. node gen-red-field.js
// The first 2,520 px are the built opening and siege line (road, trench, kennel, two beasts, the tall
// palisade, the pit, the two engines, the watch tower). Past them lies the field: 6,000 px of open,
// flat ground where the garrison comes at her in waves, never more than three on their feet at once
// (see "waves" in sim.gd). Lanterns stand about 1,500 px apart. When the last wave is down the
// field's far palisade opens on the banner bearer's line; past the bearer the gate, and past the gate
// the Drop: the run out, three foes that wake with the red, the last beast and the way out.
const fs = require("fs"), path = require("path");
const root = path.join(__dirname, "../../..");
const G = 150, ROAD = 124;
const solids = [[470, 118, 12, "palisade"], [980, 112, 30, "cart"], [1010, 124, 170, "plateau"],
  [1300, 124, 120, "plateau"], [1640, 124, 120, "plateau"], [1956, 62, 16, "palisade"], [2300, 20, 60, "tower"],
  [2360, 124, 160, "plateau"]];
const foes = [{ kind: "beast", x: 820 }, { kind: "beast", x: 1540 }, { kind: "thrower", x: 1906, facing: -1 },
  { kind: "thrower", x: 2240, facing: -1 }];
const lanterns = [40, 540, 1330, 1790, 2070, 2440];
// the field: one plateau at the road's height, the far palisade at its end
const F0 = 2520, F1 = F0 + 6000;
solids.push([F0, ROAD, F1 - F0, "plateau"]);
solids.push([F1, ROAD - 200, 20, "palisade"]);
const fieldGate = solids.length - 1;
for (let lx = F0 + 1480; lx < F1 - 200; lx += 1500) lanterns.push(lx);
// the bearer's line, the gate and the Drop, all at the road's height
const A = F1 + 70;                      // arena start
solids.push([F1 + 20, ROAD, 1600, "plateau"]);
const gateAt = A + 410;
solids.push([gateAt, ROAD - 200, 20, "gate"]);
const gateIdx = solids.length - 1;
lanterns.push(F1 + 40);                  // front: the last before the boss
const front = lanterns.length - 1;
lanterns.push(gateAt + 60);             // after
const after = lanterns.length - 1;
foes.push({ kind: "bearer", x: A + 260 });
// the Drop: the run out, a pike, a hound and a bulwark that wake with the red, then the last beast
[["pike"], ["beast", "hound"], ["bulwark"]].forEach(([kind, spec], i) => {
  const d = { kind, x: gateAt + 260 + i * 220, wakes: "red" };
  if (spec) d.spec = spec;
  foes.push(d);
});
const lastX = gateAt + 260 + 3 * 220 + 120;
foes.push({ kind: "beast", x: lastX, wakes: "red" });
const width = F1 + 20 + 1600;
const exit = width - 40;
// The waves. Each is a list of foes; up to `cap` of a wave are on their feet at once, the next coming
// in as one falls, from either side of her, just off the screen. A wave ends when all of it is down;
// a breather, then the next. The Gate Warden leads the fifth, the Standard Guard the eighth.
const H = { kind: "beast", spec: "hound" }, R = { kind: "thrower", spec: "repeater" }, k = kind => ({ kind });
const waves = [
  [H, k("pike"), H],
  [k("pike"), R, k("scrambler"), k("scrambler")],
  [k("bulwark"), H, k("hookman"), k("pike")],
  [k("dropper"), H, R, k("pike"), k("scrambler")],
  [k("warden"), k("pike"), k("pike")],
  [H, H, k("bulwark"), k("hookman"), R],
  [k("dropper"), k("scrambler"), k("scrambler"), k("bulwark"), H, k("pike")],
  [k("lieutenant"), k("lieutenant"), k("hookman")],
  [H, k("bulwark"), R, k("pike"), k("dropper"), k("hookman")],
];
const out = {
  note: "The Red Kingdom as one vast battlefield: the road and the siege line, then a 6,000 px field held against waves, the bearer's line, the gate and the run out. Written by docs/studio/tools/gen-red-field.js; edit that, not this. Same conventions as level.json.",
  name: "THE RED KINGDOM", tall: true, width, ground: G, top: -200, light: -1,
  solids, platforms: [], pits: [[2120, 2170]], lanterns, foes,
  herder: [330, exit - 30],
  // the reopening secrets (godot/secrets.gd): three behind doors the slash has always opened, one in the watch tower's foot
  secrets: [
    { id: "red_brazier", needs: ["orange"], how: "flame", x: 2466, floor: ROAD, behind: "shed", art: "brazier" },
    { id: "red_cairn", needs: ["vermilion"], how: "third", x: 2476, floor: ROAD, behind: "shed", art: "cairn" },
    { id: "red_playbill", needs: ["magenta"], how: "ovation", x: F0 + 400, floor: ROAD, behind: "playbill", dummy: F0 + 436, art: "playbill" },
    { id: "red_infirmary", needs: ["purple"], how: "third", x: 2304, floor: G, mends: true, perch: [2284, G], art: "infirmary" }],
  // (the kennel and the gate keep their places, 0 and 1, in the list); the shed on the siege
  // terrace (orange's cold brazier, vermilion's oath cairn) and magenta's playbill on the field's
  // ruined council tower are the return rooms the slash opens, needed by nothing
  // the red's lingering survivor, on the siege road before the field (godot/survivors.gd)
  survivors: [{ id: "drummer", x: 2405, line: "WE DRUMMED THE ADVANCE. NO ONE TAUGHT US A BEAT FOR STOPPING." }],
  seals: [{ id: "kennel", x: 1300, solid: -1 }, { id: "gate", x: gateAt, solid: gateIdx }, { id: "shed", x: 2470, solid: -1 },
    { id: "playbill", x: F0 + 400, solid: -1 }],
  field: [F0, F1], field_gate: fieldGate, waves, cap: 3, breather: 120,
  arena: [A, A + 390], exit, drop: [gateAt, lastX - 120],
  beats: { trench: 2, siege: 3, tower: 5, front, after },
};
fs.writeFileSync(path.join(root, "godot/red.json"), JSON.stringify(out, null, 1).replace(/\n\s+(?=[\d\[\]\{"-])/g, " "));
console.log("width", width, "field", out.field, "lanterns", lanterns, "waves", waves.length, "wave foes", waves.flat().length, "arena", out.arena, "exit", exit);
