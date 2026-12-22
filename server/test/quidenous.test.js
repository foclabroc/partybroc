// Selon vous, qui… ? : questions, dépouillement, paris, questions des joueurs, titres.   PB_FAST=1 node test/quidenous.test.js
process.env.PB_FAST = '1';
const assert = (await import('node:assert/strict')).default;
const { QuiDeNousGame, QDN, classic, question, perso } = await import('../src/games/quidenous.js');
const { LE_PLUS, NOEL } = await import('../src/games/quidenous_data.js');

let ok = 0;
const step = (s) => { ok++; console.log('  ✔', s); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const until = async (f, ms = 5000) => { const t = Date.now(); while (!f()) { if (Date.now() - t > ms) throw new Error('délai dépassé'); await sleep(5); } };
function room(n) {
  const players = new Map();
  for (let i = 0; i < n; i++) players.set('p' + i, { pid: 'p' + i, connected: true, name: 'J' + i });
  return { players, hostPid: 'p0', used: {} };
}
const make = async (r, o) => { const x = {}; const g = await QuiDeNousGame.create(r, o, { changed() {}, finished(v) { x.res = v; } }); g.x = x; return g; };

try {
  {
    const all = [...LE_PLUS, ...NOEL];
    assert.equal(new Set(all).size, all.length, 'pas de doublon');
    assert.ok(all.every((q) => !/[?.]$/.test(q) && q.length <= 70));
    assert.ok(NOEL.every((q) => !/père noël/i.test(q)), 'le secret est gardé');
    assert.deepEqual(question('est le plus intelligent'), { prompt: 'Qui est le plus intelligent ?', label: 'le plus intelligent' });
    assert.equal(classic('oublier ses clés').prompt, 'Qui est le plus susceptible d’oublier ses clés ?');
    assert.equal(classic('tricher').prompt, 'Qui est le plus susceptible de tricher ?');
    assert.equal(perso('Selon vous, qui triche à la belote ??'), 'triche à la belote');
    assert.equal(perso('  qui   '), null);
    step(`${LE_PLUS.length} questions « Le plus… » et ${NOEL.length} de Noël, formules correctes`);
  }
  {
    const r = room(4);
    const g = await make(r, { rounds: 5, theme: 'Noël' });
    const v = (a, b, me) => g.onMessage(r.players.get(a), { t: 'qdn_vote', r: g.index, pid: b, me });
    g.start();
    await until(() => g.phase === 'vote');
    assert.ok(NOEL.map((q) => question(q).prompt).includes(g.publicState().prompt));
    v('p0', 'p0'); assert.equal(g.votes.size, 0, 'pas pour soi');
    v('p0', 'p2'); v('p1', 'p2', true); v('p2', 'p1', true); 
    assert.ok(!('bets' in g.publicState()) && !('drops' in g.publicState()));
    v('p3', 'p2');
    await until(() => g.phase === 'count');
    const c = g.publicState();
    assert.equal(c.drops.length, 4); assert.equal(c.drops.at(-1), 'p2', 'le dernier vote est pour le gagnant');
    assert.ok(!('winners' in c)); assert.equal(g.playerState('p2').gain, null);
    await until(() => g.phase === 'reveal');
    assert.deepEqual(g.winners, ['p2']);
    assert.equal(g.scores.get('p2'), 50 + 150, 'pari gagné');
    assert.equal(g.scores.get('p1'), 100 - 50, 'pari perdu');
    assert.equal(g.scores.get('p0'), 100);
    step('dépouillement un par un, majorité +100, « Ce sera moi ! » +150 / −50');

    await until(() => g.phase === 'vote' && g.index === 1);
    v('p3', 'p0', true); v('p0', 'p1'); v('p1', 'p0'); v('p2', 'p1');
    g.scores.set('p3', 0);
    await until(() => g.phase === 'reveal');
    assert.equal(g.winners.length, 2, 'égalité');
    assert.ok([...g.scores.values()].every((x) => x >= 0), 'jamais sous zéro');
    await until(() => g.phase === 'vote' && g.index === 2);
    g.onMessage(r.players.get('p1'), { t: 'qdn_drop' }); assert.equal(g.index, 2, 'hôte seulement');
    g.onMessage(r.players.get('p0'), { t: 'qdn_drop' }); assert.equal(g.index, 3);
    g.onMessage(r.players.get('p0'), { t: 'game_skip' }); assert.equal(g.phase, 'reveal', 'personne n’a voté');
    g.onMessage(r.players.get('p0'), { t: 'game_skip' });
    v('p1', 'p3'); g.onMessage(r.players.get('p0'), { t: 'game_skip' });
    await until(() => g.phase === 'titres');
    assert.equal(g.publicState().titles.length, 3, 'une question écartée et une sans vote : pas de titre');
    await until(() => g.phase === 'podium');
    g.onMessage(r.players.get('p0'), { t: 'game_skip' });
    assert.ok(g.x.res.length === 4); g.stop();
    step('égalité, question écartée, titres, podium');
  }
  {
    const r = room(3);
    const g = await make(r, { rounds: 5, perso: 'Avec' });
    g.start();
    await until(() => g.phase === 'write');
    g.onMessage(r.players.get('p0'), { t: 'qdn_write', text: 'Qui triche à la belote ?' });
    g.onMessage(r.players.get('p1'), { t: 'qdn_write', text: 'triche à la BELOTE' });
    assert.deepEqual(g.publicState().done, ['p0', 'p1']);
    assert.ok(!JSON.stringify(g.publicState()).includes('belote'), 'question secrète');
    g.onMessage(r.players.get('p2'), { t: 'qdn_write', text: 'a mangé le dernier yaourt' });
    await until(() => g.phase === 'vote');
    assert.equal(g.list.length, 5);
    assert.equal(g.list.filter((q) => /belote/i.test(q.prompt)).length, 1, 'doublon enlevé');
    assert.ok(g.list.some((q) => q.prompt === 'Qui a mangé le dernier yaourt ?'));
    g.stop();
    const m = await make(room(3), { rounds: 12, theme: 'Mélange' });
    assert.equal(m.list.length, 12, 'Mélange sans base');
    const rr = room(3); const seen = new Set();
    for (let i = 0; i < 7; i++) for (const q of (await make(rr, { rounds: 12 })).list) seen.add(q.prompt);
    assert.equal(seen.size, 84, 'pas de répétition dans la soirée');
    step('questions des joueurs mélangées, Mélange sans base, pas de répétition');
  }
  console.log(`Selon vous, qui… ? : ${ok} étapes OK`);
  process.exit(0);
} catch (e) { console.error(e); process.exit(1); }
