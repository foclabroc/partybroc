// Page /admin : salons en cours, questions des jeux, salons permanents, statistiques, Loto, réglages.
// Sécurité : mot de passe à part, défini la première fois depuis le PC du serveur seulement
// (http://localhost:4100/admin) ; réservée au réseau de la maison tant que « accès de
// l'extérieur » n'est pas activé ; aucune commande Windows, aucune mise à jour du serveur ici.
import fs from 'node:fs';
import path from 'node:path';
import net from 'node:net';
import { fileURLToPath } from 'node:url';
import { config } from './config.js';
import { db } from './db.js';
import { journal } from './journal.js';
import { settings } from './settings.js';
import { CONTENT, BadInput, content, plain, plainJs, shownBy } from './content.js';
import { playlistId, playlistInfo } from './deezer.js';
import { BT_CHOICES, BT_PLAYLISTS, refreshPlaylists } from './games/blindtest.js';
import { GAMES, gameById } from './games/index.js';
import { NICKNAMES } from './games/loto.js';
import { cleanName, partyDay, send } from './rooms.js';
import { checkPassword, hashPassword, passwordOk, newToken, sha, blocked, failed, permCode, isPermCode } from './perm.js';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '../..');
const pages = path.resolve(here, '../admin');
const FILES = { '/admin': ['index.html', 'text/html; charset=utf-8'], '/admin/': ['index.html', 'text/html; charset=utf-8'],
  '/admin/app.js': ['app.js', 'text/javascript; charset=utf-8'], '/admin/style.css': ['style.css', 'text/css; charset=utf-8'] };
const HEADERS = {
  'cache-control': 'no-store',
  'x-content-type-options': 'nosniff',
  'referrer-policy': 'no-referrer',
  'x-frame-options': 'DENY',
  'content-security-policy': "default-src 'none'; script-src 'self'; style-src 'self'; font-src 'self'; img-src 'self' data:; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
};

// ------------------------------------------------------------ qui est là ?
const PRIVATE = new net.BlockList();
for (const [a, n] of [['127.0.0.0', 8], ['10.0.0.0', 8], ['172.16.0.0', 12], ['192.168.0.0', 16], ['169.254.0.0', 16]]) PRIVATE.addSubnet(a, n, 'ipv4');
PRIVATE.addAddress('::1', 'ipv6');
PRIVATE.addSubnet('fc00::', 7, 'ipv6');
PRIVATE.addSubnet('fe80::', 10, 'ipv6');

function origin(req) {
  const xff = req.headers['x-forwarded-for'];
  const ip = (xff ? String(xff).split(',').pop() : req.socket.remoteAddress || '').trim().replace(/^::ffff:/i, '').replace(/%.*$/, '');
  const v = net.isIP(ip);
  const host = String(req.headers.host || '').replace(/:\d+$/, '').toLowerCase();
  return {
    ip: ip || '?',
    // Navigateur ouvert sur le PC du serveur, sans passer par Caddy. Le nom d'hôte est vérifié : un site
    // malveillant ne peut pas se faire passer pour localhost
    self: !xff && v !== 0 && PRIVATE.check(ip, v === 6 ? 'ipv6' : 'ipv4') && ['localhost', '127.0.0.1', '[::1]'].includes(host),
    home: v !== 0 && PRIVATE.check(ip, v === 6 ? 'ipv6' : 'ipv4'),
    https: req.headers['x-forwarded-proto'] === 'https',
  };
}

// ------------------------------------------------------------ connexion
const SESSION_MS = 7 * 24 * 3600e3;
const sessions = new Map(); // empreinte du jeton -> fin
let checking = 0; // mots de passe en cours de vérification (pas d'essais en rafale)
const cookieOf = (req) => /(?:^|;\s*)pb_admin=([\w-]+)/.exec(req.headers.cookie || '')?.[1];
function logged(req) {
  const t = cookieOf(req);
  const end = t && sessions.get(sha(t));
  if (!end) return false;
  if (end < Date.now()) { sessions.delete(sha(t)); return false; }
  return true;
}
function openSession(res, who) {
  for (const [k, end] of sessions) if (end < Date.now()) sessions.delete(k);
  const t = newToken();
  sessions.set(sha(t), Date.now() + SESSION_MS);
  res.setHeader('set-cookie', `pb_admin=${t}; Path=/admin; HttpOnly; SameSite=Strict; Max-Age=${SESSION_MS / 1000}${who.https ? '; Secure' : ''}`);
}

class Refus extends Error { constructor(msg, status = 400) { super(msg); this.status = status; } }

function readBody(req, max) {
  return new Promise((ok, ko) => {
    const parts = [];
    let n = 0;
    req.on('data', (d) => {
      n += d.length;
      if (n > max) { ko(new Refus('Fichier trop lourd', 413)); req.removeAllListeners('data'); req.resume(); return; }
      parts.push(d);
    });
    req.on('end', () => {
      try {
        const v = JSON.parse(Buffer.concat(parts).toString() || '{}');
        if (!v || typeof v !== 'object' || Array.isArray(v)) throw new Error();
        ok(v);
      } catch { ko(new Refus('Demande illisible')); }
    });
    req.on('error', ko);
  });
}

