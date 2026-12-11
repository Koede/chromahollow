// Writes godot/red.json: the Red Kingdom as a climb. node gen-red-climb.js
// The first 2,520 px are the built opening and siege line (road, trench, kennel, two beasts, the tall
// palisade, the pit, the two engines, the watch tower). After that the ridge rises tier by tier to the Keep's roof, 2,350 px above the road, and the boss arena sits on top.
// The sim is a heightfield (one floor for each x), so the climb is a rising staircase to the right
// and not a stack of switchbacks. Tier steps stay under what a double jump and a vault clear (about
// 114 px), and the first three (62, 90, 104) are the palisade tiers that teach the climb.
const fs = require("fs"), path = require("path");
const root = path.join(__dirname, "../../..");
const G = 150, ROAD = 124, RISE = 2350;
const solids = [[470, 118, 12, "palisade"], [980, 112, 30, "cart"], [1010, 124, 170, "plateau"],
  [1300, 124, 120, "plateau"], [1640, 124, 120, "plateau"], [1956, 62, 16, "palisade"], [2300, 20, 60, "tower"],
  [2360, 124, 160, "plateau"]];
const foes = [{ kind: "beast", x: 820 }, { kind: "beast", x: 1540 }, { kind: "thrower", x: 1906, facing: -1 },
  { kind: "thrower", x: 2240, facing: -1 }];
