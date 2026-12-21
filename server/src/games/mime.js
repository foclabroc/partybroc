// Mime express : chacun son tour, un joueur reçoit deux mots (un facile, un difficile),
// en choisit un et le mime devant tout le monde ; les autres tapent leurs réponses sur
// leur téléphone. Mots dans pb_mime_words (sql/17_mimes.sql), mots de secours sans base.
// Réponses souples (`norm`) : accents, petits mots (le, du, se, faire…) et pluriels ignorés,
// plus les autres réponses acceptées de la colonne `alts`.
import { db } from '../db.js';
import { BaseGame, cleanText, fastTimings, fold, levenshtein, loadContent, shuffle } from './common.js';

export const MIME = fastTimings({
  turns: [1, 2],
  defaultTurns: 1,
  times: ['45 s', '60 s', '90 s'],
  defaultTime: '60 s',
  modes: ['Tout le monde devine', 'Son équipe seulement'],
  introMs: 6000,
  chooseMs: 12000,
  revealMs: 7000,
  podiumMs: 25000,
  findBase: 100,
  findSpeed: 300,      // + jusqu'à 300 selon la rapidité
  mimerPerFind: 50,    // × 2 pour un mot difficile
  feedSize: 8,
});

// Sans base (tests, base en panne)
const SPARE = [
  ['se brosser les dents', '', 'Actions', 1], ['dormir', '', 'Actions', 1], ['nager', 'natation', 'Actions', 1],
  ['chat', '', 'Animaux', 1], ['lapin', '', 'Animaux', 1], ['pompier', '', 'Métiers', 1],
  ['pingouin', 'manchot', 'Animaux', 2], ['astronaute', 'cosmonaute', 'Métiers', 2], ['surf', '', 'Sports', 2],
  ['monter une tente', 'tente|camping', 'Actions', 2], ['king kong', '', 'Films et personnages', 2], ['jongler', '', 'Actions', 2],
];

// Petits mots ignorés dans les réponses (« faire du ski » = « ski »)
const STOP = new Set(['le', 'la', 'les', 'l', 'un', 'une', 'des', 'du', 'de', 'd', 'au', 'aux', 'a', 'se', 's', 'faire', 'jouer', 'etre', 'avoir', 'en', 'et', 'sur', 'sous', 'son', 'sa', 'ses']);

export function norm(s) {
  const words = fold(String(s)).split(/[^a-z0-9]+/).filter(Boolean);
  const kept = words.filter((w) => !STOP.has(w));
  return (kept.length ? kept : words).map((w) => (w.length > 3 ? w.replace(/[sx]$/, '') : w)).join('');
}

export class MimeGame extends BaseGame {
  static id = 'mime';

  static async create(room, opts, hooks) {
    const turns = MIME.turns.includes(opts?.turns) ? opts.turns : MIME.defaultTurns;
    const order = [];
    for (let t = 0; t < turns; t++) order.push(...shuffle([...room.players.values()].filter((p) => p.connected && !p.bot).map((p) => p.pid)));
    if (order.length < 2) throw new Error('Il faut au moins 2 joueurs');
    let rows;
    if (db.enabled()) {
      rows = await loadContent(db, room, 'pb_mime_words', 'word, alts, category, difficulty', order.length * 6, 'Aucun mot à mimer en base');
    } else {
      rows = SPARE.map(([word, alts, category, difficulty]) => ({ word, alts, category, difficulty }));
    }
    const time = parseInt(MIME.times.includes(opts?.temps) ? opts.temps : MIME.defaultTime, 10);
    const teamOnly = opts?.devinent === MIME.modes[1];
    return new MimeGame(room, order, rows, time, teamOnly, hooks);
  }

  constructor(room, order, rows, time, teamOnly, hooks) {
    super(room, hooks);
    this.order = order;
    this.easy = shuffle(rows.filter((r) => Number(r.difficulty) !== 2));
    this.hard = shuffle(rows.filter((r) => Number(r.difficulty) === 2));
    if (!this.easy.length) this.easy = [...this.hard];
    if (!this.hard.length) this.hard = [...this.easy];
    this.mimeMs = process.env.PB_FAST ? time * 100 : time * 1000;
    this.teamOnly = teamOnly;
    this.turn = -1;
    this.mimer = null;
    this.choices = [];
    this.item = null;       // mot choisi {word, alts, category, difficulty}
    this.passed = false;
    this.found = new Map(); // pid -> rang
    this.feed = [];
    this.podiumMs = MIME.podiumMs;
  }

  start() {
    this.schedule(MIME.introMs, () => this.nextTurn());
  }

  draw(list) {
    // Un mot du tas, sans repasser deux fois le même tant qu'il en reste
    const r = list.shift();
    list.push(r);
    return r;
  }

  nextTurn() {
    do { this.turn++; } while (this.turn < this.order.length && !this.room.players.get(this.order[this.turn])?.connected);
    if (this.turn >= this.order.length) return this.podium(MIME.podiumMs);
    this.mimer = this.order[this.turn];
    this.choices = [this.draw(this.easy), this.draw(this.hard)];
    this.item = null;
    this.passed = false;
    this.found.clear();
    this.feed = [];
    this.gains.clear();
    this.phase = 'choose';
    this.schedule(MIME.chooseMs, () => this.choose(0));
    this.changed();
  }

  choose(i) {
    if (this.phase !== 'choose') return;
    this.item = this.choices[i] || this.choices[0];
    this.phase = 'mime';
    this.startedAt = Date.now();
    this.schedule(this.mimeMs, () => this.reveal());
    this.changed();
  }