const json = (res, status, data) => { res.writeHead(status, { ...HEADERS, 'content-type': 'application/json; charset=utf-8' }); res.end(JSON.stringify(data)); };

export async function adminHttp(req, res, url, ctx) {
  try {
    const who = origin(req);
    if (!who.home && !settings.remote) {
      res.writeHead(403, { ...HEADERS, 'content-type': 'text/plain; charset=utf-8' });
      res.end('Page réservée au réseau de la maison.\n\nDepuis le PC du serveur : http://localhost:' + config.port + '/admin\nPour l’ouvrir d’ailleurs : activer « Accès de l’extérieur » dans les réglages de la page.');
      return;
    }
    if (req.method === 'GET' && Object.hasOwn(FILES, url.pathname)) {
      const [file, type] = FILES[url.pathname];
      res.writeHead(200, { ...HEADERS, 'content-type': type });
      fs.createReadStream(path.join(pages, file)).pipe(res);
      return;
    }
    const name = /^\/admin\/api\/([a-z_]+)$/.exec(url.pathname)?.[1];
    if (!name) { res.writeHead(404, HEADERS).end(); return; }
    // Seule notre page peut appeler : un autre site ne peut pas mettre cet en-tête
    if (req.method !== 'POST' || req.headers['x-pb-admin'] !== '1') throw new Refus('Demande refusée', 405);
    const m = await readBody(req, name === 'import' && logged(req) ? 6_000_000 : 200_000);

    if (name === 'hello') return json(res, 200, { ok: true, logged: logged(req), setup: !settings.hash, self: who.self });
    if (name === 'setup' || name === 'login') {
      const key = `admin:${who.ip}`;
      if (blocked(key) || (!who.home && blocked('admin:dehors'))) throw new Refus('Trop d’essais : réessaie dans un quart d’heure', 429);
      if (checking >= 2) throw new Refus('Réessaie dans un instant', 429);
      if (name === 'setup') {
        if (settings.hash) throw new Refus('Le mot de passe existe déjà');
        if (!who.self) throw new Refus('La première fois, ouvre la page sur le PC du serveur', 403);
        await setPassword(m.password);
      } else if (!settings.hash || !(await check(m.password))) {
        failed(key);
        if (!who.home) failed('admin:dehors'); // beaucoup d'adresses différentes : tout l'extérieur est bloqué
        console.warn(`[admin] mot de passe refusé (${who.ip})`);
        throw new Refus('Mauvais mot de passe', 401);
      }
      openSession(res, who);
      console.log(`[admin] connexion (${who.ip})`);
      return json(res, 200, { ok: true });
    }
    if (!logged(req)) throw new Refus('Connecte-toi', 401);
    if (name === 'logout') { sessions.delete(sha(cookieOf(req))); return json(res, 200, { ok: true }); }
    if (!Object.hasOwn(api, name)) throw new Refus('Action inconnue', 404);
    json(res, 200, { ok: true, ...(await api[name](m, ctx)) });
  } catch (e) {
    if (res.headersSent) { res.destroy(); return; }
    if (e instanceof Refus) return json(res, e.status, { ok: false, msg: e.message });
    if (e instanceof BadInput) return json(res, 400, { ok: false, msg: e.message });
    if (e.code === '42P01') return json(res, 409, { ok: false, msg: 'Table absente de la base : lance le fichier SQL qui manque (voir Réglages)' });
    console.error('[admin]', url.pathname, e);
    json(res, 500, { ok: false, msg: e.code === 'NO_DB' || /ECONN|connect/i.test(e.message) ? 'La base de données ne répond pas' : 'Erreur du serveur (voir le journal)' });
  }
}

async function check(pw) {
  checking++;
  try { return await passwordOk(pw, settings.hash); } finally { checking--; }
}

async function setPassword(pw) {
  if (typeof pw !== 'string' || [...pw].length < 8) throw new Refus('Mot de passe : 8 caractères minimum');
  if ([...pw].length > 64) throw new Refus('Mot de passe trop long');
  save({ hash: await hashPassword(pw) });
}
function save(patch) {
  try { settings.save(patch); } catch (e) {
    console.error('[admin] admin.json', e.message);
    throw new Refus('Impossible d’écrire admin.json dans le dossier de PartyBroc', 500);
  }
}

// ------------------------------------------------------------ outils
const readJson = (f) => { try { return JSON.parse(fs.readFileSync(f, 'utf8')); } catch { return null; } };
const siteVersion = () => { const v = readJson(path.join(path.resolve(config.webDir), 'version.json')); return v ? `${v.version}+${v.build_number}` : null; };
const codeVersion = () => { try { return /^version:\s*(\S+)/m.exec(fs.readFileSync(path.join(root, 'app/pubspec.yaml'), 'utf8'))?.[1] ?? null; } catch { return null; } };

const int = (v, min, max) => { const n = Number(v); if (!Number.isInteger(n) || n < min || n > max) throw new Refus('Valeur incorrecte'); return n; };
const permName = (v) => { const c = permCode(v); if (!isPermCode(c)) throw new Refus('Nom de salon incorrect'); return c; };

