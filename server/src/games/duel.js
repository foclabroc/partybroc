// Duel de dessin : à chaque duel, deux joueurs tirés au hasard dessinent chacun un mot
// différent (même difficulté), en même temps, côte à côte sur la TV. Les autres devinent
// sur leur téléphone, au choix à gauche ou à droite. Le dessin trouvé par le plus de
// joueurs gagne le duel (le plus vite en cas d'égalité). Tout le monde dessine une fois ;
// nombre impair : le dernier affronte un joueur déjà passé, tiré au hasard.
// Les noms des dessinateurs sont cachés (Joueur 1 / Joueur 2) jusqu'à la révélation :
// ils ne sont jamais dans publicState avant (`drawers` seulement en reveal / podium).
// Les traits passent par des messages directs `draw` avec `b` (0 = gauche, 1 = droite).
import { db } from '../db.js';
import { BaseGame, cleanText, fastTimings, fold, levenshtein, loadContent, shuffle } from './common.js';

export const DUEL = fastTimings({
  times: ['45 s', '60 s', '90 s'],
  defaultTime: '60 s',
  introMs: 7000,
  readyMs: 4000,
  revealMs: 9000,
  podiumMs: 25000,
  findBase: 100,
  findSpeed: 300,       // + jusqu'à 300 selon la rapidité
  drawerPerFind: 30,
  winPoints: 300,
  maxStrokes: 400,
  maxPointsPerStroke: 3000,
  maxWidth: 60,
  colors: 12,
});

// Sans base (tests, base en panne) : quelques mots pour jouer quand même
const SPARE = [
  ['chat', 1], ['maison', 1], ['soleil', 1], ['arbre', 1], ['voiture', 1], ['poisson', 1], ['fleur', 1], ['bateau', 1],
  ['girafe', 2], ['fusée', 2], ['château', 2], ['guitare', 2], ['parapluie', 2], ['escargot', 2], ['pingouin', 2], ['volcan', 2],
];

export class DuelGame extends BaseGame {
  static id = 'duel';

  static async create(room, opts, hooks) {
    const pids = shuffle([...room.players.values()].filter((p) => p.connected && !p.bot).map((p) => p.pid));
    if (pids.length < 3) throw new Error('Il faut au moins 3 joueurs');
    // Deux par deux ; nombre impair : le dernier affronte un joueur déjà passé
    const pairs = [];
    for (let i = 0; i + 1 < pids.length; i += 2) pairs.push([pids[i], pids[i + 1]]);
    if (pids.length % 2) {
      const last = pids[pids.length - 1];
      const other = pids[Math.floor(Math.random() * (pids.length - 1))];
      pairs.push(shuffle([last, other]));
    }
    let rows;
    if (db.enabled()) {
      rows = await loadContent(db, room, 'pb_dessin_words', 'word, difficulty', pairs.length * 4, 'Aucun mot à dessiner en base');
    } else {
      rows = shuffle(SPARE.map(([word, difficulty]) => ({ word, difficulty })));
    }
    // Deux mots de même difficulté par duel, sinon les plus proches
    const byDiff = new Map();
    for (const r of shuffle(rows)) {
      const d = Number(r.difficulty) || 1;
      if (!byDiff.has(d)) byDiff.set(d, []);
      byDiff.get(d).push(r.word);
    }
    const words = [];
    for (const list of [...byDiff.values()].sort((a, b) => b.length - a.length)) {
      for (let i = 0; i + 1 < list.length; i += 2) words.push([list[i], list[i + 1]]);
    }
    const left = shuffle(rows.map((r) => r.word));
    while (words.length < pairs.length) words.push([left[(words.length * 2) % left.length], left[(words.length * 2 + 1) % left.length]]);
    const time = parseInt(DUEL.times.includes(opts?.temps) ? opts.temps : DUEL.defaultTime, 10);
    return new DuelGame(room, pairs, shuffle(words).slice(0, pairs.length), time, hooks);
  }

  constructor(room, pairs, words, time, hooks) {
    super(room, hooks);
    this.pairs = pairs;
    this.words = words;
    this.drawMs = process.env.PB_FAST ? time * 100 : time * 1000;
    this.index = -1;
    this.podiumMs = DUEL.podiumMs;
    this.wins = new Map();     // pid -> duels gagnés
    this.history = [];         // duels finis : {drawers, words, found, winner}
  }

