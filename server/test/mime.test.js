// Mime express : réponses souples, choix du mot, passer, devinettes, équipes, podium.
//   PB_FAST=1 node test/mime.test.js
process.env.PB_FAST = '1';
delete process.env.PB_DB_URL; // mots de secours, sans base
const assert = (await import('node:assert/strict')).default;
const { MimeGame, norm } = await import('../src/games/mime.js');
const { gameById } = await import('../src/games/index.js');

let ok = 0;
const step = (s) => { ok++; console.log('  ✔', s); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const until = async (f, ms = 4000) => { const t = Date.now(); while (!f()) { if (Date.now() - t > ms) throw new Error('délai dépassé'); await sleep(5); } };

function room(n, teams = false) {
  const players = new Map();
  for (let i = 0; i < n; i++) players.set('p' + i, { pid: 'p' + i, connected: true, name: 'J' + i, team: teams ? i % 2 : null });
  return { players, hostPid: 'p0', used: {}, teams: teams ? { count: 2 } : null };
}

try {
  assert.ok(gameById('mime')?.ready, 'au catalogue');
  assert.equal(norm('Se brosser les dents'), norm('brosser dent'));
  assert.equal(norm('faire du ski'), norm('Ski'));
  assert.equal(norm('Être en colère'), norm('colere'));
  assert.equal(norm('tir à l’arc'), norm('tir a l arc'));
  assert.notEqual(norm('chat'), norm('chien'));
  step('Réponses souples : accents, petits mots et pluriels ignorés');

  {
    const r = room(4);
    const sent = [];
    let finished = null;
    const g = await MimeGame.create(r, { temps: '45 s', turns: 1 }, {
      changed() {}, finished(res) { finished = res; },
      emit(m, except) { sent.push({ to: 'all', except, m }); },
      sendTo(to, m) { sent.push({ to, m }); },
    });
    assert.equal(g.order.length, 4, 'chacun mime une fois');
    g.start();
    await until(() => g.phase === 'choose');
    const mimer = g.mimer;
    const ch = g.playerState(mimer).choices;
    assert.equal(ch.length, 2);
    assert.equal(ch[0].hard, false);
    assert.equal(ch[1].hard, true);
    const other = [...r.players.keys()].find((p) => p !== mimer);
    assert.equal(g.playerState(other).choices, null, 'les autres ne voient pas les mots');
    g.onMessage({ pid: mimer }, { t: 'mim_choose', i: 1 });
    assert.equal(g.phase, 'mime');
    assert.equal(g.publicState().word, undefined, 'mot caché');
    assert.ok(g.publicState().hard);
    assert.equal(g.playerState(mimer).word, ch[1].word);
    assert.equal(g.playerState(other).word, null);
    step('Le mimeur choisit entre un mot facile et un difficile, caché aux autres');

    const before = g.item.word;
    g.onMessage({ pid: mimer }, { t: 'mim_pass' });
    assert.ok(g.passed);
    const after = g.item.word;
    g.onMessage({ pid: mimer }, { t: 'mim_pass' });
    assert.equal(g.item.word, after, 'une seule fois');
    assert.ok(g.hardWord, 'même difficulté');
    assert.notEqual(before, undefined);
    step('Passer : un autre mot de même difficulté, une seule fois');

    const gs = [...r.players.keys()].filter((p) => p !== mimer);
    g.onMessage({ pid: gs[0] }, { t: 'mim_guess', text: 'zzzzz' });
    assert.equal(g.publicState().feed.at(-1).text, 'zzzzz', 'proposition visible sur la TV');
    g.onMessage({ pid: gs[0] }, { t: 'mim_guess', text: g.item.word.toUpperCase() });
    assert.ok(g.found.has(gs[0]));
    assert.equal(g.playerState(gs[0]).word, g.item.word);
    assert.ok(g.scores.get(mimer) === 100, 'mimeur : 50 × 2 (mot difficile)');
    g.onMessage({ pid: mimer }, { t: 'mim_guess', text: g.item.word });
    assert.ok(!g.found.has(mimer), 'le mimeur ne devine pas');
    for (const p of gs.slice(1)) g.onMessage({ pid: p }, { t: 'mim_guess', text: g.item.word });
    await until(() => g.phase === 'reveal');
    assert.equal(g.publicState().word, g.item.word);
    step('Devinettes, points, révélation dès que tout le monde a trouvé');

    g.onMessage({ pid: 'p0' }, { t: 'game_end' });
    assert.equal(g.phase, 'podium');
    g.onMessage({ pid: 'p0' }, { t: 'game_skip' });
    assert.ok(finished);
    step('Podium et retour au salon');
  }
  {
    const r = room(4, true);
    const g = await MimeGame.create(r, { devinent: 'Son équipe seulement' }, { changed() {}, finished() {}, emit() {}, sendTo() {} });
    g.start();
    await until(() => g.phase === 'choose');
    g.onMessage({ pid: g.mimer }, { t: 'mim_choose', i: 0 });
    const team = r.players.get(g.mimer).team;
    const mate = [...r.players.values()].find((p) => p.team === team && p.pid !== g.mimer).pid;
    const foe = [...r.players.values()].find((p) => p.team !== team).pid;
    g.onMessage({ pid: foe }, { t: 'mim_guess', text: g.item.word });
    assert.ok(!g.found.has(foe), 'l’autre équipe ne devine pas');
    g.onMessage({ pid: mate }, { t: 'mim_guess', text: g.item.word });
    assert.ok(g.found.has(mate));
    await until(() => g.phase === 'reveal');
    g.stop();
    step('Mode équipes : seuls les coéquipiers du mimeur devinent');
  }
  console.log(`\n${ok} étapes OK`);
} catch (e) {
  console.error('ÉCHEC', e);
  process.exitCode = 1;
}
setTimeout(() => process.exit(), 50);