function liveRoom(rooms, code) {
  const r = rooms.get(code);
  if (!r || r.closed) throw new Refus('Ce salon n’est plus ouvert');
  return r;
}
function kick(room, pid) {
  const p = room.players.get(pid) ?? room.bench.get(pid);
  if (!p) return;
  room.bench.delete(pid);
  room.removePlayer(pid);
  if (p.ws) { send(p.ws, { t: 'kicked' }); p.ws.ctx = {}; }
}
// Changer les scores ou les joueurs d'un salon : pas pendant une partie, elle les réécrirait à la fin
function quiet(rooms, code) {
  const r = rooms.get(code);
  if (r && (r.game || r.starting || r.soiree)) throw new Refus('Une partie est en cours dans ce salon : attends la fin ou arrête-la');
  return r;
}
async function memberOf(code, id) {
  const r = await db.run('select member_id, name, score::int as score from pb.pb_room_members where code = $1 and member_id = $2', [code, String(id)]);
  if (!r.rowCount) throw new Refus('Ce joueur n’existe plus');
  return r.rows[0];
}

// Fichiers SQL et la table (ou le contenu) qui prouve qu'ils ont été lancés
const SQL_FILES = [['01_schema', 'pb_games'], ['02_quiz', 'pb_quiz_questions'], ['03_quidenous', 'pb_qdn_prompts'], ['04_droles', 'pb_drl_prompts'], ['05_dessin', 'pb_dessin_words'],
  ['06_salons', 'pb_rooms'], ['07_justeprix', 'pb_jp_items'], ['08_quiadit', 'pb_qad_prompts'], ['09_vraifaux', 'pb_vf_statements'], ['10_stats', 'pb_room_stats'],
  ['11_quiadit_plus', 'pb_qad_prompts', 61], ['12_rebus', 'pb_rebus'], ['13_quiz_plus', 'pb_quiz_questions', 200], ['14_expressions', 'pb_expressions'], ['15_jours', 'pb_room_days'],
  ['16_loto_expressions', 'pb_loto_nicks'], ['17_mimes', 'pb_mime_words'], ['18_admin', 'pb_selon_prompts'],
  ['19_malcolm', 'pb_quiz_questions', 1, "category = 'Malcolm'"],
  ['20_themes', 'pb_quiz_questions', 300, "category in ('Années 90-2000', 'Disney / Pixar')"]];

async function sqlFiles() {
  const r = await db.run("select table_name from information_schema.tables where table_schema = 'pb'");
  const have = new Set(r.rows.map((x) => x.table_name));
  const out = [];
  for (const [file, t, min, where] of SQL_FILES) {
    let ok = have.has(t);
    if (ok && min) ok = (await db.run(`select count(*)::int as n from pb.${t}${where ? ` where ${where}` : ''}`)).rows[0].n >= min;
    out.push({ file: `${file}.sql`, ok });
  }
  return out;
}

const lastMsg = { id: 0 };
const titleOf = (id) => { const g = gameById(id); return g ? { title: g.title, emoji: g.emoji } : { title: id, emoji: '🎲' }; };

// ------------------------------------------------------------ joueurs
// Un joueur = un membre d'un salon permanent (« m:SALON:id »), ou un pseudo des salons normaux (« n:lea »,
// accents et majuscules ignorés : l'identifiant y change à chaque soirée).
const KEY = `case when m.member_id is not null then 'm:' || p.code || ':' || pp.player_id else 'n:' || ${plain('pp.name')} end`;
const SEEN = `pb.pb_party_players pp join pb.pb_parties p on p.id = pp.party_id left join pb.pb_room_members m on m.code = p.code and m.member_id = pp.player_id`;
// Une ligne par joueur et par partie, avec sa place (robots compris dans le classement)
const PLAYED = `res as (
    select g.id, g.game, g.party_id, g.started_at, g.ended_at, x->>'pid' as pid, coalesce((x->>'score')::float8, 0) as score,
           rank() over (partition by g.id order by coalesce((x->>'score')::float8, 0) desc) as rk, count(*) over (partition by g.id) as nb
    from pb.pb_games g cross join lateral jsonb_array_elements(g.results) x),
  played as (
    select r.*, ${KEY} as key, pp.name, p.code, extract(epoch from r.ended_at - r.started_at)::float8 as sec, (r.rk = 1 and r.score > 0) as won
    from res r join ${SEEN} on pp.party_id = r.party_id and pp.player_id = r.pid)`;
const sumOf = (r) => ({ games: r?.games ?? 0, wins: r?.wins ?? 0, points: r?.points ?? 0, sec: r?.sec ?? 0 });

function onlineNow(rooms) {
  const on = new Map();
  for (const r of rooms.rooms.values()) {
    if (r.closed) continue;
    for (const p of r.players.values()) if (!p.bot && p.connected) on.set(r.perm ? `m:${r.code}:${p.pid}` : `n:${plainJs(p.name)}`, r.code);
  }
  return on;
}

// Une valeur de réglage vient d'une liste : on la retrouve par son texte (nombre ou mot)
function optionValue(game, key, v) {
  const g = gameById(game);
  const o = g && Object.hasOwn(g.options ?? {}, key) ? g.options[key] : null;
  if (!o) throw new Refus('Réglage inconnu');
  const val = o.values.find((x) => String(x) === String(v));
  if (val === undefined) throw new Refus('Valeur incorrecte');
  return { o, val };
}