const lanterns = [40, 540, 1330, 1790, 2070, 2440];
const steps = [62, 90, 104, 80, 92, 86, 98, 84, 100, 88, 94, 82, 96, 90, 86, 100, 92, 84, 98, 88, 94, 90, 86, 96, 92];
// tier 12 is the Gate Warden's hall (outpost III) and tier 18 the Standard Guard's yard (outpost IV)
const HALL = 12, YARD = 18, COUNCIL = 6;
const widths = [250, 230, 270, 240, 260, 250, 230, 270, 250, 240, 260, 230, 420, 250, 240, 260, 250, 230, 380, 240, 260, 250, 230, 270, 250];
let x = 2520, top = ROAD, risen = 0;
const tiers = [];
for (let i = 0; i < steps.length; i++) {
  top -= steps[i]; risen += steps[i];
  tiers.push({ x, w: widths[i], top, n: i });
  x += widths[i];
}
// the antechamber tier, then the arena tier: the last step makes the total rise exact
const rest = RISE - risen;
const keepTop = top - rest;
const ante = tiers[tiers.length - 1];
// the roof: arena 390 wide, the gate 410 in, and a short walk past it to the roof's edge
const A = x + 50;                      // arena start
const roof = { x: A - 50, w: 680, top: keepTop };
solids.push(...tiers.map(t => [t.x, t.top, t.w, "plateau"]));
solids.push([roof.x, roof.top, roof.w, "plateau"]);
// the Drop: off the roof's edge and down the outer wall, 600 px, past three ledges with one foe
// each, to the foot, where the last beast waits and the way out is
const DROP = 600, LEDGE = 150;
const ledges = [];
let lx = roof.x + roof.w;
for (let i = 1; i <= 3; i++) {
  ledges.push({ x: lx, w: 220, top: keepTop + LEDGE * i });
  lx += 220;
}
const foot = { x: lx, w: 560, top: keepTop + DROP };
solids.push(...ledges.map(l => [l.x, l.top, l.w, "plateau"]));
solids.push([foot.x, foot.top, foot.w, "plateau"]);
const gateAt = A + 410;
solids.push([gateAt, roof.top - 200, 20, "gate"]);
const gateIdx = solids.length - 1;
// who stands where: one of eight small garrisons on each tier after the first, in turn (hounds and
// repeaters are the beast and the thrower run harder: see "hound" and "repeater" in sim.gd). A
// hookman keeps to the left of its tier, over the step she climbs. The hall holds the Gate Warden
// alone, the yard the two lieutenants, and the antechamber, the last tier, a bulwark and a hound.
const hound = f => ({ kind: "beast", spec: "hound", f }), rep = () => ({ kind: "thrower", spec: "repeater", end: true });
const k = (kind, f) => ({ kind, f });
const garrisons = [
  [hound(0.55)],
  [k("pike", 0.45), rep()],
  [k("hookman", 0.3), hound(0.8)],
  [k("bulwark", 0.5)],
  [k("pike", 0.3), k("dropper", 0.7)],
  [hound(0.35), k("bulwark", 0.7)],
  [k("scrambler", 0.3), k("scrambler", 0.65)],
  [k("hookman", 0.2), k("pike", 0.65)],
];
let n = 0;
tiers.forEach((t, i) => {
  if (i === 0) return;
  const set = i === tiers.length - 1 ? [k("bulwark", 0.45), hound(0.8)]
    : i === HALL ? [k("warden", 0.6)]
    : i === YARD ? [k("lieutenant", 0.35), k("lieutenant", 0.75)]
    : i === COUNCIL ? []
    : garrisons[n++ % garrisons.length];
  for (const g of set) {
    const d = { kind: g.kind, x: g.end ? t.x + t.w - 30 : t.x + Math.round(t.w * g.f) };
    if (g.spec) d.spec = g.spec;
    if (g.kind === "thrower") d.facing = -1;
    foes.push(d);
  }
});
foes.push({ kind: "bearer", x: A + 260 });
// the Drop's ledges: foes she meets from above, all of them asleep until the red is hers
[["pike", undefined], ["beast", "hound"], ["bulwark", undefined]].forEach(([kind, spec], i) => {
  const d = { kind, x: ledges[i].x + 130, wakes: "red" };
  if (spec) d.spec = spec;
  foes.push(d);
});
foes.push({ kind: "beast", x: foot.x + 260, wakes: "red" });
// a lantern every second tier, on its left edge; one on the antechamber and one past the gate
tiers.forEach((t, i) => { if (i % 2 === 1 && i < tiers.length - 1) lanterns.push(t.x + 34); });
lanterns.push(ante.x + 40);            // the last before the boss
const front = lanterns.length - 1;
lanterns.push(gateAt + 60);            // after
const after = lanterns.length - 1;
const exit = foot.x + foot.w - 40;
const out = {
  note: "The Red Kingdom as a climb: a road, then a rising ridge of tiers to the Keep's roof. Written by docs/studio/tools/gen-red-climb.js; edit that, not this. Same conventions as level.json. Raised ground (kind plateau) makes the tiers.",
  name: "THE RED KINGDOM", tall: true, width: foot.x + foot.w, ground: G, top: keepTop - 190, light: -1,
  solids, platforms: [], pits: [[2120, 2170]], lanterns, foes,
  herder: [330, exit - 30],
  // the return rooms the slash opens (none is needed to finish): the armorer's shed on the siege
  // terrace (orange's cold brazier, vermilion's oath cairn) and magenta's playbill in the council
  // tower, the quiet tier where no foe stands
  // (the kennel and the gate keep their places, 0 and 1, in the list)
  seals: [{ id: "kennel", x: 1300, solid: -1 }, { id: "gate", x: gateAt, solid: gateIdx }, { id: "shed", x: 2470, solid: -1 },
    { id: "playbill", x: tiers[COUNCIL].x + Math.round(tiers[COUNCIL].w * 0.6), solid: -1 }],
  drop: [roof.x + roof.w, foot.x],
  arena: [A, A + 390], exit,
  hall: [tiers[HALL].x, tiers[HALL].x + tiers[HALL].w],
  beats: { trench: 2, siege: 3, tower: 5, front, after },
};
fs.writeFileSync(path.join(root, "godot/red.json"), JSON.stringify(out, null, 1).replace(/\n\s+(?=[\d\[\]\{"-])/g, " "));
console.log("drop", ledges.map(l => l.top), foot.top, "tiers", tiers.length, "rise", RISE, "keepTop", keepTop, "width", out.width, "lanterns", lanterns.length, "foes", foes.length, "arena", out.arena, "exit", exit);
