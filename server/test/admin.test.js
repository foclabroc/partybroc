// Page /admin : accès, questions, salons permanents, statistiques, Loto, réglages. Avec base (PB_DB_URL).
import assert from 'node:assert/strict';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import pg from 'pg';
import { startServer, client } from './lib.js';

const PORT = 4187;
const file = path.join(os.tmpdir(), `pb-admin-${process.pid}.json`);
if (!process.env.PB_DB_URL) { console.log('PB_DB_URL absent : test sauté'); process.exit(0); }
const sql = new pg.Client({ connectionString: process.env.PB_DB_URL });
await sql.connect();
const q = async (s, p) => (await sql.query(s, p)).rows;
const ROOMS = ['ADMINTEST', 'ADMINCREE'];
const clean = async () => { await q('delete from pb.pb_rooms where code = any($1)', [ROOMS]); await q("delete from pb.pb_quiz_questions where category = 'ZZTest'"); await q("delete from pb.pb_selon_prompts where prompt like 'zztest%'"); };
await clean();
const srv = await startServer(PORT, { PB_ADMIN_FILE: file, PB_FAST: '1', PB_ROOMS_PER_IP: '100' });
let ok = 0;
const step = async (t, f) => { await f(); ok++; console.log('✓', t); };

let cookie = '';
function raw(method, url, body, headers = {}) {
  return new Promise((res, ko) => {
    const r = http.request({ port: PORT, host: '127.0.0.1', method, path: url, headers: { host: `localhost:${PORT}`, ...headers } }, (x) => {
      let t = ''; x.on('data', (d) => { t += d; }); x.on('end', () => { let j = null; try { j = JSON.parse(t); } catch { /* page */ } res({ status: x.statusCode, text: t, json: j, headers: x.headers }); });
    });
    r.on('error', ko);
    r.end(body === undefined ? undefined : JSON.stringify(body));
  });
}
const post = (name, body = {}, headers = {}) => raw('POST', `/admin/api/${name}`, body, { 'x-pb-admin': '1', cookie, ...headers });
const api = async (name, body) => { const r = await post(name, body); assert.equal(r.status, 200, `${name} : ${r.text}`); return r.json; };
const no = async (name, body, re) => { const r = await post(name, body); assert.notEqual(r.status, 200, name); assert.match(r.json.msg, re); };
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

