// Game rules only: no DOM, no drawing. Runs in the browser and under node.
// All timings are in frames at 60 fps.
(function (root) {
  const T = {
    runSpeed: 4.6, gravity: 0.62, jumpVel: -11.8, doubleJumpVel: -10.4, maxFall: 13,
    light: [
      { startup: 4, active: 4, recovery: 11, reach: 62, damage: 1 },
      { startup: 4, active: 4, recovery: 11, reach: 62, damage: 1 },
      { startup: 7, active: 5, recovery: 18, reach: 76, damage: 2 },
    ],
    heavy: { swap: 12, startup: 16, active: 6, recovery: 24, reach: 96, damage: 5 },
    parry: { active: 10, recovery: 18 },
    dodge: { frames: 18, speed: 8.4, safeFrom: 2, safeTo: 14, cooldown: 12 },
    sable: { speed: 2.1, windup: 48, active: 6, recovery: 40, stagger: 55, reach: 104, range: 90, rest: 30 },
    hurtFrames: 24, safeAfterHurt: 40,
  };

  const WORLD = {
    width: 960, height: 540, ground: 460,
    platforms: [{ x: 90, y: 340, w: 190 }, { x: 680, y: 340, w: 190 }, { x: 385, y: 235, w: 190 }],
  };

  function create() {
    return {
      frame: 0,
      events: [],
      stats: { parries: 0, taken: 0, landed: 0 },
      iris: {
        x: 260, y: WORLD.ground, vx: 0, vy: 0, facing: 1, onGround: true, jumps: 2,
        state: 'free', t: 0, combo: 0, queued: false, weapon: 'sword', swap: 0,
        dodgeCooldown: 0, safe: 0, hitDone: false,
      },
      sable: { x: 700, y: WORLD.ground, facing: -1, state: 'approach', t: 0, hitDone: false, flash: 0 },
    };
  }

  function enter(a, state) { a.state = state; a.t = 0; a.hitDone = false; }

  function attackSpec(p) {
    if (p.state === 'light') return T.light[p.combo];
    if (p.state === 'heavy') return T.heavy;
    return null;
  }

  // 'windup' | 'active' | 'recovery' | null
  function phase(p) {
    const s = attackSpec(p);
    if (!s) return null;
    const lead = s.startup + (p.state === 'heavy' ? p.swap : 0);
    if (p.t < lead) return 'windup';
    return p.t < lead + s.active ? 'active' : 'recovery';
  }

  function startLight(p, index) {
    p.weapon = 'sword';
    enter(p, 'light');
    p.combo = index;
    p.queued = false;
  }

  function startHeavy(p) {
    // Reaching back for the axe costs extra frames when the sword is out.
    p.swap = p.weapon === 'axe' ? 0 : T.heavy.swap;
    p.weapon = 'axe';
    enter(p, 'heavy');
  }

  // held: left, right. pressed (this frame only): jump, light, heavy, parry, dodge.
  function control(p, input) {
    const dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    const ph = phase(p);
    // A dash cancels any light swing, but the heavy only once it has landed or missed.
    const canDodge = p.dodgeCooldown === 0 &&
      (p.state === 'free' || p.state === 'light' || (p.state === 'heavy' && ph === 'recovery'));

    if (input.dodge && canDodge) {
      if (dir) p.facing = dir;
      enter(p, 'dodge');
      return;
    }
    if (p.state === 'light' && input.light && p.combo < 2) p.queued = true;
    if (p.state === 'light' && ph === 'recovery') {
      if (p.queued) { if (dir) p.facing = dir; startLight(p, p.combo + 1); return; }
      if (input.heavy) { startHeavy(p); return; }
    }
    if (p.state !== 'free') return;

    if (dir) p.facing = dir;
    p.vx = dir * T.runSpeed;
    if (input.jump && p.jumps > 0) {
      p.vy = p.onGround ? T.jumpVel : T.doubleJumpVel;
      p.jumps -= 1;
      p.onGround = false;
    }
    if (input.parry) enter(p, 'parry');
    else if (input.heavy) startHeavy(p);
    else if (input.light) startLight(p, 0);
  }

  function advance(p) {
    if (p.state === 'free') return;
    p.t += 1;
    if (p.state === 'light' || p.state === 'heavy') {
      const s = attackSpec(p);
      const lead = s.startup + (p.state === 'heavy' ? p.swap : 0);
      if (p.t >= lead + s.active + s.recovery) enter(p, 'free');
    } else if (p.state === 'parry') {
      if (p.t >= T.parry.active + T.parry.recovery) enter(p, 'free');
    } else if (p.state === 'dodge') {
      if (p.t >= T.dodge.frames) { enter(p, 'free'); p.dodgeCooldown = T.dodge.cooldown; }
    } else if (p.state === 'hurt') {
      if (p.t >= T.hurtFrames) enter(p, 'free');
    }
  }

  function physics(p) {
    if (p.state === 'dodge') p.vx = p.facing * T.dodge.speed;
    else if (p.state === 'hurt') p.vx *= 0.88;
    else if (p.state !== 'free') p.vx *= p.onGround ? 0.7 : 0.95;

    const before = p.y;
    p.vy = Math.min(p.vy + T.gravity, T.maxFall);
    p.x = Math.max(20, Math.min(WORLD.width - 20, p.x + p.vx));
    p.y += p.vy;

    let floor = WORLD.ground;
    for (const f of WORLD.platforms) {
      // One-way: only catches feet that were above it last frame.
      if (p.x >= f.x && p.x <= f.x + f.w && before <= f.y && f.y < floor) floor = f.y;
    }
    if (p.y >= floor) {
      p.y = floor; p.vy = 0; p.onGround = true; p.jumps = 2;
    } else {
      if (p.onGround) p.jumps = 1; // walked off a ledge
      p.onGround = false;
    }
  }

  function inReach(from, to, reach) {
    const dx = (to.x - from.x) * from.facing;
    return dx > -20 && dx < reach && Math.abs(to.y - from.y) < 70;
  }

  function irisHits(g) {
    const p = g.iris, s = g.sable;
    if (phase(p) !== 'active' || p.hitDone || !inReach(p, s, attackSpec(p).reach)) return;
    p.hitDone = true;
    s.flash = 8;
    g.stats.landed += 1;
    g.events.push({ type: 'hit', heavy: p.state === 'heavy', x: s.x, y: s.y - 50 });
    if (p.state === 'heavy' && s.state !== 'stagger') enter(s, 'stagger');
  }

  function sableThink(g) {
    const s = g.sable, p = g.iris, c = T.sable;
    if (s.flash > 0) s.flash -= 1;
    s.t += 1;
    const dx = p.x - s.x;

    if (s.state === 'approach') {
      s.facing = dx >= 0 ? 1 : -1;
      if (Math.abs(dx) > c.range) s.x += s.facing * c.speed;
      else if (s.t > c.rest && Math.abs(p.y - s.y) < 70) enter(s, 'windup');
    } else if (s.state === 'windup') {
      if (s.t >= c.windup) enter(s, 'strike');
    } else if (s.state === 'strike') {
      if (!s.hitDone && inReach(s, p, c.reach)) resolveStrike(g);
      if (s.state === 'strike' && s.t >= c.active) enter(s, 'recover');
    } else if (s.state === 'recover') {
      if (s.t >= c.recovery) enter(s, 'approach');
    } else if (s.state === 'stagger') {
      if (s.t >= c.stagger) enter(s, 'approach');
    }
  }

  function resolveStrike(g) {
    const s = g.sable, p = g.iris;
    const dodging = p.state === 'dodge' && p.t >= T.dodge.safeFrom && p.t <= T.dodge.safeTo;
    if (dodging || p.safe > 0) return;

    const facingIt = (s.x - p.x) * p.facing >= 0;
    if (p.state === 'parry' && p.t <= T.parry.active && facingIt) {
      s.hitDone = true;
      g.stats.parries += 1;
      g.events.push({ type: 'parry', x: (p.x + s.x) / 2, y: p.y - 50 });
      enter(s, 'stagger');
      enter(p, 'free'); // the free combo window
      p.safe = 12;
      return;
    }
    s.hitDone = true;
    g.stats.taken += 1;
    g.events.push({ type: 'hurt', x: p.x, y: p.y - 40 });
    enter(p, 'hurt');
    p.vx = s.facing * 7;
    p.vy = -5;
    p.safe = T.safeAfterHurt;
  }

  function step(g, input) {
    const p = g.iris;
    g.frame += 1;
    g.events = [];
    if (p.dodgeCooldown > 0) p.dodgeCooldown -= 1;
    if (p.safe > 0) p.safe -= 1;
    control(p, input);
    physics(p);
    irisHits(g);
    sableThink(g);
    advance(p);
    return g;
  }

  const api = { T, WORLD, create, step, phase, enter };
  if (typeof module !== 'undefined') module.exports = api;
  else root.Sim = api;
})(this);
