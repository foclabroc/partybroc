// « Selon vous, qui… ? » (identifiant quidenous) : une question par manche, chacun vote pour un autre
// joueur (vote anonyme). Ceux qui votent comme la majorité marquent. On peut parier « Ce sera moi ! ».
// Les votes tombent un par un sur la TV (count), puis le résultat (reveal), et les titres à la fin (titres).
import { db } from '../db.js';
import { BaseGame, cleanText, fastTimings, fold, loadContent, shuffle } from './common.js';
import { LE_PLUS, NOEL } from './quidenous_data.js';

export const QDN = fastTimings({
  rounds: [5, 8, 12],
  defaultRounds: 8,
  themes: ['Le plus…', 'Noël', 'Susceptible de…', 'Mélange'],
  persos: ['Sans', 'Avec'],
  introMs: 6000,
  writeMs: 60000,
  voteMs: 20000,
  countStartMs: 700,    // avant le premier vote dévoilé
  countEndMs: 900,      // après le dernier
  revealMs: 7000,
  titresMs: 14000,
  podiumMs: 25000,
  majorityPoints: 100,  // tu as voté comme le groupe
  starPoints: 50,       // le plus désigné gagne aussi un peu (pour rire)
  betWin: 150,          // « Ce sera moi ! » et c'est bien toi
  betLose: 50,          // … et ce n'est pas toi (jamais sous zéro)
  minText: 5,
  maxText: 80,
});

// Un vote dévoilé toutes les … ms : plus vite s'il y a beaucoup de votes
export const stepMs = (n) => Math.round(Math.max(280, Math.min(750, 4500 / Math.max(1, n))) / (process.env.PB_FAST ? 10 : 1));

// « ronfle le plus fort » → question affichée + titre pour le bilan
export function question(tail) {
  return { prompt: `Qui ${tail} ?`, label: tail.replace(/^est /, '') };
}
// Anciennes questions en base : suite de « Qui est le plus susceptible de… »
export function classic(verb) {
  const de = /^[aeiouyéèêàâîôûh]/i.test(verb) ? 'd’' : 'de ';
  return { prompt: `Qui est le plus susceptible ${de}${verb} ?`, label: `pourrait ${verb}` };
}
// Question d'un joueur : on enlève « selon vous », « qui » et « ? » s'il les a écrits
export function perso(raw) {
  const t = cleanText(raw, QDN.maxText + 20)
    .replace(/^selon (vous|toi)[\s,…:.]*/i, '').replace(/^qui\s+/i, '').replace(/[\s?!.…]+$/, '').trim();
  const s = [...t].slice(0, QDN.maxText).join('');
  return [...s].length < QDN.minText ? null : s.charAt(0).toLowerCase() + s.slice(1);
}

// Questions d'un thème : celles de la base (sql/18_admin.sql, modifiables dans /admin), sinon celles du code
async function tails() {
  const rows = await db.randomContent('pb_selon_prompts', 'theme, prompt', 5000, []);
  const of = (theme, spare) => {
    const l = (rows ?? []).filter((r) => r.theme === theme).map((r) => r.prompt);
    return l.length ? l : spare;
  };
  return { plus: of('plus', LE_PLUS), noel: of('noel', NOEL) };
}

// n questions de la liste, sans répéter celles de la soirée
function pickLocal(room, list, n) {
  const used = (room.used.qdn_local ??= new Set());
  let free = list.filter((x) => !used.has(x));
  if (free.length < n) { for (const x of list) used.delete(x); free = [...list]; }
  const out = shuffle([...free]).slice(0, n);
  for (const x of out) used.add(x);
  return out.map(question);
}

export class QuiDeNousGame extends BaseGame {
  static id = 'quidenous';

  static async create(room, opts, hooks) {
    const n = QDN.rounds.includes(opts?.rounds) ? opts.rounds : QDN.defaultRounds;
    const theme = QDN.themes.includes(opts?.theme) ? opts.theme : QDN.themes[0];
    const fromDb = async (k) => (await loadContent(db, room, 'pb_qdn_prompts', 'prompt', k, 'Aucune question en base')).map((r) => classic(r.prompt));
    const { plus, noel: noelList } = await tails();
    let list;
    if (theme === 'Noël') list = pickLocal(room, noelList, n);
    else if (theme === 'Susceptible de…') list = await fromDb(n);
    else if (theme === 'Mélange') {
      const k = Math.floor(n / 3);
      const old = await fromDb(k).catch(() => []); // sans la base, on joue avec les questions du code
      const noel = pickLocal(room, noelList, k);
      list = shuffle([...old, ...noel, ...pickLocal(room, plus, n - old.length - noel.length)]);
    } else list = pickLocal(room, plus, n);
    return new QuiDeNousGame(room, list, hooks, { perso: opts?.perso === 'Avec' });
  }

  constructor(room, list, hooks, { perso = false } = {}) {
    super(room, hooks);
    this.list = list;
    this.withPerso = perso;
    this.written = new Map(); // pid -> question (l'auteur n'est jamais dévoilé)
    this.index = -1;
    this.votes = new Map();   // voteur -> cible
    this.bets = new Set();    // « Ce sera moi ! »
    this.drops = [];
    this.tally = [];
    this.winners = [];
    this.titles = [];         // [{ label, pids }]
    this.podiumMs = QDN.podiumMs;
  }

  start() {
    this.schedule(QDN.introMs, () => this.afterIntro());
  }

  afterIntro() {
    if (!this.withPerso) return this.next();
    this.phase = 'write';
    this.schedule(QDN.writeMs, () => this.endWrite());
    this.changed();
  }