try {
  await step('accès : dehors refusé, première fois sur le PC du serveur seulement', async () => {
    const out = { 'x-forwarded-for': '82.1.2.3' }, lan = { 'x-forwarded-for': '192.168.1.20' };
    assert.equal((await raw('GET', '/admin', undefined, out)).status, 403);
    assert.equal((await post('hello', {}, out)).status, 403);
    assert.equal((await raw('GET', '/admin')).status, 200);
    assert.equal((await post('setup', { password: 'motdepasse' }, lan)).status, 403);
    assert.equal((await post('setup', { password: 'motdepasse' }, { host: 'pirate.example' })).status, 403); // DNS détourné
    assert.equal((await post('setup', { password: 'court' })).status, 400);
    assert.equal((await post('home')).status, 401);
    const r = await post('setup', { password: 'motdepasse' });
    assert.equal(r.status, 200);
    assert.match(r.headers['set-cookie'][0], /HttpOnly; SameSite=Strict/);
    cookie = r.headers['set-cookie'][0].split(';')[0];
    assert.equal((await post('setup', { password: 'autremotdepasse' })).status, 400);
    assert.ok(!fs.readFileSync(file, 'utf8').includes('motdepasse'));
    assert.equal((await raw('POST', '/admin/api/home', {}, { cookie })).status, 405); // sans l'en-tête : autre site
    assert.equal((await post('constructor')).status, 404);
    assert.doesNotMatch((await raw('GET', '/admin/../src/admin.js')).text, /adminHttp/);
  });

  await step('essais en série bloqués', async () => {
    const h = { 'x-forwarded-for': '192.168.1.66', cookie: '' };
    for (let i = 0; i < 8; i++) assert.equal((await post('login', { password: 'faux' + i }, h)).status, 401);
    assert.equal((await post('login', { password: 'motdepasse' }, h)).status, 429);
    assert.equal((await post('login', { password: 'motdepasse' }, { 'x-forwarded-for': '192.168.1.67', cookie: '' })).status, 200);
    const salve = await Promise.all(Array.from({ length: 30 }, () => post('login', { password: 'faux' }, { 'x-forwarded-for': '192.168.1.68', cookie: '' })));
    assert.ok(salve.filter((r) => r.status === 401).length <= 9);
  });

  await step('toutes les lignes en base passent les vérifications', async () => {
    const { CONTENT, clean: check } = await import('../src/content.js');
    const { data } = await api('export');
    assert.equal(Object.keys(data.lists).length, Object.keys(CONTENT).length);
    const bad = [];
    for (const [k, rows] of Object.entries(data.lists)) for (const r of rows) { try { check(CONTENT[k], r); } catch (e) { bad.push(`${k} : ${JSON.stringify(r)} ${e.message}`); } }
    assert.deepEqual(bad, []);
    const again = await api('import', { data });
    assert.equal(again.added, 0);
    assert.equal(again.bad, 0);
  });

  await step('questions : ajouter, chercher sans accents, modifier, désactiver, en lot', async () => {
    const row = { category: 'ZZTest', difficulty: 1, question: 'Où va l’été zztest ?', good: 'Là-bas', bad1: 'Ici', bad2: 'Nulle part', bad3: 'Partout' };
    const { id } = await api('content_save', { key: 'quiz', row });
    await no('content_save', { key: 'quiz', row }, /déjà/);
    await no('content_save', { key: 'quiz', row: { ...row, question: 'x', bad1: 'La-bas' } }, /identiques/);
    await no('content_save', { key: 'quiz', row: { ...row, good: '' } }, /remplir/);
    await no('content_list', { key: '__proto__' }, /inconnue/);
    let l = await api('content_list', { key: 'quiz', q: 'ete ZZTEST la-bas' });
    assert.equal(l.total, 1);
    assert.equal(l.rows[0].bad3, 'Partout');
    assert.equal((await api('content_list', { key: 'quiz', q: '100% _' })).total >= 0, true);
    await api('content_save', { key: 'quiz', id, row: { ...row, good: 'Au sud' } });
    await api('content_active', { key: 'quiz', id, on: false });
    l = await api('content_list', { key: 'quiz', q: 'zztest', state: 'off' });
    assert.equal(l.rows[0].good, 'Au sud');
    const b = await api('content_bulk', { key: 'selon', text: 'Le plus…;zztest un\nNoël;zztest deux\nBof;zztest trois\nNoël;zztest quatre ?' });
    assert.equal(b.added, 2);
    assert.equal(b.errors.length, 2);
    await api('content_delete', { key: 'quiz', id });
    await no('content_save', { key: 'expressions', row: { text: 'sans trou', answer: 'a', wrong1: 'b', wrong2: 'c', wrong3: 'd', meaning: 'e', difficulty: 1 } }, /trou/);
  });

  await step('« Selon vous, qui… ? » joue les questions de la base', async () => {
    const off = await q("update pb.pb_selon_prompts set active = false where theme = 'noel' and prompt not like 'zztest%' and active returning id");
    try {
      const { QuiDeNousGame } = await import('../src/games/quidenous.js');
      const g = await QuiDeNousGame.create({ used: {}, players: new Map() }, { theme: 'Noël', rounds: 5 }, {});
      assert.deepEqual(g.list.map((x) => x.prompt), ['Qui zztest deux ?']);
    } finally { await q('update pb.pb_selon_prompts set active = true where id = any($1)', [off.map((r) => r.id)]); }
  });

  let tv, a, b, A, B;
  await step('accueil : salon, message TV, arrêt de partie, question à corriger', async () => {
    tv = await client(PORT, '10.0.0.1');
    tv.send({ t: 'perm_create', code: 'ADMINTEST', password: 'abcd' });
    await tv.wait('tv_ok');
    a = await client(PORT, '10.0.0.1'); b = await client(PORT, '10.0.0.1');
    a.send({ t: 'join', code: 'ADMINTEST', name: 'Léa', emoji: '🐱', color: 1, photo: '' }); A = await a.wait('joined');
    b.send({ t: 'join', code: 'ADMINTEST', name: 'Tom', emoji: '🐶', color: 2, photo: '' }); B = await b.wait('joined');
    let r = (await api('home')).rooms.find((x) => x.code === 'ADMINTEST');
    assert.equal(r.players.length, 2);
    assert.equal(r.hostPid, A.pid);
    await api('room_host', { code: 'ADMINTEST', pid: B.pid });
    await api('room_host', { code: 'ADMINTEST', pid: A.pid });
    assert.equal((await api('tv_message', { text: 'À table !' })).screens, 1);
    assert.equal((await tv.wait('chat')).text, 'À table !');
    a.send({ t: 'select_game', game: 'quiz' }); a.send({ t: 'start_game' });
    await a.room((x) => x.game?.phase === 'question', 8000);
    r = (await api('home')).rooms.find((x) => x.code === 'ADMINTEST');
    assert.equal(r.game.title, 'Quiz culture G');
    assert.equal(r.shown.key, 'quiz');
    assert.ok((await api('content_list', { key: 'quiz', q: r.shown.find })).total >= 1);
    await no('perm_reset', { code: 'ADMINTEST', what: 'all' }, /partie est en cours/);
    await api('room_stop', { code: 'ADMINTEST' });
    a.flush();
    r = (await api('home')).rooms.find((x) => x.code === 'ADMINTEST');
    assert.equal(r.game, null);
    await wait(300);
  });

  await step('jeux masqués', async () => {
    await api('game_show', { id: 'quiz', on: false });
    let r = await a.room((x) => !x.games.some((g) => g.id === 'quiz'));
    assert.notEqual(r.room.selectedGame, 'quiz');
    a.flush();
    a.send({ t: 'select_game', game: 'quiz' }); a.send({ t: 'select_game', game: 'calcul' });
    r = await a.room((x) => x.selectedGame === 'calcul');
    await api('game_show', { id: 'quiz', on: true });
    r = await a.room((x) => x.games.some((g) => g.id === 'quiz'));
  });

  await step('salon permanent : pseudo, fusion, remise à zéro, mot de passe', async () => {
    const day = (await q('select day::text from pb.pb_room_days where code = $1 limit 1', ['ADMINTEST']))[0]?.day ?? null;
    assert.ok(day);
    for (const [pid, s] of [[A.pid, 100], [B.pid, 30]]) {
      await q('update pb.pb_room_members set score = $2, games = 2 where code = $3 and member_id = $1', [pid, s, 'ADMINTEST']);
      await q('update pb.pb_room_days set score = $2 where code = $3 and member_id = $1', [pid, s / 2, 'ADMINTEST']);
    }
    await no('member_rename', { code: 'ADMINTEST', id: A.pid, name: 'tôm' }, /déjà pris/);
    await api('member_rename', { code: 'ADMINTEST', id: A.pid, name: 'Léana' });
    await a.room((x) => x.players.some((p) => p.name === 'Léana'));
    await no('member_merge', { code: 'ADMINTEST', from: A.pid, to: A.pid }, /différents/);
    await api('member_merge', { code: 'ADMINTEST', from: B.pid, to: A.pid });
    await b.wait('kicked');
    let m = (await api('perms')).rooms.find((x) => x.code === 'ADMINTEST').members;
    assert.equal(m.length, 1);
    assert.deepEqual([m[0].name, m[0].score, m[0].today, m[0].games], ['Léana', 130, 65, 4]);
    await a.room((x) => x.players.length === 1 && x.players[0].score === 65);
    await api('perm_reset', { code: 'ADMINTEST', what: 'day' });
    m = (await api('perms')).rooms.find((x) => x.code === 'ADMINTEST').members;
    assert.deepEqual([m[0].score, m[0].today], [65, 0]);
    await a.room((x) => x.players[0].score === 0);
    await api('perm_password', { code: 'ADMINTEST', password: 'nouveau', forget: true });
    const c = await client(PORT, '10.9.9.9');
    c.send({ t: 'join', code: 'ADMINTEST', name: 'Zoé', emoji: '🐱', color: 1, photo: '', password: 'abcd' });
    assert.equal((await c.wait('error')).code, 'bad_pass');
    c.send({ t: 'join', code: 'ADMINTEST', name: 'Zoé', emoji: '🐱', color: 1, photo: '', password: 'nouveau' });
    const Z = await c.wait('joined');
    await api('member_remove', { code: 'ADMINTEST', id: Z.pid });
    await c.wait('kicked');
    c.close();
  });

  await step('joueurs : liste, fiche, parties après fusion', async () => {
    const { players } = await api('players');
    const lea = players.find((x) => x.key === `m:ADMINTEST:${A.pid}`);
    assert.deepEqual([lea.name, lea.code, lea.online, lea.games], ['Léana', 'ADMINTEST', 'ADMINTEST', 1]);
    assert.ok(!players.some((x) => x.key.includes(B.pid)));
    const s = await api('player', { key: lea.key });
    assert.equal(s.games, 1);
    assert.equal(s.byGame[0].title, 'Quiz culture G');
    assert.equal(s.recent[0].nb, 2);
    assert.equal(s.days.length, 1);
    await no('player', { key: "n:' or 1=1 --" }, /existe plus/);
    // Salon normal : même pseudo, avec ou sans accent, d'une soirée à l'autre
    const ids = [];
    for (const [nm, sc] of [['Zztést', 50], ['zztest', 10]]) {
      const id = (await q("insert into pb.pb_parties (code) values ('ZZZZ') returning id"))[0].id; ids.push(id);
      await q('insert into pb.pb_party_players (party_id, player_id, name) values ($1, $2, $3), ($1, $4, $5)', [id, 'x' + id, nm, 'y' + id, 'Zzrival']);
      await q("insert into pb.pb_games (party_id, game, ended_at, results) values ($1, 'quiz', now() + interval '5 minutes', $2)", [id, JSON.stringify([{ pid: 'x' + id, score: sc }, { pid: 'y' + id, score: 30 }, { pid: 'robot', score: 20 }])]);
    }
    try {
      const z = await api('player', { key: 'n:zztest' });
      assert.deepEqual([z.games, z.wins, z.points, z.parties, z.byGame[0].rank], [2, 1, 60, 2, 2]);
      assert.deepEqual([z.rivals[0].name, z.rivals[0].n, z.rivals[0].ahead, z.rivals[0].behind], ['Zzrival', 2, 1, 1]);
    } finally { await q('delete from pb.pb_parties where id = any($1)', [ids]); }
  });

  await step('réglages par défaut des jeux, playlists refusées', async () => {
    const quizOf = async () => (await api('games')).games.find((g) => g.id === 'quiz').options.find((x) => x.key === 'count');
    const o = await quizOf();
    await no('game_default', { id: 'quiz', key: o.key, value: 7 }, /incorrecte/);
    await no('game_default', { id: 'quiz', key: '__proto__', value: 7 }, /inconnu/);
    await api('game_default', { id: 'quiz', key: o.key, value: String(o.values.at(-1)) });
    assert.equal((await quizOf()).value, o.values.at(-1));
    a.flush(); a.send({ t: 'select_game', game: 'quiz' });
    await a.room((x) => x.selectedGame === 'quiz' && x.options[o.key] === o.values.at(-1));
    const t2 = await client(PORT, '10.0.0.8'); t2.send({ t: 'tv_hello' }); await t2.wait('tv_ok');
    const c2 = await client(PORT, '10.0.0.8'); c2.send({ t: 'join', code: (await api('home')).rooms.find((r) => !r.perm).code, name: 'Neuf', emoji: '🐱', color: 1, photo: '' });
    c2.send({ t: 'select_game', game: 'quiz' });
    await c2.room((x) => x.options[o.key] === o.values.at(-1)); // nouveau salon
    c2.close(); t2.close();
    await api('game_default', { id: 'quiz', key: o.key, value: o.def });
    assert.deepEqual(JSON.parse(fs.readFileSync(file, 'utf8')).options, {});
    for (const link of ['', 'coucou', 'https://exemple.fr/playlist/12345', 'https://deezer.com.exemple.fr/playlist/12345', 'http://127.0.0.1/']) await no('playlist_check', { link }, /pas une playlist/);
  });

  await step('créer un salon permanent', async () => {
    await no('perm_create', { code: 'abc', password: 'abcd' }, /incorrect/);
    await no('perm_create', { code: 'ADMINTEST', password: 'abcd' }, /déjà pris/);
    assert.equal((await api('perm_create', { code: 'Admin créé', password: 'abcd' })).code, 'ADMINCREE');
    const c = await client(PORT, '10.0.0.9');
    c.send({ t: 'perm_open', code: 'ADMINCREE', password: 'abcd' });
    assert.equal((await c.wait('tv_ok')).perm, true);
    c.close();
  });

  await step('Loto et statistiques', async () => {
    await api('loto_set', { code: 'ADMINTEST', n: 22, text: '  les  deux canards ' });
    let l = (await api('loto', { code: 'ADMINTEST' })).list[21];
    assert.deepEqual([l.text, l.custom], ['les deux canards', true]);
    await api('loto_set', { code: 'ADMINTEST', n: 22, reset: true });
    l = (await api('loto', { code: 'ADMINTEST' })).list[21];
    assert.equal(l.custom, false);
    await no('loto_set', { code: 'ADMINTEST', n: 91, text: 'x' }, /incorrecte/);
    for (const days of [0, 30]) { const s = await api('stats', { days }); assert.ok(s.total.games >= 1); assert.ok(s.recent.some((g) => g.code === 'ADMINTEST')); }
    const c = await api('config');
    assert.ok(c.sql.every((x) => x.ok), JSON.stringify(c.sql.filter((x) => !x.ok)));
    assert.ok(c.journal.length > 3);
  });

  await step('supprimer le salon, accès de l’extérieur, changer le mot de passe', async () => {
    await no('perm_delete', { code: 'ADMINTEST', confirm: 'oui' }, /confirmer/);
    await api('perm_delete', { code: 'ADMINTEST', confirm: 'admintest' });
    await tv.wait('closed');
    assert.equal((await q('select 1 from pb.pb_rooms where code = $1', ['ADMINTEST'])).length, 0);
    await api('remote', { on: true });
    assert.equal((await raw('GET', '/admin', undefined, { 'x-forwarded-for': '82.1.2.3' })).status, 200);
    await no('password', { old: 'faux', password: 'encoreplus' }, /ancien/);
    await api('password', { old: 'motdepasse', password: 'encoreplus' });
    assert.equal((await post('home')).status, 401); // toutes les connexions sont fermées
    assert.equal((await post('login', { password: 'encoreplus' })).status, 200);
  });
  console.log(`\nAdmin : ${ok} étapes OK`);
} catch (e) { console.error(e); process.exitCode = 1; } finally {
  srv.kill();
  await clean();
  await sql.end();
  fs.rmSync(file, { force: true });
}
process.exit();
