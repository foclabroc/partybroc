// Duel de dessin : paires tirées (tout le monde dessine), noms cachés, traits par côté,
// devinettes, gagnant du duel, podium.   PB_FAST=1 node test/duel.test.js
process.env.PB_FAST = '1';
delete process.env.PB_DB_URL; // mots de secours, sans base
const assert = (await import('node:assert/strict')).default;
const { DuelGame } = await import('../src/games/duel.js');
const { gameById } = await import('../src/games/index.js');

let ok = 0;
const step = (s) => { ok++; console.log('  ✔', s); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const until = async (f, ms = 4000) => { const t = Date.now(); while (!f()) { if (Date.now() - t > ms) throw new Error('délai dépassé'); await sleep(5); } };

function room(n) {
  const players = new Map();
  for (let i = 0; i < n; i++) players.set('p' + i, { pid: 'p' + i, connected: true, name: 'J' + i });
  return { players, hostPid: 'p0', used: {} };
}

try {
  {
    assert.ok(gameById('duel')?.ready, 'au catalogue');
    for (const n of [3, 4, 5, 8, 9]) {
      const g = await DuelGame.create(room(n), {}, { changed() {}, finished() {}, emit() {}, sendTo() {} });
      assert.equal(g.pairs.length, Math.ceil(n / 2));
      const all = new Set(g.pairs.flat());
      assert.equal(all.size, n, `tout le monde dessine (${n} joueurs)`);
      for (const [a, b] of g.pairs) assert.notEqual(a, b);
      for (const [a, b] of g.words) assert.notEqual(a, b, 'deux mots différents');
    }
    step('Paires : tout le monde dessine une fois, impair = un joueur déjà passé, deux mots différents');
  }
  {
    const r = room(5);
    const sent = [];
    let finished = null;
    const g = await DuelGame.create(r, { temps: '45 s' }, {
      changed() {}, finished(res) { finished = res; },
      emit(m, except) { sent.push({ to: 'all', except, m }); },
      sendTo(to, m) { sent.push({ to, m }); },
    });
    g.start();
    await until(() => g.phase === 'ready');
    const [d0, d1] = g.drawers;
    const ps = g.publicState();
    assert.equal(ps.drawers, undefined, 'noms cachés');
    assert.equal(ps.words, undefined, 'mots cachés');
    assert.equal(g.playerState(d0).side, 0);
    assert.equal(g.playerState(d1).side, 1);
    assert.equal(g.playerState(d0).word, g.words[0][0]);
    const guesser = [...r.players.keys()].find((p) => !g.drawers.includes(p));
    assert.equal(g.playerState(guesser).word, null);
    await until(() => g.phase === 'draw');
    assert.equal(g.duration, 4500, '45 s (÷10)');
    const draw = g.publicState();
    assert.equal(draw.drawers, undefined);
    assert.deepEqual(draw.found, [[], []]);
    step('Noms et mots cachés : chaque dessinateur ne voit que son mot');

    g.onMessage({ pid: d1 }, { t: 'drw_stroke', s: 1, c: 3, w: 14, p: [10, 10, 500, 500] });
    const st = sent.find((x) => x.m.t === 'draw' && x.m.op === 'pts');
    assert.equal(st.m.b, 1, 'trait du côté droit');
    assert.equal(st.except, d1, 'pas renvoyé au dessinateur');
    g.onMessage({ pid: guesser }, { t: 'drw_stroke', s: 2, p: [1, 1, 2, 2] });
    assert.equal(g.strokes[0].length + g.strokes[1].length, 1, 'un devineur ne dessine pas');
    step('Traits : chacun son côté, relayés aux autres');

    g.onMessage({ pid: d0 }, { t: 'duel_guess', b: 1, text: g.words[0][1] });
    assert.equal(g.found[1].size, 0, 'un dessinateur ne devine pas');
    const others = [...r.players.keys()].filter((p) => !g.drawers.includes(p));
    g.onMessage({ pid: others[0] }, { t: 'duel_guess', b: 0, text: 'zzzz' });
    assert.ok(sent.some((x) => x.to === others[0] && x.m.t === 'duel_miss'));
    g.onMessage({ pid: others[0] }, { t: 'duel_guess', b: 0, text: g.words[0][0].toUpperCase() });
    g.onMessage({ pid: others[1] }, { t: 'duel_guess', b: 0, text: g.words[0][0] });
    g.onMessage({ pid: others[2] }, { t: 'duel_guess', b: 1, text: g.words[0][1] });
    assert.deepEqual(g.publicState().found.map((x) => x.length), [2, 1]);
    assert.deepEqual(g.playerState(others[0]).found, [true, false]);
    assert.equal(g.playerState(others[0]).foundWords[0], g.words[0][0]);
    g.onMessage({ pid: 'p0' }, { t: 'game_skip' }); // l'hôte termine le duel
    assert.equal(g.phase, 'reveal');
    const rv = g.publicState();
    assert.deepEqual(rv.drawers, [d0, d1], 'noms dévoilés');
    assert.equal(rv.winner, 0, 'le plus deviné gagne');
    assert.ok(g.scores.get(d0) >= 300);
    step('Devinettes, gagnant du duel au nombre de joueurs qui ont trouvé, noms à la révélation');

    // tout trouvé des deux côtés : révélation tout de suite
    await until(() => g.phase === 'draw' && g.index === 1);
    const g1 = [...r.players.keys()].filter((p) => !g.drawers.includes(p));
    for (const p of g1) for (const b of [0, 1]) g.onMessage({ pid: p }, { t: 'duel_guess', b, text: g.words[1][b] });
    await until(() => g.phase === 'reveal');
    assert.notEqual(g.publicState().winner, undefined);
    await until(() => g.phase === 'podium', 20000);
    assert.equal(g.publicState().history.length, 3);
    g.onMessage({ pid: 'p0' }, { t: 'game_skip' });
    assert.ok(finished, 'retour au salon');
    step('Tous trouvés = révélation directe ; 3 duels pour 5 joueurs ; podium');
  }
  console.log(`\n${ok} étapes OK`);
} catch (e) {
  console.error('ÉCHEC', e);
  process.exitCode = 1;
}
setTimeout(() => process.exit(), 50);
