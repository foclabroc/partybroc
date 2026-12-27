// D'un seul trait : 16 figures possibles et lisibles, tracés vérifiés, points, figures jamais vues d'abord (sans base).
//   PB_FAST=1 node test/trait.test.js
process.env.PB_FAST = '1';
const assert = (await import('node:assert/strict')).default;
const { TraitGame, FIGURES, TRT, checkPath, solve } = await import('../src/games/trait.js');
const { gameById } = await import('../src/games/index.js');

let ok = 0;
const step = (s) => { ok++; console.log('  ✔', s); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const until = async (f, ms = 9000) => { const t = Date.now(); while (!f()) { if (Date.now() - t > ms) throw new Error('délai dépassé'); await sleep(5); } };
const room = (n, used = {}) => ({ players: new Map(Array.from({ length: n }, (_, i) => ['p' + i, { pid: 'p' + i, connected: true, name: 'J' + i }])), hostPid: 'p0', used });
const dist = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);

try {
  assert.ok(gameById('trait')?.ready, 'au catalogue');
  assert.equal(FIGURES.length, 16);
  assert.equal(new Set(FIGURES.map((f) => f.id)).size, 16);
  for (const f of FIGURES) {
    assert.equal(new Set(f.e.map(([a, b]) => [a, b].sort().join())).size, f.e.length, `${f.name} : trait en double`);
    assert.equal(checkPath(f, solve(f)), f.e.length, `${f.name} : pas de solution`);
    for (const [i, a] of f.p.entries()) {
      assert.ok(a.every((v) => v >= 6 && v <= 97), `${f.name} : point ${i} hors du cadre`);
      for (const b of f.p.slice(i + 1)) assert.ok(dist(a, b) >= 20, `${f.name} : points trop proches`);
      // Aucun trait ne passe sur un point qui n'est pas au bout
      for (const [x, y] of f.e) if (x !== i && y !== i) {
        const [p, q] = [f.p[x], f.p[y]];
        const t = Math.max(0, Math.min(1, ((a[0] - p[0]) * (q[0] - p[0]) + (a[1] - p[1]) * (q[1] - p[1])) / dist(p, q) ** 2));
        assert.ok(dist(a, [p[0] + t * (q[0] - p[0]), p[1] + t * (q[1] - p[1])]) >= 7, `${f.name} : trait ${x}-${y} trop près du point ${i}`);
      }
    }
  }
  step('16 figures : toutes possibles d’un seul trait, points bien écartés');

  const m = FIGURES.find((f) => f.id === 'maison');
  assert.equal(checkPath(m, [0, 1, 2]), 2);
  for (const bad of [[0, 1, 0], [0, 4], [0, 9], [0, 1.5], 'x', null, Array(50).fill(0), [0, 0]]) assert.equal(checkPath(m, bad), -1, JSON.stringify(bad));
  assert.equal(checkPath(m, []), 0);
  step('tracés faux refusés (trait inventé, repris deux fois, n’importe quoi)');

  let finished = null;
  const r = room(3);
  const g = await TraitGame.create(r, { rounds: 5 }, { changed() {}, finished(x) { finished = x; } });
  const say = (pid, path, idx = g.index) => g.onMessage({ pid }, { t: 'trt_path', r: idx, path });
  g.start();
  await until(() => g.phase === 'ask');
  assert.equal(g.duration, 6000, '60 s (÷10)');
  const s = solve(g.round);
  assert.equal(g.publicState().solution, undefined, 'solution cachée');
  say('p0', s.slice(0, 4));
  say('p0', s.slice(0, 2));
  assert.equal(g.publicState().prog.p0, 3, 'on garde la meilleure avancée');
  assert.deepEqual(g.playerState('p0').path, s.slice(0, 2), 'le téléphone retrouve son tracé');
  assert.equal(g.publicState().answered.length, 0);
  say('p1', s);
  say('p1', s.slice(0, 2));
  assert.deepEqual(g.publicState().answered, ['p1']);
  assert.equal(g.publicState().prog.p1, s.length - 1, 'fini reste fini');
  assert.ok(!JSON.stringify(g.publicState()).includes(JSON.stringify(s)), 'le tracé d’un joueur n’est pas montré');
  g.onMessage({ pid: 'p0' }, { t: 'game_skip' });
  assert.equal(g.phase, 'reveal');
  assert.equal(checkPath(g.round, g.publicState().solution), g.round.e.length);
  assert.ok(g.gains.get('p1') >= 900 && g.gains.get('p1') <= 1000);
  assert.equal(g.gains.get('p0'), Math.round((200 * 3) / g.round.e.length / 10) * 10);
  assert.equal(g.gains.get('p2') ?? 0, 0);
  step('avancée, points, solution seulement à la fin');

  for (let i = 1; i < 5; i++) {
    await until(() => g.phase === 'ask' && g.index === i);
    const t = Date.now();
    for (const p of ['p0', 'p1', 'p2']) say(p, solve(g.round));
    await until(() => g.phase === 'reveal');
    assert.ok(Date.now() - t < 2000, 'tout le monde a fini : on n’attend pas');
  }
  await until(() => finished);
  assert.equal(finished.length, 3);
  step('partie entière jusqu’au retour au salon');

  const used = { trait: new Set() };
  const a = await TraitGame.create(room(1, used), { rounds: 8 }, {});
  const b = await TraitGame.create(room(1, used), { rounds: 8 }, {});
  assert.equal(new Set([...a.figures, ...b.figures].map((f) => f.id)).size, 16, '2 parties de 8 : 16 figures différentes');
  for (const x of TRT.rounds) assert.equal((await TraitGame.create(room(1, used), { rounds: x }, {})).figures.length, x);
  step('jamais vues d’abord : deux parties de suite sans figure répétée');
  console.log(`D'un seul trait : ${ok} étapes OK`);
  process.exit(0);
} catch (e) { console.error(e); process.exit(1); }
