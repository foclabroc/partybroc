// Duel fatal : tournoi, animateur (l'hôte + relais), Top / Bon / Faux / Annuler, chronos, paris.   PB_FAST=1 node test/fatal.test.js
process.env.PB_FAST = '1';
const assert = (await import('node:assert/strict')).default;
const { FatalGame, FAT, spoken, roundName } = await import('../src/games/fatal.js');
const { KIDS_7_10, KIDS_11_16 } = await import('../src/games/fatal_data.js');
const { gameById } = await import('../src/games/index.js');
let ok = 0;
const step = (s) => { ok++; console.log('  ✔', s); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
function room(n) {
  const players = new Map();
  for (let i = 0; i < n; i++) players.set('p' + i, { pid: 'p' + i, connected: true, name: 'J' + i });
  return { players, hostPid: 'p0', used: {}, usedQuiz: new Set() };
}
const make = async (n, o = {}) => {
  const r = room(n); const x = {};
  const g = await FatalGame.create(r, o, { changed() {}, finished(v) { x.res = v; } });
  const say = (pid, t, m = {}) => g.onMessage(r.players.get(pid), { t, ...m });
  const an = (t, m) => say(g.anim, t, m);
  return { r, g, x, say, an, judge: (v) => an('fat_judge', { q: g.qi, ok: v }) };
};
const near = (a, b, d = 40) => assert.ok(Math.abs(a - b) <= d, `${a} ≈ ${b}`);

try {
  {
    assert.ok(gameById('fatal').ready);
    assert.ok(!spoken({ question: 'Lequel de ces pays… ?', difficulty: 1 }) && !spoken({ question: 'x ?', difficulty: 3 }) && spoken({ question: 'Qui est Peyo ?', difficulty: 1 }));
    assert.deepEqual([2, 3, 4, 5, 9].map(roundName), ['Finale', 'Demi-finale', 'Demi-finale', 'Quart de finale', 'Premier tour']);
    for (let n = 3; n <= 15; n++) {
      const { g, r } = await make(n);
      let duels = 0; const byes = {};
      g.draw();
      while (g.phase !== 'podium') {
        assert.ok(g.anim && !g.pair.includes(g.anim), 'un animateur qui ne joue pas');
        if (!g.pair.includes(r.hostPid)) assert.equal(g.anim, 'p0', 'l’hôte reprend');
        if (g.d === 0) { const b = g.rounds[g.r].bye; if (b) byes[b] = (byes[b] || 0) + 1; }
        g.toBets(); g.toDuel(); g.win(duels % 2); duels++; g.draw();
      }
      assert.equal(duels, n - 1, `${n} joueurs : ${n - 1} duels`);
      assert.ok(Object.values(byes).every((x) => x === 1), 'jamais exempté deux fois');
      assert.equal(g.ranking()[0].pid, g.champion);
      g.stop();
    }
    step('tournoi de 3 à 15 joueurs, l’hôte anime sauf quand il joue, un seul exempt par tour');
  }
  {
    const { r, g, say, an, judge } = await make(4, { chrono: '30 s' });
    g.draw();
    const [a, b] = g.pair;
    say('p1', 'fat_bonus', { pid: a }); assert.equal(g.bonus.size, 0, 'bonus : hôte seulement');
    say('p0', 'fat_bonus', { pid: a });
    const watcher = ['p0', 'p1', 'p2', 'p3'].find((x) => x !== g.anim && !g.pair.includes(x));
    an('fat_next');
    assert.deepEqual(g.t, [4000, 3000], 'bonus d’un tiers');
    say(a, 'fat_bet', { pid: a }); assert.equal(g.bets.size, 0);
    say(watcher, 'fat_bet', { pid: b });
    assert.ok(!JSON.stringify(g.publicState().bets).includes(b));
    an('fat_next');
    g.hand = 0;
    assert.equal(g.phase, 'duel'); assert.ok(!g.run && !('question' in g.publicState()), 'question cachée avant le Top');
    assert.ok(g.playerState(g.anim).answer && !g.playerState(a).answer);
    judge(true); assert.equal(g.hand, 0, 'pas de jugement avant le Top');
    say(a, 'fat_top'); assert.ok(!g.run, 'l’animateur seulement');
    an('fat_top'); assert.ok(g.publicState().question);
    assert.ok(!('answer' in g.publicState()));
    await sleep(200);
    judge(false); assert.ok(g.run && g.hand === 0, 'Faux : le chrono continue'); near(g.t[0], 3800);
    const q0 = g.qi, passed = g.question().good;
    an('fat_judge', { q: q0, ok: false, pass: true }); an('fat_judge', { q: q0, ok: false, pass: true });
    assert.ok(g.run && g.hand === 0 && g.qi === q0 + 1, 'Passe : question suivante, le chrono continue');
    assert.deepEqual(g.publicState().last, { ok: false, pass: true, text: passed });
    await sleep(100);
    const q = g.qi, good = g.question().good;
    judge(true); an('fat_judge', { q, ok: true });
    assert.ok(!g.run && g.hand === 1 && !g.shown, 'Bon : chrono arrêté, la main passe, question cachée'); near(g.t[0], 3700);
    assert.deepEqual(g.publicState().last, { ok: true, pass: false, text: good });
    await sleep(150); assert.equal(g.publicState().t[1], 3000, 'rien ne descend avant le Top');
    an('fat_undo'); assert.ok(g.hand === 0 && g.qi === q && g.shown && !g.run && !g.undo); near(g.t[0], 3700);
    an('fat_top'); judge(true); an('fat_top'); await sleep(100); an('fat_pause');
    assert.ok(g.shown && !('question' in g.publicState()), 'question cachée en pause'); an('fat_top'); assert.ok(g.publicState().question, 'de retour au Top'); an('fat_pause');
    near(g.t[1], 2900); await sleep(100); near(g.t[1], 2900);
    step('Top, Bon (arrêt et main qui passe), Faux et Passe (continue), Annuler, Pause, double appui ignoré');
    g.t[1] = 120; an('fat_top'); await sleep(200);
    assert.equal(g.phase, 'out'); assert.equal(g.publicState().winner, a); assert.equal(g.t[1], 0);
    assert.equal(g.scores.get(a), FAT.winPoints); assert.equal(g.scores.get(watcher), 0, 'pari perdu');
    assert.ok(g.isOut(b) && !g.isOut(a));
    an('fat_next'); assert.equal(g.phase, 'draw');
    // abandon en plein duel
    an('fat_next'); an('fat_next'); an('fat_top');
    const gone = g.pair.find((x) => x !== 'p0'), stay = g.pair.find((x) => x !== gone);
    r.players.delete(gone); g.onPlayerGone(); assert.equal(g.phase, 'out'); assert.equal(g.publicState().winner, stay);
    g.stop();
    step('élimination à zéro, paris, abandon');
  }
  {
    const { r, g } = await make(5);
    g.draw(); g.toBets(); g.toDuel(); g.go(); await sleep(50);
    const was = g.anim; r.players.get(was).connected = false; g.onPlayerGone();
    assert.ok(g.anim !== was && !g.run, 'animateur déconnecté : relais, chrono arrêté');
    r.players.get(g.pair[0]).connected = false; g.onPlayerGone(); assert.equal(g.phase, 'duel', 'téléphone en veille : le duel continue');
    g.stop(); step('relais si l’animateur se déconnecte, téléphone en veille sans effet');
  }
  {
    const all = [...KIDS_7_10, ...KIDS_11_16];
    assert.equal(new Set(all.map((q) => q.question)).size, all.length, 'pas de doublon');
    for (const q of all) assert.ok(q.category && /\?$/.test(q.question) && q.question.length < 110 && q.good && q.good.length < 45, q.question);
    const { g: k, an, judge } = await make(3, { questions: 'Enfants 7-16 ans' });
    k.draw(); an('fat_next'); an('fat_next'); const seen = new Set();
    an('fat_top');
    for (let i = 0; i < 40; i++) { assert.ok(k.question().level); seen.add(k.question().question); k.t = [6000, 6000]; judge(i % 2 === 0); if (!k.run) an('fat_top'); }
    assert.equal(seen.size, 40, 'pas de répétition'); assert.ok(k.room.used.fatal_kids.size >= 40); k.stop();

    const { g, say, an: an2, judge: j2 } = await make(4, { questions: 'Selon l’âge' });
    g.draw(); const [a, b] = g.pair;
    say('p1', 'fat_age', { pid: a }); assert.equal(g.ages.size, 0, 'hôte seulement');
    say('p0', 'fat_age', { pid: a }); assert.equal(g.publicState().ages[a], 1);
    say('p0', 'fat_age', { pid: b }); say('p0', 'fat_age', { pid: b }); say('p0', 'fat_age', { pid: b }); assert.equal(g.ages.get(b), 0, 'retour à adulte');
    an2('fat_next'); an2('fat_next'); an2('fat_top');
    for (let i = 0; i < 12; i++) {
      assert.equal(g.question().level ?? 0, g.hand === 0 ? 1 : 0, 'chacun ses questions');
      g.t = [6000, 6000]; const q = g.question(), h = g.hand;
      j2(i % 3 !== 0); if (i === 4) { an2('fat_undo'); assert.ok(g.question() === q && g.hand === h, 'Annuler rend la même question'); }
      if (!g.run) an2('fat_top');
    }
    g.stop();
    step(`questions enfants (${KIDS_7_10.length} en 7-10 ans, ${KIDS_11_16.length} en 11-16 ans), chacun ses questions selon l’âge`);
  }
  console.log(`Duel fatal : ${ok} étapes OK`); process.exit(0);
} catch (e) { console.error(e); process.exit(1); }