  get drawers() { return this.pairs[this.index] || []; }

  start() {
    this.schedule(DUEL.introMs, () => this.next());
  }

  next() {
    // Duel suivant ; un dessinateur parti : duel sauté
    do { this.index++; } while (this.index < this.pairs.length && !this.pairs[this.index].every((pid) => this.room.players.get(pid)?.connected));
    if (this.index >= this.pairs.length) return this.podium(DUEL.podiumMs);
    this.found = [new Map(), new Map()];   // pid -> temps (ms depuis le début)
    this.reachedAt = [[], []];             // temps où le n-ième devineur a trouvé
    this.strokes = [[], []];
    this.gains.clear();
    this.winner = null;
    this.phase = 'ready';
    for (const b of [0, 1]) this.hooks.emit({ t: 'draw', op: 'clear', b, turn: this.index });
    this.schedule(DUEL.readyMs, () => this.draw());
    this.changed();
  }

  draw() {
    this.phase = 'draw';
    this.startedAt = Date.now();
    this.schedule(this.drawMs, () => this.reveal());
    this.changed();
  }

  guessers() {
    return this.active().filter((p) => !p.bot && !this.drawers.includes(p.pid));
  }

  reveal() {
    if (this.phase !== 'draw') return;
    const n = [this.found[0].size, this.found[1].size];
    let w = null;
    if (n[0] !== n[1]) w = n[0] > n[1] ? 0 : 1;
    else if (n[0] > 0) {
      const t0 = this.reachedAt[0][n[0] - 1];
      const t1 = this.reachedAt[1][n[1] - 1];
      w = t0 === t1 ? null : t0 < t1 ? 0 : 1;
    }
    this.winner = w;
    if (w !== null) {
      const pid = this.drawers[w];
      this.addPoints(pid, DUEL.winPoints);
      this.wins.set(pid, (this.wins.get(pid) || 0) + 1);
    }
    this.history.push({ drawers: [...this.drawers], words: this.words[this.index], found: n, winner: w });
    this.phase = 'reveal';
    this.schedule(DUEL.revealMs, () => this.next());
    this.changed();
  }

  guess(p, b, raw) {
    const text = cleanText(raw, 30);
    if (!text) return;
    const word = this.words[this.index][b];
    const g = fold(text);
    const w = fold(word);
    if (g === w) {
      const t = Date.now() - this.startedAt;
      this.found[b].set(p.pid, t);
      this.reachedAt[b].push(t);
      const left = Math.max(0, 1 - t / this.drawMs);
      this.addPoints(p.pid, DUEL.findBase + Math.round((DUEL.findSpeed * left) / 10) * 10);
      this.addPoints(this.drawers[b], DUEL.drawerPerFind);
      this.hooks.sendTo(p.pid, { t: 'duel_found', b, word });
      if (this.allFound()) this.schedule(1200, () => this.reveal());
      this.changed();
      return;
    }
    const d = levenshtein(g, w);
    if (w.length >= 4 && d <= (w.length >= 8 ? 2 : 1)) {
      // Presque ! Seul celui qui l'a tapé le voit
      this.hooks.sendTo(p.pid, { t: 'dsn_close', text });
      return;
    }
    this.hooks.sendTo(p.pid, { t: 'duel_miss', b, text });
  }

  allFound() {
    const g = this.guessers();
    return g.length > 0 && g.every((x) => this.found[0].has(x.pid) && this.found[1].has(x.pid));
  }

  // ---- traits ----
  stroke(b, m) {
    if (!Number.isInteger(m.s) || !Array.isArray(m.p) || m.p.length < 2 || m.p.length % 2) return;
    const pts = m.p.map((v) => Math.max(0, Math.min(1000, Math.round(Number(v) || 0))));
    const list = this.strokes[b];
    let st = list.find((x) => x.s === m.s);
    if (!st) {
      if (list.length >= DUEL.maxStrokes) return;
      const c = Number.isInteger(m.c) ? ((m.c % DUEL.colors) + DUEL.colors) % DUEL.colors : 0;
      const w = Math.max(1, Math.min(DUEL.maxWidth, Math.round(Number(m.w) || 8)));
      st = { s: m.s, c, w, p: [] };
      list.push(st);
    }
    if (st.p.length + pts.length > DUEL.maxPointsPerStroke) return;
    st.p.push(...pts);
    this.hooks.emit({ t: 'draw', op: 'pts', b, turn: this.index, s: st.s, c: st.c, w: st.w, p: pts }, this.drawers[b]);
  }