  // Les questions des joueurs remplacent des questions du jeu (toutes sont posées)
  endWrite() {
    if (this.phase !== 'write') return;
    const seen = new Set();
    const mine = [...this.written.values()].filter((t) => !seen.has(fold(t)) && seen.add(fold(t))).map(question);
    const n = this.list.length;
    this.list = shuffle([...mine, ...this.list.slice(0, Math.max(0, n - mine.length))]);
    this.next();
  }

  next() {
    this.index++;
    if (this.index >= this.list.length) return this.showTitles();
    this.votes.clear();
    this.bets.clear();
    this.gains.clear();
    this.phase = 'vote';
    this.schedule(QDN.voteMs, () => this.count());
    this.changed();
  }

  // Dépouillement : les voix tombent une par une, la dernière est toujours pour (un des) plus désigné(s)
  count() {
    if (this.phase !== 'vote') return;
    const counts = new Map();
    for (const target of this.votes.values()) counts.set(target, (counts.get(target) || 0) + 1);
    this.tally = [...counts.entries()].map(([pid, count]) => ({ pid, count })).sort((a, b) => b.count - a.count);
    const top = this.tally[0]?.count || 0;
    this.winners = this.tally.filter((t) => t.count === top).map((t) => t.pid);
    if (!this.votes.size) return this.reveal();
    this.drops = shuffle([...this.votes.values()]);
    const i = this.drops.findLastIndex((pid) => this.winners.includes(pid));
    this.drops.push(this.drops.splice(i, 1)[0]);
    this.phase = 'count';
    this.schedule(QDN.countStartMs + this.drops.length * stepMs(this.drops.length) + QDN.countEndMs, () => this.reveal());
    this.changed();
  }

  reveal() {
    if (this.phase !== 'vote' && this.phase !== 'count') return;
    this.phase = 'reveal';
    for (const [voter, target] of this.votes) if (this.winners.includes(target)) this.addPoints(voter, QDN.majorityPoints);
    for (const w of this.winners) this.addPoints(w, QDN.starPoints);
    for (const pid of this.bets) {
      if (this.winners.includes(pid)) this.addPoints(pid, QDN.betWin);
      else this.addPoints(pid, -Math.min(QDN.betLose, this.scores.get(pid) || 0));
    }
    if (this.winners.length) this.titles.push({ label: this.list[this.index].label, pids: [...this.winners] });
    this.schedule(QDN.revealMs, () => this.next());
    this.changed();
  }

  showTitles() {
    if (!this.titles.length) return this.podium(QDN.podiumMs);
    this.phase = 'titres';
    this.schedule(QDN.titresMs, () => this.podium(QDN.podiumMs));
    this.changed();
  }

  checkAll() {
    const a = this.active();
    if (!a.length) return;
    if (this.phase === 'vote' && a.every((x) => this.votes.has(x.pid))) this.schedule(700, () => this.count());
    if (this.phase === 'write' && a.every((x) => this.written.has(x.pid))) this.schedule(1500, () => this.endWrite());
  }

  onMessage(p, m) {
    if (m.t === 'qdn_write') {
      if (this.phase !== 'write') return;
      const t = perso(m.text);
      if (!t) return;
      this.written.set(p.pid, t);
      this.checkAll();
      this.changed();
      return;
    }
    if (m.t === 'qdn_vote') {
      if (this.phase !== 'vote' || m.r !== this.index || this.votes.has(p.pid)) return;
      if (typeof m.pid !== 'string' || m.pid === p.pid || !this.room.players.has(m.pid)) return;
      this.votes.set(p.pid, m.pid);
      if (m.me === true) this.bets.add(p.pid);
      this.onPlayerJoin(p);
      this.checkAll();
      this.changed();
      return;
    }
    // Hôte : question gênante, on passe sans points ni titre
    if (m.t === 'qdn_drop' && p.pid === this.room.hostPid) {
      if (this.phase === 'vote') this.next();
      return;
    }
    this.hostCommand(p, m, () => {
      if (this.phase === 'intro') this.afterIntro();
      else if (this.phase === 'write') this.endWrite();
      else if (this.phase === 'vote') this.count();
      else if (this.phase === 'count') this.reveal();
      else if (this.phase === 'reveal') this.next();
      else if (this.phase === 'titres') this.podium(QDN.podiumMs);
    });
  }

  onPlayerGone() { this.checkAll(); }

  publicState() {
    const s = { ...this.base('quidenous'), index: this.index, count: this.list.length };
    if (this.phase === 'intro') s.perso = this.withPerso;
    if (this.phase === 'write') s.done = [...this.written.keys()];
    if (['vote', 'count', 'reveal'].includes(this.phase)) {
      s.prompt = this.list[this.index].prompt;
      s.voted = [...this.votes.keys()]; // qui a voté, jamais pour qui
    }
    if (this.phase === 'count') {
      s.drops = this.drops;
      s.startMs = QDN.countStartMs;
      s.stepMs = stepMs(this.drops.length);
    }
    if (this.phase === 'reveal') {
      s.tally = this.tally;
      s.winners = this.winners;
      s.votes = this.votes.size;
      s.bets = [...this.bets].map((pid) => ({ pid, ok: this.winners.includes(pid) }));
    }
    if (this.phase === 'titres') s.titles = this.titles;
    return s;
  }

  playerState(pid) {
    const r = this.ranking().find((x) => x.pid === pid);
    return {
      vote: this.votes.get(pid) ?? null,
      bet: this.bets.has(pid),
      text: this.phase === 'write' ? (this.written.get(pid) ?? null) : null,
      gain: this.phase === 'reveal' ? (this.gains.get(pid) || 0) : null,
      score: r?.score ?? 0,
      rank: r?.rank ?? null,
      players: this.ranking().length,
    };
  }
}
