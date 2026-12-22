// Loto : série de cartons, choix des cartons, vérification des annonces, partie complète (sans base).
//   PB_FAST=1 node test/loto.test.js
import assert from 'node:assert/strict';
import { startServer, client } from './lib.js';
import { CARTONS, SERIES, cartonOf, fullLines, LotoGame } from '../src/games/loto.js';

const PORT = 4197;
const srv = await startServer(PORT, { PB_FAST: '1', PB_ROOMS_PER_IP: '100' });
let ok = 0;
const step = (s) => { ok++; console.log('  ✔', s); };

function offline(names = ['a', 'b'], opts = {}) {
  const players = new Map(names.map((pid) => [pid, { pid, connected: true, name: pid.toUpperCase() }]));
  const room = { players, hostPid: names[0] };
  const g = new LotoGame(room, { changed() {}, finished() {}, sendTo() {} }, opts);
  g.schedule = () => {};
  return g;
}

try {
  {
    // Variante « Carton plein » : un seul prix ; « Je répète » de l'hôte seulement
    const g = offline(['a', 'b'], { partie: 'Carton plein', mode: 'Cartons papier' });
    assert.equal(g.prizes.length, 1);
    assert.equal(g.prize.id, 'plein');
    assert.equal(g.publicState().partie, 'plein');
    g.drawn = [5];
    g.onMessage({ pid: 'b' }, { t: 'loto_repeat' });
    assert.equal(g.publicState().repeat, 0);
    g.onMessage({ pid: 'a' }, { t: 'loto_repeat' });
    g.onMessage({ pid: 'a' }, { t: 'loto_repeat' });
    assert.equal(g.publicState().repeat, 1, 'une seule fois par 2 s');
    assert.equal(offline(['a']).prizes.length, 3);
    console.log('  ✔ Variante « Carton plein » et « Je répète »');
  }
  assert.equal(CARTONS.length, SERIES);
  assert.equal(new Set(CARTONS.map((c) => JSON.stringify(c))).size, SERIES, 'tous différents');
  for (const g of CARTONS) {
    for (const row of g) assert.equal(row.filter(Boolean).length, 5, '5 numéros par ligne');
    for (let c = 0; c < 9; c++) {
      const col = g.map((r) => r[c]).filter(Boolean);
      assert.ok(col.length >= 1 && col.length <= 3, 'chaque colonne a 1 à 3 numéros');
      const lo = c === 0 ? 1 : c * 10, hi = c === 8 ? 90 : c * 10 + 9;
      assert.ok(col.every((n) => n >= lo && n <= hi), 'colonne ' + c);
      assert.deepEqual(col, [...col].sort((a, b) => a - b), 'rangés de haut en bas');
    }
  }
  step('Série de 300 cartons tous différents : 15 numéros, 5 par ligne, colonnes 1-9 … 80-90');

  {
    const names = Array.from({ length: 15 }, (_, i) => 'p' + i);
    const g = offline(names, { cartons: 2 });
    g.phase = 'choose';
    const all = names.flatMap((pid) => g.pools.get(pid));
    assert.equal(all.length, 300);
    assert.equal(new Set(all).size, 300, '15 joueurs × 20 cartons, aucun en commun');
    const [x, y, z] = g.pools.get('p0');
    const a = g.room.players.get('p0');
    g.pick(a, g.pools.get('p1')[0]);
    assert.deepEqual(g.mine.get('p0'), [], 'pas le carton d’un autre');
    g.pick(a, x); g.pick(a, y); g.pick(a, z);
    assert.deepEqual(g.mine.get('p0'), [y, z], '3e coché : le plus ancien est décoché');
    g.pick(a, z);
    assert.deepEqual(g.mine.get('p0'), [y], 'décocher');
    g.setReady(a);
    assert.equal(g.ready.has('p0'), false, '« Commencer » seulement avec 2 cartons');
    g.pick(a, x);
    g.setReady(a);
    assert.equal(g.ready.has('p0'), true);
    g.chosen();
    for (const pid of names) assert.equal(g.mine.get(pid).length, 2);
    step('Liste de 20 cartons par joueur sans doublon, cocher / décocher, « Commencer » à 2 cartons, complété à la fin');
  }

  {
    const g = offline();
    g.mine.set('a', [7]);
    g.mine.set('b', [8]);
    g.phase = 'draw';
    const card = cartonOf(7);
    g.claim(g.room.players.get('a'));
    assert.equal(g.event.k, 'wrong', 'fausse annonce');
    assert.ok(g.playerState('a').lockedFor > 0);
    g.lock.clear();
    for (const n of card[0]) if (n) { g.drawn.push(n); g.drawnSet.add(n); }
    assert.equal(fullLines(card, g.drawnSet), 1);
    g.claim(g.room.players.get('a'));
    assert.equal(g.phase, 'win');
    assert.equal(g.winners[0].prize, 'ligne');
    assert.equal(g.scores.get('a'), 300);
    step('Fausse annonce bloquée, « Une ligne » vérifiée avec les boules tirées (300 points)');
  }

  {
    const g = offline();
    g.mine.set('a', [7]);
    g.mine.set('b', [8]);
    g.phase = 'draw';
    g.draw();
    const n = g.rolling;
    assert.ok(n && !g.drawnSet.has(n), 'la boule qui sort du boulier n’est pas encore tirée');
    assert.equal(g.publicState().last, null);
    g.reveal();
    assert.ok(g.drawnSet.has(n) && g.rolling === null);
    g.deadline = Date.now() + 3000;
    g.togglePause();
    assert.equal(g.paused, true);
    g.draw();
    assert.equal(g.rolling, null, 'en pause : pas de nouvelle boule');
    g.togglePause();
    assert.equal(g.paused, false);
    step('Tirage en deux temps (boulier puis révélée), pause et reprise');
  }

  {
    const g = offline(['a'], { mode: 'Cartons papier' });
    g.phase = 'draw';
    g.draw();
    g.check();
    assert.equal(g.phase, 'check');
    assert.equal(g.drawn.length, 1, 'la boule qui sortait compte');
    g.verdict(false);
    assert.equal(g.phase, 'draw', 'faux : le tirage reprend');
    g.check();
    g.verdict(true, '  Mamie   Jo ');
    assert.equal(g.phase, 'win');
    assert.deepEqual(g.winners[0].names, ['Mamie Jo']);
    assert.equal(g.winners[0].prize, 'ligne');
    g.claim(g.room.players.get('a'));
    assert.equal(g.winners.length, 1, 'pas d’annonce depuis un téléphone en cartons papier');
    step('Cartons papier : vérifier, faux, gagnant avec son prénom');
  }

  {
    // Vérification automatique d'un carton imprimé
    const g = offline(['a', 'b'], { mode: 'Cartons papier' });
    const host = g.room.players.get('a'), other = g.room.players.get('b');
    const say = (p, no) => g.onMessage(p, { t: 'loto_carton', no });
    const [l1, l2] = cartonOf(17).map((r) => r.filter(Boolean));
    const put = (...ns) => { for (const n of ns) { g.drawn.push(n); g.drawnSet.add(n); } };
    const out = Array.from({ length: 90 }, (_, i) => i + 1).filter((n) => !cartonOf(17).flat().includes(n));
    g.phase = 'draw';
    put(...l1.slice(0, 4), out[0]);
    say(host, 17); assert.equal(g.publicState().checked, null, 'seulement pendant une vérification');
    g.check();
    say(other, 17); assert.equal(g.publicState().checked, null, 'l’hôte seulement');
    for (const bad of [0, 301, 1.5, '17', undefined]) { say(host, bad); assert.equal(g.publicState().checked, null); }
    say(host, 17);
    let c = g.publicState().checked;
    assert.deepEqual([c.no, c.ok, c.lines, c.missing], [17, false, 0, [l1[4]]]);
    say(host, null); assert.equal(g.publicState().checked, null);
    say(host, 17); g.verdict(false); assert.equal(g.publicState().checked, null);
    clearTimeout(g.timer);
    put(l1[4], out[1], out[2]);
    g.check(); assert.equal(g.publicState().checked, null, 'nouvelle vérification : rien d’affiché');
    say(host, 17); c = g.publicState().checked;
    assert.deepEqual([c.ok, c.lines, c.missing, c.ago], [true, 1, [], 2], 'gagné depuis 2 boules');
    g.verdict(true, '');
    assert.deepEqual(g.winners[0].names, ['Carton N° 017']);
    // Deux lignes
    g.phase = 'draw'; g.stage = 1; clearTimeout(g.timer);
    put(...l2.slice(0, 3)); g.check(); say(host, 17);
    assert.deepEqual(g.publicState().checked.missing, l2.slice(3)); assert.equal(g.publicState().checked.lines, 1);
    g.verdict(false); clearTimeout(g.timer); put(...l2.slice(3)); g.check(); say(host, 17);
    c = g.publicState().checked; assert.deepEqual([c.ok, c.ago], [true, 0]);
    g.stop();
    step('Cartons papier : numéro tapé par l’hôte, « gagné » ou numéros manquants');
  }

  {
    // Tirage à la main (cartons papier par défaut), puis automatique réglé par l'hôte
    const g = offline(['a'], { mode: 'Cartons papier' });
    let finished = false;
    g.hooks.finished = () => { finished = true; };
    const host = g.room.players.get('a');
    g.firstDraw();
    assert.equal(g.phase, 'draw');
    assert.equal(g.publicState().waiting, true, 'on attend « Tirer une boule »');
    assert.equal(g.rolling, null);
    g.onMessage(host, { t: 'loto_draw' });
    assert.ok(g.rolling != null, 'la boule sort');
    assert.equal(g.publicState().waiting, false);
    g.reveal();
    assert.equal(g.drawn.length, 1);
    assert.equal(g.publicState().waiting, true, 'à la main : pas de boule suivante toute seule');
    g.onMessage(host, { t: 'loto_auto', on: true, s: 12 });
    const st = g.publicState();
    assert.equal(st.autoDraw, true);
    assert.equal(st.waiting, false);
    g.onMessage(host, { t: 'loto_auto', on: false, s: 99 });
    assert.equal(g.publicState().autoDraw, false);
    // Pause puis fin de partie : « Retour au salon » doit marcher tout de suite
    g.onMessage(host, { t: 'game_pause' });
    assert.equal(g.paused, true);
    g.onMessage(host, { t: 'game_end' });
    assert.equal(g.phase, 'podium');
    g.onMessage(host, { t: 'game_skip' });
    assert.equal(finished, true, 'retour au salon même si la partie était en pause');
    step('Tirage à la main, auto réglable, retour au salon après une pause');
  }

  // Partie complète en marquage automatique (cartons donnés au hasard à la fin du choix)
  const tv = await client(PORT);
  tv.send({ t: 'tv_hello' });
  const { code } = await tv.wait('tv_ok');
  const cl = [];
  for (const [i, name] of ['Ana', 'Ben'].entries()) {
    const c = await client(PORT);
    c.send({ t: 'join', code, name, emoji: '🙂', color: i, photo: '' });
    await c.wait('joined');
    cl.push(c);
  }
  cl[0].send({ t: 'select_game', game: 'loto' });
  await new Promise((r) => setTimeout(r, 100));
  cl[0].send({ t: 'game_option', key: 'mode', value: 'Téléphones' });
  cl[0].send({ t: 'game_option', key: 'marquage', value: 'Automatique' });
  cl[0].send({ t: 'game_option', key: 'vitesse', value: 'Rapide' });
  await new Promise((r) => setTimeout(r, 100));
  cl[0].send({ t: 'start_game' });
  const ch = await tv.room((r) => r.game?.id === 'loto' && r.game.phase === 'choose', 5000);
  assert.equal(JSON.stringify(ch.room).includes('"pool"'), false, 'les listes de cartons ne vont pas à la TV');
  const fin = await tv.room((r) => r.game?.id === 'loto' && r.game.phase === 'podium', 60000);
  const w = fin.room.game.winners;
  assert.deepEqual(w.map((x) => x.prize), ['ligne', 'deux', 'plein']);
  assert.ok(fin.room.game.ranking[0].score >= 1000);
  step(`Partie automatique jusqu’au carton plein en ${fin.room.game.drawn.length} boules`);
  for (const x of [tv, ...cl]) x.close();
  console.log(`\n${ok} étapes OK`);
} catch (e) {
  console.error('ÉCHEC', e);
  process.exitCode = 1;
} finally {
  srv.kill('SIGTERM');
}