  sync(target) {
    if (this.index < 0 || !this.strokes) return;
    for (const b of [0, 1]) this.hooks.sendTo(target, { t: 'draw', op: 'full', b, turn: this.index, strokes: this.strokes[b] });
  }

  onMessage(p, m) {
    if (m.t === 'drw_sync') return this.sync(p.pid);
    const b = this.drawers.indexOf(p.pid);
    if (b >= 0 && this.phase === 'draw') {
      if (m.t === 'drw_stroke') return this.stroke(b, m);
      if (m.t === 'drw_undo') {
        const st = this.strokes[b].pop();
        if (st) this.hooks.emit({ t: 'draw', op: 'undo', b, turn: this.index, s: st.s }, p.pid);
        return;
      }
      if (m.t === 'drw_clear') {
        this.strokes[b] = [];
        this.hooks.emit({ t: 'draw', op: 'clear', b, turn: this.index }, p.pid);
        return;
      }
    }
    if (m.t === 'duel_guess' && this.phase === 'draw' && b < 0 && (m.b === 0 || m.b === 1) && !this.found[m.b].has(p.pid)) {
      this.onPlayerJoin(p);
      return this.guess(p, m.b, m.text);
    }
    this.hostCommand(p, m, () => {
      if (this.phase === 'intro' || this.phase === 'reveal') this.next();
      else if (this.phase === 'ready') this.draw();
      else if (this.phase === 'draw') this.reveal();
    });
  }

  onTvMessage(m) {
    if (m.t === 'drw_sync') this.sync('tv');
  }

  onPlayerGone(p) {
    if ((this.phase === 'ready' || this.phase === 'draw') && this.drawers.includes(p.pid)) {
      // Un dessinateur s'en va : on révèle (ou on passe au duel suivant s'il n'avait pas commencé)
      if (this.phase === 'ready') this.next();
      else this.reveal();
    } else if (this.phase === 'draw' && this.allFound()) {
      this.schedule(1200, () => this.reveal());
    }
  }

  publicState() {
    const s = {
      ...this.base('duel'),
      index: this.index,
      duels: this.pairs.length,
      wins: Object.fromEntries(this.wins),
    };
    if (this.phase === 'draw' || this.phase === 'reveal') {
      // Qui a trouvé (jamais un dessinateur : ne trahit pas les noms)
      s.found = this.found.map((f) => [...f.keys()]);
      s.strokes = this.strokes.map((x) => x.length);
      s.letters = this.words[this.index].map((w) => [...w].filter((ch) => /[\p{L}\p{N}]/u.test(ch)).length);
      s.guessers = this.guessers().length;
    }
    if (this.phase === 'reveal') {
      s.drawers = this.drawers;
      s.words = this.words[this.index];
      s.winner = this.winner;
    }
    if (this.phase === 'podium') s.history = this.history;
    return s;
  }

  playerState(pid) {
    const r = this.ranking().find((x) => x.pid === pid);
    const b = this.index >= 0 && (this.phase === 'ready' || this.phase === 'draw' || this.phase === 'reveal') ? this.drawers.indexOf(pid) : -1;
    const words = this.index >= 0 ? this.words[this.index] : null;
    return {
      side: b >= 0 ? b : null,                                       // je dessine : 0 = Joueur 1, 1 = Joueur 2
      word: b >= 0 && words ? words[b] : null,
      found: this.found ? [this.found[0].has(pid), this.found[1].has(pid)] : [false, false],
      foundWords: this.found && words ? [this.found[0].has(pid) ? words[0] : null, this.found[1].has(pid) ? words[1] : null] : [null, null],
      gain: this.phase === 'reveal' ? (this.gains.get(pid) || 0) : null,
      score: r?.score ?? 0,
      rank: r?.rank ?? null,
      players: this.ranking().length,
      drawn: this.pairs.slice(0, Math.max(0, this.index)).some((pr) => pr.includes(pid)),
    };
  }
}