const playlistList = () => settings.playlists.map(({ id, name, title, mix, playable }) => ({ id, name, title, mix, playable }));
function savePlaylists(playlists, rooms) {
  save({ playlists });
  refreshPlaylists();
  // Salons ouverts : une playlist disparue laisse la place au réglage par défaut
  const o = gameById('blindtest').options.playlist;
  for (const r of rooms.rooms.values()) {
    if (r.closed) continue;
    if (!BT_CHOICES.includes(r.options.blindtest.playlist)) r.options.blindtest.playlist = settings.optionOf('blindtest', 'playlist', o);
    r.broadcast();
  }
}

// ------------------------------------------------------------ actions
const api = {
  // ---- 1. accueil ----
  async home(m, { rooms }) {
    const list = [...rooms.rooms.values()].filter((r) => !r.closed).map((r) => {
      let shown = null;
      try { shown = r.game ? shownBy(r.game.publicState()) : null; } catch { /* jeu entre deux étapes */ }
      return {
        code: r.code, perm: r.perm, tvs: r.tvs.size, openedAt: r.createdAt, hostPid: r.hostPid,
        game: r.game ? { title: gameById(r.gameId)?.title ?? r.gameId, since: r.gameStartedAt, phase: r.game.phase ?? '' } : null,
        soiree: r.soiree ? { step: r.soiree.step, index: r.soiree.index, total: r.soiree.games.length } : null,
        shown,
        players: [...r.players.values(), ...r.bench.values()].map((p) => ({ pid: p.pid, name: p.name, emoji: p.emoji, connected: p.connected, bot: !!p.bot, score: p.score })),
      };
    }).sort((a, b) => b.players.length - a.players.length || a.code.localeCompare(b.code));
    return {
      rooms: list, now: Date.now(), upSince: Date.now() - Math.round(process.uptime() * 1000),
      db: db.enabled() ? await db.check() : null, site: siteVersion(), code: codeVersion(), node: process.version,
      memory: Math.round(process.memoryUsage().rss / 1048576),
      errors: journal(5, true),
    };
  },
  room_close: async (m, { rooms }) => { const r = liveRoom(rooms, m.code); console.log(`[admin] ${r.code} : fermé`); await rooms.close(r); },
  room_stop: async (m, { rooms }) => {
    const r = liveRoom(rooms, m.code);
    if (r.soiree) r.soiree.games = r.soiree.games.slice(0, r.soiree.index + 1);
    if (r.game) {
      let results = [];
      try { results = r.game.results(); } catch (e) { console.error('[admin] résultats perdus', e); }
      r.endGame(results);
    }
    if (r.soiree) r.soireeEnd();
    console.log(`[admin] ${r.code} : partie arrêtée`);
  },
  room_kick: async (m, { rooms }) => { const r = liveRoom(rooms, m.code); kick(r, String(m.pid)); r.broadcast(); },
  room_host: async (m, { rooms }) => {
    const r = liveRoom(rooms, m.code);
    const p = r.players.get(String(m.pid));
    if (!p || p.bot || !p.ws) throw new Refus('Ce joueur ne peut pas être hôte');
    r.hostPid = p.pid;
    r.broadcast();
  },
  // Bulle sur les écrans (même message que l'ancien chat : marche avec toutes les versions de l'appli TV)
  tv_message: async (m, { rooms }) => {
    const text = String(m.text ?? '').replace(/[\u0000-\u001f\u007f]/g, ' ').replace(/\s+/g, ' ').trim();
    if (!text || [...text].length > 120) throw new Refus('Message : 1 à 120 caractères');
    let screens = 0;
    lastMsg.id = Math.max(lastMsg.id + 1, Date.now());
    for (const r of rooms.rooms.values()) {
      if (r.closed || (m.code && r.code !== m.code)) continue;
      r.sendTo('tv', { t: 'chat', id: lastMsg.id, pid: 'admin', name: 'Message', emoji: '📢', color: 2, text, at: Date.now() });
      screens += r.tvs.size;
    }
    if (!screens) throw new Refus('Aucun écran TV connecté');
    return { screens };
  },

  // ---- joueurs ----
  async players(m, { rooms }) {
    const seen = (await db.run(`select key, count(*)::int as parties, min(at) as first, max(at) as last, (array_agg(name order by at desc))[1] as name
                                from (select ${KEY} as key, pp.name, pp.joined_at as at from ${SEEN}) x group by key`)).rows;
    const won = new Map((await db.run(`with ${PLAYED} select key, count(*)::int as games, count(*) filter (where won)::int as wins, sum(score)::float8 as points,
                                         coalesce(sum(sec), 0)::float8 as sec, max(ended_at) as last from played group by key`)).rows.map((r) => [r.key, r]));
    const members = (await db.run(`select 'm:' || code || ':' || member_id as key, code, name, emoji, score::float8 as total, created_at as first, last_seen_at as last from pb.pb_room_members`)).rows;
    const on = onlineNow(rooms);
    const out = new Map(seen.map((r) => [r.key, { ...r, emoji: '', code: null }]));
    for (const p of members) {
      const o = out.get(p.key);
      out.set(p.key, { parties: 0, ...o, ...p, first: o && o.first < p.first ? o.first : p.first, last: o && o.last > p.last ? o.last : p.last });
    }
    return { players: [...out.values()].map((p) => ({ ...p, ...sumOf(won.get(p.key)), online: on.get(p.key) ?? null }))
      .sort((a, b) => !!b.online - !!a.online || b.games - a.games || new Date(b.last) - new Date(a.last)) };
  },

  async player(m, { rooms }) {
    const key = String(m.key ?? '');
    const seen = (await db.run(`select count(*)::int as parties, min(pp.joined_at) as first, max(pp.joined_at) as last, (array_agg(pp.name order by pp.joined_at desc))[1] as name,
                                  array_agg(distinct pp.name) as names from ${SEEN} where ${KEY} = $1`, [key])).rows[0];
    const [, code, id] = /^m:([A-Z]+):(.+)$/.exec(key) ?? [];
    const mem = code ? (await db.run(`select code, member_id as id, name, emoji, score::float8 as total, created_at as first, last_seen_at as last
                                      from pb.pb_room_members where code = $1 and member_id = $2`, [code, id])).rows[0] : null;
    if (!mem && !seen.parties) throw new Refus('Ce joueur n’existe plus');
    const games = (await db.run(`with ${PLAYED} select game, count(*)::int as n, count(*) filter (where won)::int as wins, max(score)::float8 as best, avg(score)::float8 as avg,
                                   sum(score)::float8 as points, avg(rk)::float8 as rank, coalesce(sum(sec), 0)::float8 as sec, max(ended_at) as last
                                 from played where key = $1 group by game order by n desc, game`, [key])).rows;
    const recent = (await db.run(`with ${PLAYED} select game, ended_at as at, code, score, rk::int as rank, nb::int as nb, won from played where key = $1 order by id desc limit 30`, [key])).rows;
    // Journées de jeu : elles changent à 6 h, comme les scores du jour
    const days = (await db.run(`with ${PLAYED} select ((ended_at at time zone 'Europe/Paris') - interval '6 hours')::date::text as day, count(*)::int as games,
                                  count(*) filter (where won)::int as wins, sum(score)::float8 as points from played where key = $1 group by 1 order by 1 desc limit 30`, [key])).rows;
    // Contre qui il joue : parties ensemble, et qui finit devant
    const rivals = (await db.run(`with ${PLAYED} select b.key, (array_agg(b.name order by b.id desc))[1] as name, count(*)::int as n,
                                    count(*) filter (where a.score > b.score)::int as ahead, count(*) filter (where a.score < b.score)::int as behind
                                  from played a join played b on b.id = a.id and b.key <> a.key where a.key = $1 group by b.key order by n desc, name limit 12`, [key])).rows;
    const all = games.reduce((s, g) => ({ games: s.games + g.n, wins: s.wins + g.wins, points: s.points + g.points, sec: s.sec + g.sec }), { games: 0, wins: 0, points: 0, sec: 0 });
    return {
      key, name: mem?.name ?? seen.name, emoji: mem?.emoji ?? '', code: mem?.code ?? null, total: mem?.total ?? null,
      names: (seen.names ?? []).filter((x) => x !== (mem?.name ?? seen.name)), parties: seen.parties,
      first: [seen.first, mem?.first].filter(Boolean).sort((a, b) => a - b)[0] ?? null, last: [seen.last, mem?.last].filter(Boolean).sort((a, b) => b - a)[0] ?? null,
      online: onlineNow(rooms).get(key) ?? null, ...all,
      byGame: games.map((g) => ({ ...g, ...titleOf(g.game) })), recent: recent.map((g) => ({ ...g, ...titleOf(g.game) })), days: days.reverse(), rivals,
    };
  },

  // ---- 2. questions ----
  content: async () => ({ lists: await content.summary() }),
  content_list: async (m) => content.list(m.key, {
    q: String(m.q ?? '').slice(0, 200), page: int(m.page ?? 0, 0, 10000), state: String(m.state ?? 'all'), category: String(m.category ?? ''),
  }),
  content_save: async (m) => ({ id: await content.save(m.key, m.id ? int(m.id, 1, 2 ** 31 - 1) : null, m.row) }),
  content_active: async (m) => { await content.active(m.key, int(m.id, 1, 2 ** 31 - 1), m.on === true); },
  content_delete: async (m) => { await content.remove(m.key, int(m.id, 1, 2 ** 31 - 1)); },
  content_bulk: async (m) => content.bulk(m.key, m.text),
  export: async () => ({ data: await content.exportAll() }),
  import: async (m) => content.importAll(m.data),

  // ---- 3. salons permanents ----
  async perms(m, { rooms }) {
    const day = partyDay();
    const list = (await db.run(`select code, created_at, last_used_at, (select count(*)::int from pb.pb_room_screens s where s.code = r.code) as screens
                                from pb.pb_rooms r order by last_used_at desc nulls last`)).rows;
    const mem = (await db.run(`select code, member_id as id, name, emoji, score::float8 as score, games, last_seen_at as seen, token_hash is not null as phone
                               from pb.pb_room_members order by score desc, name`)).rows;
    const days = (await db.run('select code, member_id as id, score::float8 as score from pb.pb_room_days where day = $1', [day])).rows;
    const today = new Map(days.map((d) => [`${d.code}/${d.id}`, d.score]));
    return {
      rooms: list.map((r) => {
        const live = rooms.get(r.code);
        return { ...r, open: !!live, playing: !!live?.game,
          members: mem.filter((x) => x.code === r.code).map(({ code, ...x }) => ({ ...x, today: today.get(`${code}/${x.id}`) ?? 0, here: !!live?.players.get(x.id)?.connected })) };
      }),
    };
  },
  async perm_create(m) {
    const code = permName(m.code);
    let hash;
    try { hash = await hashPassword(checkPassword(m.password)); } catch (e) { throw new Refus(e.message); }
    const n = (await db.run('select count(*)::int as n from pb.pb_rooms')).rows[0].n;
    if (n >= config.maxPermRooms) throw new Refus(`${config.maxPermRooms} salons permanents au maximum`);
    const r = await db.run('insert into pb.pb_rooms (code, pass_hash) values ($1, $2) on conflict do nothing', [code, hash]);
    if (!r.rowCount) throw new Refus('Ce nom de salon est déjà pris');
    console.log(`[admin] ${code} créé (permanent)`);
    return { code };
  },
  async perm_password(m) {
    const code = permName(m.code);
    let hash;
    try { hash = await hashPassword(checkPassword(m.password)); } catch (e) { throw new Refus(e.message); }
    await db.tx(async (c) => {
      const r = await c.query('update pb.pb_rooms set pass_hash = $2 where code = $1', [code, hash]);
      if (!r.rowCount) throw new Refus('Ce salon n’existe plus');
      if (m.forget === true) { // tout le monde devra retaper le mot de passe
        await c.query('update pb.pb_room_members set token_hash = null where code = $1', [code]);
        await c.query('delete from pb.pb_room_screens where code = $1', [code]);
      }
    });
    console.log(`[admin] ${code} : mot de passe changé`);
  },
  async perm_delete(m, { rooms }) {
    const code = permName(m.code);
    if (permCode(m.confirm) !== code) throw new Refus('Écris le nom du salon pour confirmer');
    const live = rooms.get(code);
    if (live) await rooms.close(live);
    await db.run('delete from pb.pb_rooms where code = $1', [code]);
    console.log(`[admin] ${code} : supprimé`);
  },
  async perm_reset(m, { rooms }) {
    const code = permName(m.code);
    const live = quiet(rooms, code);
    const all = m.what === 'all';
    if (!all && m.what !== 'day') throw new Refus('Choisis quoi remettre à zéro');
    await db.tx(async (c) => {
      const day = partyDay();
      if (all) {
        await c.query('update pb.pb_room_members set score = 0, games = 0 where code = $1', [code]);
        await c.query('delete from pb.pb_room_stats where code = $1', [code]);
        await c.query('delete from pb.pb_room_days where code = $1', [code]);
      } else {
        // Les points d'aujourd'hui sortent aussi du total
        await c.query(`update pb.pb_room_members m set score = greatest(0, m.score - d.score), games = greatest(0, m.games - d.games)
                       from pb.pb_room_days d where d.code = m.code and d.member_id = m.member_id and d.day = $2 and m.code = $1`, [code, day]);
        await c.query('delete from pb.pb_room_days where code = $1 and day = $2', [code, day]);
      }
    });
    if (live) {
      for (const p of live.players.values()) { if (!p.bot && p.total !== undefined) p.total = all ? 0 : Math.max(0, p.total - p.score); p.score = 0; }
      live.lastTeams = null;
      live.broadcast();
    }
    console.log(`[admin] ${code} : scores remis à zéro (${all ? 'tout' : 'aujourd’hui'})`);
  },
  async member_rename(m, { rooms }) {
    const code = permName(m.code), name = cleanName(m.name);
    if (!name) throw new Refus('Choisis un pseudo');
    const p = await memberOf(code, m.id);
    const live = rooms.get(code);
    const others = (await db.run('select name from pb.pb_room_members where code = $1 and member_id <> $2', [code, p.member_id])).rows;
    const k = (s) => s.normalize('NFKD').replace(/\p{M}/gu, '').toLowerCase().replace(/\s/g, '');
    if (others.some((o) => k(o.name) === k(name)) || live?.nameTaken(name, p.member_id)) throw new Refus('Ce pseudo est déjà pris (pour réunir deux joueurs : « Fusionner »)');
    await db.run('update pb.pb_room_members set name = $3 where code = $1 and member_id = $2', [code, p.member_id, name]);
    const lp = live?.players.get(p.member_id);
    if (lp) { lp.name = name; live.broadcast(); }
  },
  async member_remove(m, { rooms }) {
    const code = permName(m.code), p = await memberOf(code, m.id), live = quiet(rooms, code);
    if (live) { kick(live, p.member_id); live.broadcast(); }
    await db.run('delete from pb.pb_room_members where code = $1 and member_id = $2', [code, p.member_id]);
    console.log(`[admin] ${code} : ${p.name} retiré`);
  },
  // « from » disparaît, tous ses points et parties vont à « to »
  async member_merge(m, { rooms }) {
    const code = permName(m.code), live = quiet(rooms, code);
    const a = await memberOf(code, m.from), b = await memberOf(code, m.to);
    if (a.member_id === b.member_id) throw new Refus('Choisis deux joueurs différents');
    if (live) kick(live, a.member_id);
    const arg = [code, a.member_id, b.member_id];
    const sums = await db.tx(async (c) => {
      await c.query(`insert into pb.pb_room_stats (code, member_id, game, played, wins, best, total)
                     select code, $3, game, played, wins, best, total from pb.pb_room_stats where code = $1 and member_id = $2
                     on conflict (code, member_id, game) do update set played = pb_room_stats.played + excluded.played, wins = pb_room_stats.wins + excluded.wins,
                       best = greatest(pb_room_stats.best, excluded.best), total = pb_room_stats.total + excluded.total`, arg);
      await c.query(`insert into pb.pb_room_days (code, member_id, day, score, games, wins)
                     select code, $3, day, score, games, wins from pb.pb_room_days where code = $1 and member_id = $2
                     on conflict (code, member_id, day) do update set score = pb_room_days.score + excluded.score, games = pb_room_days.games + excluded.games,
                       wins = pb_room_days.wins + excluded.wins`, arg);
      const r = await c.query(`update pb.pb_room_members b set score = b.score + a.score, games = b.games + a.games
                               from pb.pb_room_members a where a.code = $1 and a.member_id = $2 and b.code = $1 and b.member_id = $3 returning b.score::float8 as score`, arg);
      await c.query('delete from pb.pb_room_members where code = $1 and member_id = $2', arg.slice(0, 2));
      // L'historique suit aussi, sauf les soirées où les deux étaient présents
      const moved = (await c.query(`update pb.pb_party_players a set player_id = $3 from pb.pb_parties p where p.id = a.party_id and p.code = $1 and a.player_id = $2
                                      and not exists (select 1 from pb.pb_party_players b where b.party_id = a.party_id and b.player_id = $3) returning a.party_id`, arg)).rows.map((x) => x.party_id);
      await c.query(`update pb.pb_games g set results = (select jsonb_agg(case when x->>'pid' = $2 then x || jsonb_build_object('pid', $3::text) else x end order by i)
                                                         from jsonb_array_elements(g.results) with ordinality t(x, i))
                     where g.party_id = any($1::bigint[]) and g.results @> jsonb_build_array(jsonb_build_object('pid', $2::text))`, [moved, a.member_id, b.member_id]);
      return r.rows[0];
    });
    const lp = live?.players.get(b.member_id);
    if (lp) { lp.total = sums.score; lp.score = await db.memberDay(code, b.member_id, live.day); }
    live?.broadcast();
    console.log(`[admin] ${code} : ${a.name} fusionné dans ${b.name}`);
  },

  // ---- 4. statistiques ----
  async stats(m) {
    const days = int(m.days ?? 0, 0, 3650);
    const since = days ? `where g.started_at > now() - make_interval(days => ${days})` : '';
    const title = titleOf;
    const games = (await db.run(`select game, count(*)::int as n, avg(extract(epoch from ended_at - started_at))::float8 as sec, max(ended_at) as last
                                 from pb.pb_games g ${since} group by game order by n desc, game`)).rows;
    const tot = (await db.run(`select count(*)::int as games, count(distinct party_id)::int as parties,
                                 coalesce(sum(extract(epoch from ended_at - started_at)), 0)::float8 as sec from pb.pb_games g ${since}`)).rows[0];
    // Vainqueur : le meilleur score de la partie (les robots ne sont pas dans pb_party_players)
    const recent = (await db.run(`select g.id, g.game, g.ended_at as at, extract(epoch from g.ended_at - g.started_at)::float8 as sec, p.code,
                                    jsonb_array_length(g.results) as players, w.name as winner, (x.r->>'score')::float8 as score
                                  from pb.pb_games g join pb.pb_parties p on p.id = g.party_id
                                  left join lateral (select r from jsonb_array_elements(g.results) r order by (r->>'score')::float8 desc limit 1) x on true
                                  left join pb.pb_party_players w on w.party_id = g.party_id and w.player_id = x.r->>'pid'
                                  ${since} order by g.id desc limit 40`)).rows;
    const best = (await db.run(`select distinct on (g.game) g.game, w.name, (r->>'score')::float8 as score, g.ended_at as at, p.code
                                from pb.pb_games g join pb.pb_parties p on p.id = g.party_id cross join lateral jsonb_array_elements(g.results) r
                                join pb.pb_party_players w on w.party_id = g.party_id and w.player_id = r->>'pid'
                                ${since} order by g.game, (r->>'score')::float8 desc, g.ended_at`)).rows;
    const played = new Set(games.map((g) => g.game));
    return {
      total: tot,
      games: games.map((g) => ({ ...g, ...title(g.game) })),
      never: GAMES.filter((g) => !played.has(g.id)).map((g) => ({ title: g.title, emoji: g.emoji })),
      recent: recent.map((g) => ({ ...g, ...title(g.game) })),
      best: best.filter((g) => g.score > 0).map((g) => ({ ...g, ...title(g.game) })),
    };
  },

  // ---- 5. Loto ----
  async loto(m) {
    const rooms = (await db.run('select code from pb.pb_rooms order by last_used_at desc nulls last')).rows.map((r) => r.code);
    if (!rooms.length) return { rooms, code: null, list: [] };
    const code = m.code ? permName(m.code) : rooms[0];
    const own = Object.fromEntries((await db.run('select n, text from pb.pb_loto_nicks where code = $1', [code])).rows.map((r) => [r.n, r.text]));
    return { rooms, code, list: Array.from({ length: 90 }, (_, i) => {
      const n = i + 1, def = NICKNAMES[n] ?? '';
      return { n, def, text: own[n] ?? def, custom: own[n] !== undefined };
    }) };
  },
  async loto_set(m) {
    const code = permName(m.code), n = int(m.n, 1, 90);
    const text = m.reset === true ? null : String(m.text ?? '').replace(/[\u0000-\u001f\u007f<>]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 60);
    if (!(await db.setLotoNick(code, n, text))) throw new Refus('Impossible d’enregistrer (base de données)');
  },

  // ---- 6. réglages ----
  async config() {
    return {
      remote: settings.remote,
      sql: db.enabled() ? await sqlFiles().catch(() => null) : null,
      tmdb: !!process.env.PB_TMDB_KEY || fs.existsSync(path.join(root, 'tmdb.key')),
      journal: journal(200),
    };
  },
  // ---- jeux : proposés ou non, réglages de départ, playlists ----
  async games() {
    return {
      games: GAMES.map((g) => ({ id: g.id, title: g.title, emoji: g.emoji, cat: g.cat, on: !settings.isHidden(g.id),
        options: Object.entries(g.options ?? {}).map(([key, o]) => ({ key, label: o.label, values: o.values, def: o.def, value: settings.optionOf(g.id, key, o) })) })),
      playlists: playlistList(), builtin: BT_PLAYLISTS.map((p) => p.name),
    };
  },
  async game_default(m, { rooms }) {
    const { o, val } = optionValue(m.id, m.key, m.value);
    const mine = { ...settings.options[m.id] };
    if (val === o.def) delete mine[m.key]; else mine[m.key] = val;
    const options = { ...settings.options, [m.id]: mine };
    if (!Object.keys(mine).length) delete options[m.id];
    save({ options });
    // Aussi dans les salons déjà ouverts, sauf en pleine partie
    for (const r of rooms.rooms.values()) {
      if (r.closed || r.game || r.starting) continue;
      r.options[m.id][m.key] = val;
      r.broadcast();
    }
  },
  async playlist_check(m) {
    const id = await playlistId(m.link);
    if (!id) throw new Refus('Ce n’est pas une playlist Deezer : colle l’adresse de la page, ex. https://www.deezer.com/fr/playlist/867825522');
    let info;
    try { info = await playlistInfo(id); } catch (e) {
      throw new Refus(/Deezer \d|Deezer :/.test(e.message) ? 'Deezer ne trouve pas cette playlist (elle doit être publique)' : 'Deezer ne répond pas, réessaie dans un instant');
    }
    return { id, ...info };
  },
  async playlist_add(m, ctx) {
    const name = String(m.name ?? '').replace(/[\u0000-\u001f\u007f]/g, ' ').replace(/\s+/g, ' ').trim();
    if (!name || [...name].length > 24) throw new Refus('Nom : 1 à 24 caractères');
    if (BT_CHOICES.some((x) => plainJs(x) === plainJs(name))) throw new Refus('Ce nom est déjà pris');
    if (settings.playlists.length >= 30) throw new Refus('30 playlists au maximum');
    const info = await api.playlist_check({ link: String(m.id) });
    if (settings.playlists.some((p) => p.id === info.id)) throw new Refus('Cette playlist est déjà ajoutée');
    if (info.playable < 13 || info.artists < 4) throw new Refus(`Seulement ${info.playable} musiques jouables de ${info.artists} artistes : il en faut 13, de 4 artistes au moins`);
    savePlaylists([...settings.playlists, { id: info.id, name, title: info.title, mix: m.mix !== false, playable: info.playable }], ctx.rooms);
    console.log(`[admin] playlist ajoutée : ${name}`);
    return info;
  },
  async playlist_mix(m, ctx) { savePlaylists(settings.playlists.map((p) => (p.id === m.id ? { ...p, mix: m.on === true } : p)), ctx.rooms); },
  async playlist_remove(m, ctx) { savePlaylists(settings.playlists.filter((p) => p.id !== m.id), ctx.rooms); },
  async game_show(m, { rooms }) {
    if (!gameById(m.id)) throw new Refus('Jeu inconnu');
    const hidden = new Set(settings.hidden);
    if (m.on === true) hidden.delete(m.id); else hidden.add(m.id);
    const first = GAMES.find((g) => !hidden.has(g.id));
    if (!first) throw new Refus('Garde au moins un jeu');
    save({ hidden: [...hidden] });
    for (const r of rooms.rooms.values()) {
      if (r.closed || r.starting) continue;
      if (!r.game && !r.soiree && hidden.has(r.selectedGame)) { r.selectedGame = first.id; r.showRules(false); }
      r.broadcast();
    }
  },
  async remote(m) { save({ remote: m.on === true }); console.log(`[admin] accès de l’extérieur ${m.on === true ? 'activé' : 'coupé'}`); },
  async password(m) {
    if (!(await passwordOk(m.old, settings.hash))) throw new Refus('L’ancien mot de passe n’est pas le bon');
    await setPassword(m.password);
    sessions.clear();
    return { again: true };
  },
};

export { CONTENT };