  // Passer : un autre mot de la même difficulté, une fois par tour, tant que personne n'a trouvé
  pass() {
    if (this.phase !== 'mime' || this.passed || this.found.size) return;
    this.passed = true;
    const hard = Number(this.item.difficulty) === 2;
    this.item = this.draw(hard ? this.hard : this.easy);
    this.feed = [];
    this.changed();
  }

  get hardWord() { return Number(this.item?.difficulty) === 2; }

  guessers() {
    const mimer = this.room.players.get(this.mimer);
    return this.active().filter((p) => {
      if (p.pid === this.mimer || p.bot) return false;
      if (this.teamOnly && this.room.teams && mimer?.team != null) return p.team === mimer.team;
      return true;
    });
  }

  reveal() {
    if (this.phase !== 'mime') return;
    this.phase = 'reveal';
    this.schedule(MIME.revealMs, () => this.nextTurn());
    this.changed();
  }

  pushFeed(entry) {
    this.feed.push(entry);
    if (this.feed.length > MIME.feedSize) this.feed.shift();
  }

  answers() {
    return [this.item.word, ...String(this.item.alts || '').split('|')].map((a) => norm(a)).filter(Boolean);
  }

  guess(p, raw) {
    const text = cleanText(raw, 40);
    if (!text) return;
    const g = norm(text);
    const answers = this.answers();
    if (answers.includes(g)) {
      const rank = this.found.size;
      this.found.set(p.pid, rank);
      const left = Math.max(0, 1 - (Date.now() - this.startedAt) / this.mimeMs);
      this.addPoints(p.pid, MIME.findBase + Math.round((MIME.findSpeed * left) / 10) * 10);
      this.addPoints(this.mimer, MIME.mimerPerFind * (this.hardWord ? 2 : 1));
      this.pushFeed({ pid: p.pid, found: true });
      this.hooks.sendTo(p.pid, { t: 'dsn_found', word: this.item.word });
      if (this.guessers().every((x) => this.found.has(x.pid))) this.schedule(900, () => this.reveal());
      this.changed();
      return;
    }
    // Presque ! Seul celui qui l'a tapé le voit
    if (g.length >= 3 && answers.some((a) => a.length >= 4 && levenshtein(g, a) <= (a.length >= 8 ? 2 : 1))) {
      this.hooks.sendTo(p.pid, { t: 'dsn_close', text });
      return;
    }
    this.pushFeed({ pid: p.pid, text });
    this.changed();
  }

  onMessage(p, m) {
    const isMimer = p.pid === this.mimer;
    if (isMimer && this.phase === 'choose' && m.t === 'mim_choose') {
      if (m.i === 0 || m.i === 1) this.choose(m.i);
      return;
    }
    if (isMimer && m.t === 'mim_pass') return this.pass();
    if (m.t === 'mim_guess' && this.phase === 'mime' && !this.found.has(p.pid) && this.guessers().some((x) => x.pid === p.pid)) {
      return this.guess(p, m.text);
    }
    this.hostCommand(p, m, () => {
      if (this.phase === 'intro' || this.phase === 'reveal') this.nextTurn();
      else if (this.phase === 'choose') this.choose(0);
      else if (this.phase === 'mime') this.reveal();
    });
  }

  onPlayerGone(p) {
    if (this.phase === 'choose' && p.pid === this.mimer) this.nextTurn();
    else if (this.phase === 'mime' && p.pid === this.mimer) this.reveal();
    else if (this.phase === 'mime' && this.guessers().length && this.guessers().every((x) => this.found.has(x.pid))) {
      this.schedule(900, () => this.reveal());
    }
  }

  // Le mot masqué : _ pour les lettres, le reste visible (espaces, tirets…)
  mask() {
    return [...this.item.word].map((ch) => (/[\p{L}\p{N}]/u.test(ch) ? '_' : ch)).join('');
  }

  publicState() {
    const s = {
      ...this.base('mime'),
      turn: this.turn,
      turns: this.order.length,
      mimer: this.mimer,
      teamOnly: this.teamOnly && !!this.room.teams,
    };
    if ((this.phase === 'mime' || this.phase === 'reveal') && this.item) {
      s.category = this.item.category;
      s.hard = this.hardWord;
      s.mask = this.phase === 'reveal' ? this.item.word : this.mask();
      s.found = [...this.found.keys()];
      s.feed = this.feed;
      s.guessers = this.guessers().map((p) => p.pid);
      s.passed = this.passed;
    }
    if (this.phase === 'reveal') s.word = this.item.word;
    return s;
  }

  playerState(pid) {
    const r = this.ranking().find((x) => x.pid === pid);
    const mimer = pid === this.mimer;
    return {
      mimer,
      choices: mimer && this.phase === 'choose' ? this.choices.map((c) => ({ word: c.word, category: c.category, hard: Number(c.difficulty) === 2 })) : null,
      word: (mimer || this.found.has(pid)) && this.item ? this.item.word : null,
      canPass: mimer && this.phase === 'mime' && !this.passed && this.found.size === 0,
      guesser: this.phase === 'mime' && this.guessers().some((x) => x.pid === pid),
      found: this.found.has(pid),
      gain: this.phase === 'reveal' ? (this.gains.get(pid) || 0) : null,
      score: r?.score ?? 0,
      rank: r?.rank ?? null,
      players: this.ranking().length,
    };
  }
}
