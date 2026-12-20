// Loto : expressions des numéros modifiées par l'hôte d'un salon permanent (base nécessaire),
// et annonce « numéro enregistré + expression lue par la TV ».
//   PB_DB_URL=postgresql://… PB_FAST=1 node test/lotonicks.test.js
import assert from 'node:assert/strict';
import pg from 'pg';
import { startServer, client } from './lib.js';
import { LotoGame, NICKNAMES } from '../src/games/loto.js';

let ok = 0;
const step = (s) => { ok++; console.log('  ✔', s); };

// Sans base : expression modifiée → nickVoice 'num', sinon 'rec'
{
  const players = new Map([['a', { pid: 'a', connected: true, name: 'A' }]]);
  const g = new LotoGame({ players, hostPid: 'a' }, { changed() {}, finished() {}, sendTo() {} }, {});
  g.schedule = () => {};
  g.custom = { 5: 'les cinq doigts', 7: '' };
  g.drawn = [5];
  assert.equal(g.publicState().nick, 'les cinq doigts');
  assert.equal(g.publicState().nickVoice, 'num');
  g.drawn = [7];
  assert.equal(g.publicState().nick, null, 'texte vide = pas d’expression');
  assert.equal(g.publicState().nickVoice, 'num');
  g.drawn = [22];
  assert.equal(g.publicState().nick, NICKNAMES[22]);
  assert.equal(g.publicState().nickVoice, 'rec');
  g.custom = null; // salon normal
  assert.equal(g.publicState().nickVoice, 'rec');
  step('Expression modifiée : numéro enregistré + expression lue par la TV ; sinon annonce enregistrée');
}

if (!process.env.PB_DB_URL) {
  console.log('PB_DB_URL manquant : partie salon permanent ignorée');
  console.log(`\n${ok} étape OK`);
  process.exit(0);
}

const PORT = 4196;
const NAME = 'TESTLOTONICK';
const sql = new pg.Pool({ connectionString: process.env.PB_DB_URL });
await sql.query('delete from pb.pb_rooms where code = $1', [NAME]);
const srv = await startServer(PORT, { PB_FAST: '1', PB_ROOMS_PER_IP: '100' });

try {
  const tv = await client(PORT);
  tv.send({ t: 'perm_create', code: NAME, password: 'loto59' });
  await tv.wait('tv_ok');
  const host = await client(PORT);
  host.send({ t: 'join', code: NAME, password: 'loto59', name: 'Hote', emoji: '🎅', color: 1, photo: '' });
  await host.wait('joined');
  const other = await client(PORT);
  other.send({ t: 'join', code: NAME, password: 'loto59', name: 'Autre', emoji: '🎄', color: 2, photo: '' });
  await other.wait('joined');

  host.send({ t: 'loto_nicks' });
  let l = (await host.wait('loto_nicks')).list;
  assert.equal(l.length, 90);
  assert.deepEqual(l[21], { n: 22, text: NICKNAMES[22], def: NICKNAMES[22], custom: false });
  step('Liste des 90 expressions, par défaut celles du jeu');

  host.send({ t: 'loto_nick_set', n: 22, text: '  les  deux <canards>  ' });
  l = (await host.wait('loto_nicks')).list;
  assert.equal(l[21].text, 'les deux canards');
  assert.equal(l[21].custom, true);
  host.send({ t: 'loto_nick_set', n: 40, text: '' });
  l = (await host.wait('loto_nicks')).list;
  assert.equal(l[39].text, '');
  assert.equal(l[39].custom, true);
  other.send({ t: 'loto_nick_set', n: 1, text: 'pirate' });
  host.send({ t: 'loto_nick_set', n: 91, text: 'hors jeu' });
  await new Promise((r) => setTimeout(r, 300));
  const rows = (await sql.query('select n, text from pb.pb_loto_nicks where code = $1 order by n', [NAME])).rows;
  assert.deepEqual(rows, [{ n: 22, text: 'les deux canards' }, { n: 40, text: '' }]);
  step('L’hôte modifie (texte nettoyé, vide permis), pas les autres joueurs, pas de numéro 91');

  host.send({ t: 'loto_nick_set', n: 40, reset: true });
  l = (await host.wait('loto_nicks')).list;
  assert.equal(l[39].text, NICKNAMES[40]);
  assert.equal(l[39].custom, false);
  step('Rétablir l’expression par défaut');

  const g = await LotoGame.create({ perm: true, code: NAME, players: new Map(), hostPid: null }, { changed() {}, finished() {}, sendTo() {} }, {});
  assert.deepEqual(g.custom, { 22: 'les deux canards' });
  assert.equal(g.nickOf(22), 'les deux canards');
  step('La partie de Loto du salon charge ses expressions');
  for (const c of [tv, host, other]) c.close?.();
} finally {
  await sql.query('delete from pb.pb_rooms where code = $1', [NAME]);
  await sql.end();
  srv.kill();
}
console.log(`\n${ok} étapes OK`);
process.exit(0);
