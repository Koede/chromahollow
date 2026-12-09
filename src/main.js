// Input, drawing and the fixed 60 fps loop. Everything is grayscale on purpose.
(function () {
  const { T, WORLD, create, step, phase } = Sim;
  const canvas = document.getElementById('game');
  const ctx = canvas.getContext('2d');

  const KEYS = {
    KeyA: 'left', ArrowLeft: 'left', KeyD: 'right', ArrowRight: 'right',
    Space: 'jump', KeyW: 'jump', ArrowUp: 'jump',
    KeyJ: 'light', KeyK: 'heavy', KeyL: 'parry', ShiftLeft: 'dodge', ShiftRight: 'dodge',
  };
  const held = {};
  let pressed = {};
  let game = create();
  let freeze = 0, flash = 0, sparks = [], scarf = [];

  addEventListener('keydown', (e) => {
    if (e.code === 'KeyR') { game = create(); sparks = []; scarf = []; return; }
    const action = KEYS[e.code];
    if (!action) return;
    e.preventDefault();
    if (!e.repeat) pressed[action] = true;
    held[action] = true;
  });
  addEventListener('keyup', (e) => { if (KEYS[e.code]) held[KEYS[e.code]] = false; });
  addEventListener('blur', () => { for (const k in held) held[k] = false; });

  function tick() {
    if (freeze > 0) { freeze -= 1; return; } // presses stay buffered through hitstop
    step(game, { ...held, ...pressed });
    pressed = {};
    for (const e of game.events) {
      freeze = e.type === 'parry' ? 9 : e.type === 'hurt' ? 7 : e.heavy ? 6 : 3;
      if (e.type === 'parry') flash = 8;
      for (let i = 0; i < (e.type === 'parry' ? 18 : 8); i++) {
        const a = Math.random() * Math.PI * 2, v = 2 + Math.random() * 5;
        sparks.push({ x: e.x, y: e.y, vx: Math.cos(a) * v, vy: Math.sin(a) * v, life: 18 });
      }
    }
    sparks = sparks.filter((s) => (s.x += s.vx, s.y += s.vy, --s.life > 0));
    const p = game.iris;
    scarf.unshift({ x: p.x - p.facing * 6, y: p.y - 40 + Math.sin(game.frame / 8) * 2 });
    scarf.length = Math.min(scarf.length, p.state === 'dodge' ? 18 : 11);
  }

  function box(x, y, w, h, color) { ctx.fillStyle = color; ctx.fillRect(x, y, w, h); }

  function line(x1, y1, x2, y2, color, width) {
    ctx.strokeStyle = color; ctx.lineWidth = width; ctx.lineCap = 'round';
    ctx.beginPath(); ctx.moveTo(x1, y1); ctx.lineTo(x2, y2); ctx.stroke();
  }

  function backdrop() {
    box(0, 0, WORLD.width, WORLD.height, '#b9b9b9');
    for (let i = 0; i < 9; i++) {
      const x = i * 115 - 20, h = 110 + ((i * 67) % 130);
      box(x, WORLD.ground - h, 80, h, '#9c9c9c');
      ctx.fillStyle = '#9c9c9c';
      ctx.beginPath();
      ctx.moveTo(x - 8, WORLD.ground - h); ctx.lineTo(x + 40, WORLD.ground - h - 38);
      ctx.lineTo(x + 88, WORLD.ground - h); ctx.fill();
    }
    box(0, WORLD.ground, WORLD.width, WORLD.height - WORLD.ground, '#3a3a3a');
    for (const f of WORLD.platforms) box(f.x, f.y, f.w, 10, '#4a4a4a');
  }

  // Blade as an angle from straight ahead; negative is raised.
  function weaponAngle(p) {
    const ph = phase(p);
    if (p.state === 'heavy') return ph === 'windup' ? -2.1 : ph === 'active' ? 0.2 : 0.7;
    if (p.state === 'light') {
      const up = p.combo === 1;
      return ph === 'windup' ? (up ? 1.0 : -1.2) : (up ? -0.9 : 0.8);
    }
    return 1.0;
  }

  function drawIris() {
    const p = game.iris, f = p.facing;
    ctx.globalAlpha = p.state === 'dodge' ? 0.55 : p.safe > 12 && game.frame % 6 < 3 ? 0.4 : 1;

    ctx.strokeStyle = '#6d6d6d'; ctx.lineWidth = 7; ctx.lineJoin = 'round';
    ctx.beginPath();
    scarf.forEach((s, i) => (i ? ctx.lineTo(s.x - f * i * 2, s.y) : ctx.moveTo(s.x, s.y)));
    ctx.stroke();

    const low = p.state === 'dodge' ? 18 : 0;
    const x = p.x, y = p.y;
    ctx.fillStyle = '#2b2b2b';
    ctx.beginPath(); // cloak
    ctx.moveTo(x - 15, y - 8); ctx.lineTo(x, y - 46 + low); ctx.lineTo(x + 15, y - 8); ctx.fill();
    line(x - 5, y - 10, x - 6, y - 1, '#222', 5);
    line(x + 5, y - 10, x + 6, y - 1, '#222', 5);
    ctx.beginPath(); ctx.arc(x, y - 48 + low, 13, 0, Math.PI * 2); ctx.fill(); // hood

    // The eye is the stance readout.
    const eye = p.state === 'parry' ? '#ffffff' : p.weapon === 'axe' ? '#000000' : '#a8a8a8';
    ctx.fillStyle = eye; ctx.strokeStyle = '#eee'; ctx.lineWidth = 1.5;
    ctx.beginPath(); ctx.arc(x + f * 6, y - 48 + low, 3.5, 0, Math.PI * 2); ctx.fill(); ctx.stroke();

    // Whatever is not in hand rides on her back.
    if (p.weapon === 'sword') axe(x - f * 8, y - 26, -Math.PI / 2 - f * 0.6, 34);

    if (p.state === 'parry') {
      const live = p.t <= T.parry.active;
      ctx.fillStyle = live ? '#ffffff' : '#cfcfcf';
      ctx.strokeStyle = '#333'; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.arc(x + f * 20, y - 32, live ? 16 : 12, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
    } else if (p.state !== 'dodge') {
      const a = weaponAngle(p), angle = f > 0 ? a : Math.PI - a;
      const hx = x + f * 10, hy = y - 28;
      if (p.state === 'heavy' && p.t < p.swap) axe(x - f * 8, y - 44, -Math.PI / 2 - f * 0.9, 40);
      else if (p.weapon === 'axe') axe(hx, hy, angle, 54);
      else line(hx, hy, hx + Math.cos(angle) * 38, hy + Math.sin(angle) * 38, '#7c7c7c', 5);
      if (phase(p) === 'active') swing(hx, hy, f, p.state === 'heavy' ? T.heavy.reach : T.light[p.combo].reach);
    }
    ctx.globalAlpha = 1;
  }

  function axe(x, y, angle, len) {
    const ex = x + Math.cos(angle) * len, ey = y + Math.sin(angle) * len;
    line(x, y, ex, ey, '#050505', 5);
    ctx.fillStyle = '#050505';
    ctx.beginPath(); ctx.arc(ex, ey, len * 0.24, angle - 1.9, angle + 1.9); ctx.fill();
  }

  function swing(x, y, f, reach) {
    ctx.strokeStyle = 'rgba(255,255,255,0.75)'; ctx.lineWidth = 6;
    ctx.beginPath();
    ctx.arc(x, y, reach - 14, f > 0 ? -1 : Math.PI - 1, f > 0 ? 1 : Math.PI + 1);
    ctx.stroke();
  }

  function drawSable() {
    const s = game.sable, f = s.facing, x = s.x, y = s.y, c = T.sable;
    const tilt = s.state === 'stagger' ? -f * 8 : 0;
    box(x - 14 + tilt, y - 56, 28, 42, s.flash ? '#fff' : '#4d4d4d');
    line(x - 7, y - 14, x - 9, y - 1, '#333', 6);
    line(x + 7, y - 14, x + 9, y - 1, '#333', 6);
    ctx.fillStyle = s.flash ? '#fff' : '#5c5c5c';
    ctx.beginPath(); ctx.arc(x + tilt, y - 68, 13, 0, Math.PI * 2); ctx.fill();

    let a = 0.9;
    if (s.state === 'windup') a = -1.1 - Math.min(1, s.t / (c.windup * 0.7)) * 0.9; // slow, readable overhead
    if (s.state === 'strike') a = 0.35;
    if (s.state === 'stagger') a = -2.6;
    axe(x + f * 8, y - 44, f > 0 ? a : Math.PI - a, 66);
    if (s.state === 'strike') swing(x + f * 8, y - 40, f, c.reach);

    // Last moment before the blow: a white glint on the blade.
    if (s.state === 'windup' && s.t > c.windup - 12) {
      const gx = x - f * 18, gy = y - 104;
      line(gx - 9, gy, gx + 9, gy, '#fff', 3);
      line(gx, gy - 9, gx, gy + 9, '#fff', 3);
    }
    ctx.fillStyle = '#222'; ctx.textAlign = 'center'; ctx.font = '13px Georgia';
    ctx.fillText('Sable', x, y + 20 > WORLD.ground ? y + 20 : y);
  }

  function draw() {
    backdrop();
    drawSable();
    drawIris();
    for (const s of sparks) line(s.x, s.y, s.x - s.vx * 2, s.y - s.vy * 2, '#fff', 2);
    if (flash > 0) { box(0, 0, WORLD.width, WORLD.height, `rgba(255,255,255,${flash / 24})`); flash -= 1; }
    const s = game.stats;
    ctx.textAlign = 'left'; ctx.fillStyle = '#111'; ctx.font = '18px Georgia';
    ctx.fillText(`Parries ${s.parries}    Hits landed ${s.landed}    Hits taken ${s.taken}`, 20, 32);
    ctx.font = '14px Georgia'; ctx.fillStyle = '#ddd';
    ctx.fillText('A/D move   Space jump (twice)   J gray   K black axe   L white parry   Shift dodge   R reset', 20, WORLD.height - 24);
  }

  let last = performance.now(), owed = 0;
  function loop(now) {
    owed = Math.min(owed + (now - last), 100);
    last = now;
    while (owed >= 1000 / 60) { tick(); owed -= 1000 / 60; }
    draw();
    requestAnimationFrame(loop);
  }
  requestAnimationFrame(loop);
})();
