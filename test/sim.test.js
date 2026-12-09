const test = require('node:test');
const assert = require('node:assert');
const { T, WORLD, create, step, enter } = require('../src/sim.js');

const run = (g, n, input = {}) => { for (let i = 0; i < n; i++) step(g, input); return g; };

// Sable one frame from striking, Iris in range and facing them.
function aboutToBeHit() {
  const g = create();
  g.iris.x = 600; g.sable.x = 680; g.iris.facing = 1; g.sable.facing = -1;
  enter(g.sable, 'windup'); g.sable.t = T.sable.windup - 1;
  return g;
}

test('a timed parry deflects, staggers Sable and frees Iris at once', () => {
  const g = aboutToBeHit();
  step(g, { parry: true });
  step(g, {});
  assert.deepStrictEqual([g.stats.parries, g.stats.taken], [1, 0]);
  assert.strictEqual(g.sable.state, 'stagger');
  assert.strictEqual(g.iris.state, 'free');
});

test('parrying too early gets hit', () => {
  const g = aboutToBeHit();
  g.sable.t = T.sable.windup - T.parry.active - 5;
  step(g, { parry: true });
  run(g, 25);
  assert.deepStrictEqual([g.stats.parries, g.stats.taken], [0, 1]);
});

test('parrying with your back turned gets hit', () => {
  const g = aboutToBeHit();
  g.iris.facing = -1;
  step(g, { parry: true });
  run(g, 3);
  assert.strictEqual(g.stats.taken, 1);
});

test('a dodge passes through the strike', () => {
  const g = aboutToBeHit();
  g.sable.t = T.sable.windup - 4;
  step(g, { dodge: true });
  run(g, 10);
  assert.strictEqual(g.stats.taken, 0);
});

test('light presses chain into a three-hit combo', () => {
  const g = create();
  const seen = new Set();
  for (let i = 0; i < 70; i++) {
    step(g, { light: i % 6 === 0 });
    if (g.iris.state === 'light') seen.add(g.iris.combo);
  }
  assert.deepStrictEqual([...seen], [0, 1, 2]);
});

test('dodge cancels a light swing but not the heavy windup', () => {
  const a = create();
  step(a, { light: true });
  step(a, { dodge: true });
  assert.strictEqual(a.iris.state, 'dodge');
  const b = create();
  step(b, { heavy: true });
  step(b, { dodge: true });
  assert.strictEqual(b.iris.state, 'heavy');
});

test('drawing the axe costs extra frames only the first time', () => {
  const g = create();
  step(g, { heavy: true });
  assert.strictEqual(g.iris.swap, T.heavy.swap);
  run(g, 80);
  step(g, { heavy: true });
  assert.strictEqual(g.iris.swap, 0);
});

test('double jump allows exactly two jumps', () => {
  const g = create();
  g.iris.x = 330; // open sky, no platform overhead
  step(g, { jump: true });
  run(g, 8);
  step(g, { jump: true });
  assert.strictEqual(g.iris.jumps, 0);
  const vy = g.iris.vy;
  step(g, { jump: true });
  assert.ok(g.iris.vy > vy);
  run(g, 120);
  assert.strictEqual(g.iris.y, WORLD.ground);
});
