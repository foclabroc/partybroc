// Duel fatal (façon « Coup fatal ») : tournoi de duels de questions, à VOIX HAUTE.
// L'hôte anime : il voit la réponse et juge « Bon » / « Faux ». Quand c'est à lui de jouer,
// un autre joueur prend le relais, puis il reprend. Chaque duelliste a son chrono :
//   Top  → la question apparaît et le chrono de celui qui a la main descend
//   Bon  → chrono arrêté, la main passe ; il faut un nouveau « Top » pour repartir
//   Faux ou Passe → même joueur, question suivante, le chrono continue
// Le premier à zéro est éliminé.
import crypto from 'node:crypto';
import { db } from '../db.js';
import { BaseGame, fastTimings, shuffle } from './common.js';
import { KIDS_7_10, KIDS_11_16 } from './fatal_data.js';

export const FAT = fastTimings({
  chronos: ['60 s', '30 s'],
  questions: ['Normales', 'Enfants 7-16 ans', 'Selon l’âge'],
  introMs: 7000,
  idleMs: 15 * 60000,  // personne n'appuie plus sur rien : podium
  podiumMs: 25000,
  winPoints: 300,      // un duel gagné
  finalPoints: 700,    // en plus, pour le vainqueur du tournoi
  betPoints: 100,
});

// Sans base : de quoi jouer quand même
const SPARE = [
  ['Géographie', 'Quel fleuve traverse Le Caire ?', 'Le Nil'], ['Cuisine', 'Avec quel fruit fait-on le cidre ?', 'La pomme'],
  ['Sport', 'De quelle couleur est le maillot du leader du Tour de France ?', 'Jaune'], ['Sciences', 'Combien de planètes compte le système solaire ?', '8'],
  ['Nature & animaux', 'Quel mammifère est capable de voler ?', 'La chauve-souris'], ['Musique', 'Combien de cordes a une guitare classique ?', '6'],
  ['Cuisine', 'De quel pays viennent les tacos ?', 'Le Mexique'], ['Histoire', 'Qui a atteint l’Amérique en 1492 ?', 'Christophe Colomb'],
].map(([category, question, good]) => ({ id: null, category, question, good }));

// À voix haute, pas de choix proposés : on écarte « Lequel de ces… » et les plus difficiles
export const spoken = (q) => q.difficulty !== 3 && !/\b(lequel|laquelle|lesquels|lesquelles|parmi|de ces)\b/i.test(q.question);

// Questions enfants : celles de la base (sql/18_admin.sql, modifiables dans /admin), sinon celles du code
async function kidsLists() {
  const rows = await db.randomContent('pb_fatal_kids', 'level, category, question, good', 5000, []);
  const of = (level, spare) => {
    const l = (rows ?? []).filter((r) => r.level === level).map((r) => ({ ...r, id: null }));
    return l.length ? l : spare;
  };
  return [of(1, KIDS_7_10), of(2, KIDS_11_16)];
}

// Questions pour enfants pas encore posées ce soir (tout a servi : on repart de zéro)
function kids(room, list) {
  const used = (room.used.fatal_kids ??= new Set());
  let free = list.filter((q) => !used.has(q.question));
  if (free.length < 25) { for (const q of list) used.delete(q.question); free = [...list]; }
  return shuffle([...free]);
}

export function roundName(left) {
  if (left <= 2) return 'Finale';
  if (left <= 4) return 'Demi-finale';
  if (left <= 8) return 'Quart de finale';
  return 'Premier tour';
}

export class FatalGame extends BaseGame {
  static id = 'fatal';

  static async create(room, opts, hooks) {
    const mode = FAT.questions.includes(opts?.questions) ? opts.questions : FAT.questions[0];
    const sec = opts?.chrono === FAT.chronos[1] ? 30 : 60;
    if (mode === FAT.questions[1]) return new FatalGame(room, { 0: kids(room, (await kidsLists()).flat()) }, sec, hooks);
    const rows = await db.quizQuestions(1000, [...(room.usedQuiz ?? [])]);
    let list = (rows ?? []).filter(spoken);
    if (list.length < 100) { // presque tout a servi ce soir : on repart de zéro
      const all = (await db.quizQuestions(1000, []) ?? []).filter(spoken);
      if (all.length > list.length) list = all;
    }
    if (!list.length) list = shuffle([...SPARE]);
    const byAge = mode === FAT.questions[2];
    const [k7, k11] = byAge ? await kidsLists() : [];
    // Un paquet par niveau : 0 = adulte, 1 = 7-10 ans, 2 = 11-16 ans
    return new FatalGame(room, byAge ? { 0: list, 1: kids(room, k7), 2: kids(room, k11) } : { 0: list }, sec, hooks, { byAge });
  }

  constructor(room, pools, sec, hooks, { byAge = false } = {}) {
    super(room, hooks);
    this.podiumMs = FAT.podiumMs;
    this.pools = pools;
    this.byAge = byAge;
    // Âges choisis par l'hôte (« Selon l'âge »), gardés pour les parties suivantes de la soirée
    this.ages = (room.used.fatal_ages ??= new Map());
    this.qi = 0;           // numéro de la question en cours
    this.cur = null;
    this.sec = sec;
    this.full = process.env.PB_FAST ? sec * 100 : sec * 1000;
    this.bonusMs = Math.round(this.full / 3); // +20 s sur 60, +10 s sur 30
    this.bonus = new Set();
    this.entered = shuffle(this.active().filter((p) => !p.bot).map((p) => p.pid));
    this.byes = new Set();
    this.rounds = [];      // [{ name, duels: [{ a, b, w }], bye }]
    this.r = -1;
    this.d = -1;
    this.index = -1;       // numéro du duel dans la partie
    this.seq = 0;          // change à chaque action (bruitages)
    this.anim = null;
    this.reset();
    this.newRound(this.entered);
  }

  reset() {
    this.pair = [null, null];
    this.t = [this.full, this.full];
    this.hand = 0;
    this.run = false;
    this.shown = false;    // question visible de tous
    this.since = 0;
    this.undo = null;
    this.last = null;      // { ok, pass, text } : dernière réponse jugée
    this.bets = new Map();
  }

  newRound(pids) {
    const list = [...pids];
    let bye = null;
    if (list.length % 2) {
      // Exempté : quelqu'un qui ne l'a pas encore été
      const i = list.findIndex((x) => !this.byes.has(x));
      bye = list.splice(i < 0 ? 0 : i, 1)[0];
      this.byes.add(bye);
    }
    const duels = [];
    for (let i = 0; i < list.length; i += 2) duels.push({ a: list[i], b: list[i + 1], w: null });
    this.rounds.push({ name: roundName(pids.length), duels, bye });
    this.r++;
    this.d = -1;
  }

  start() { this.schedule(FAT.introMs, () => this.draw()); }

  here(pid) { return this.room.players.has(pid); }
  on(pid) { return !!this.room.players.get(pid)?.connected; }
  idle() { this.schedule(FAT.idleMs, () => this.podium(this.podiumMs)); }

  // Tableau du tournoi : prépare le prochain duel (les joueurs partis perdent par forfait)
  draw() {
    this.reset();
    for (;;) {
      const round = this.rounds[this.r];
      if (this.d + 1 >= round.duels.length) {
        const next = [...round.duels.map((x) => x.w), round.bye].filter((x) => x && this.here(x));
        if (next.length <= 1) return this.finish(next[0]);
        this.newRound(shuffle(next));
        continue;
      }
      const duel = round.duels[++this.d];
      const a = this.here(duel.a), b = this.here(duel.b);
      if (a && b) { this.pair = [duel.a, duel.b]; break; }
      duel.w = a ? duel.a : b ? duel.b : null;
    }
    this.index++;
    this.phase = 'draw';
    this.anim = null;
    this.pickAnim();
    this.idle();
    this.changed();
  }

  finish(pid) {
    this.champion = pid ?? null;
    if (pid) this.addPoints(pid, FAT.finalPoints);
    this.podium(this.podiumMs);
  }

  // L'hôte anime, sauf s'il joue ce duel : un éliminé de préférence, sinon un autre joueur
  pickAnim(force) {
    const free = (pid) => this.on(pid) && !this.pair.includes(pid) && !this.room.players.get(pid).bot;
    if (force && free(force)) { this.anim = force; return; }
    if (this.anim && free(this.anim)) return;
    const host = this.room.hostPid;
    if (host && free(host)) { this.anim = host; return; }
    const others = this.active().map((p) => p.pid).filter(free);
    const out = others.filter((pid) => this.isOut(pid));
    const pool = out.length ? out : others;
    this.anim = pool.length ? pool[crypto.randomInt(pool.length)] : null;
  }

  isOut(pid) { return !this.entered.includes(pid) || this.rounds.some((x) => x.duels.some((q) => q.w && q.w !== pid && (q.a === pid || q.b === pid))); }

  // ---- le duel ----
  toBets() {
    this.phase = 'bet';
    this.t = this.pair.map((pid) => this.full + (this.bonus.has(pid) ? this.bonusMs : 0));
    this.hand = crypto.randomInt(2);
    this.idle();
    this.changed();
  }

  toDuel() {
    this.phase = 'duel';
    this.gains.clear();
    this.nextQuestion();
    this.idle();
    this.changed();
  }

  question() { return this.cur; }

  // Question suivante, au niveau de celui qui a la main
  nextQuestion() {
    const pool = this.pools[this.byAge ? this.ages.get(this.pair[this.hand]) ?? 0 : 0];
    this.cur = pool.shift();
    pool.push(this.cur); // tout a servi : on recommence
    this.qi++;
  }

  // Posée pour de vrai : pas deux fois dans la soirée
  markUsed() {
    if (this.cur.id != null) this.room.usedQuiz?.add(this.cur.id);
    else if (this.cur.level) (this.room.used.fatal_kids ??= new Set()).add(this.cur.question);
  }

  // Arrête le chrono en décomptant le temps passé
  halt() {
    if (!this.run) return;
    this.t[this.hand] = Math.max(0, this.t[this.hand] - (Date.now() - this.since));
    this.run = false;
    this.idle();
  }

  go() {
    this.run = true;
    this.shown = true;
    this.markUsed();
    this.since = Date.now();
    this.schedule(this.t[this.hand], () => this.dead());
  }

  dead() {
    this.halt();
    this.t[this.hand] = 0;
    this.win(1 - this.hand);
  }

  win(side) {
    clearTimeout(this.timer);
    this.run = false;
    const w = this.pair[side];
    this.hand = 1 - side; // côté éliminé
    this.rounds[this.r].duels[this.d].w = w;
    this.addPoints(w, FAT.winPoints);
    for (const [pid, on] of this.bets) if (on === w) this.addPoints(pid, FAT.betPoints);
    this.phase = 'out';
    this.seq++;
    this.idle();
    this.changed();
  }

  judge(ok, pass = false) {
    if (!this.run) return;
    const undo = { hand: this.hand, qi: this.qi, cur: this.cur, last: this.last };
    this.halt();
    if (this.t[this.hand] <= 0) return this.dead();
    this.undo = { ...undo, t: [...this.t] };
    this.last = { ok, pass, text: this.question().good };
    if (ok) this.hand = 1 - this.hand;
    this.nextQuestion();
    if (ok) this.shown = false; else this.go();
    this.seq++;
    this.changed();
  }

  cancel() {
    if (!this.undo) return;
    this.halt();
    Object.assign(this, this.undo, { undo: null, shown: true });
    this.seq++;
    this.changed();
  }

  onMessage(p, m) {
    const host = p.pid === this.room.hostPid;
    const boss = p.pid === this.anim || host; // l'hôte garde la main même quand il joue, sauf pour juger
    if (typeof m.t === 'string' && m.t.startsWith('fat_')) {
      if (this.phase === 'draw') {
        if (m.t === 'fat_bonus' && host && this.entered.includes(m.pid)) {
          if (!this.bonus.delete(m.pid)) this.bonus.add(m.pid);
          return this.changed();
        }
        // Âge d'un joueur : adulte → 7-10 ans → 11-16 ans → adulte
        if (m.t === 'fat_age' && host && this.byAge && typeof m.pid === 'string' && this.here(m.pid)) {
          this.ages.set(m.pid, ((this.ages.get(m.pid) ?? 0) + 1) % 3);
          return this.changed();
        }
        if (m.t === 'fat_next' && boss) return this.toBets();
      }
      if ((this.phase === 'draw' || this.phase === 'bet' || (this.phase === 'duel' && !this.run)) && m.t === 'fat_anim' && host && typeof m.pid === 'string') {
        this.pickAnim(m.pid);
        return this.changed();
      }
      if (this.phase === 'bet') {
        if (m.t === 'fat_bet' && this.pair.includes(m.pid) && !this.pair.includes(p.pid) && p.pid !== this.anim) {
          this.bets.set(p.pid, m.pid);
          return this.changed();
        }
        if (m.t === 'fat_next' && boss) return this.toDuel();
      }
      if (this.phase === 'out' && m.t === 'fat_next' && boss) return this.draw();
      if (this.phase === 'duel' && p.pid === this.anim) {
        if (m.t === 'fat_top' && !this.run) { this.go(); this.seq++; return this.changed(); }
        if (m.t === 'fat_pause' && this.run) { this.halt(); this.seq++; return this.changed(); }
        // q : la question jugée, pour ignorer un double appui
        if (m.t === 'fat_judge' && m.q === this.qi && typeof m.ok === 'boolean') return this.judge(m.ok, !m.ok && m.pass === true);
        if (m.t === 'fat_undo') return this.cancel();
      }
      return;
    }
    this.hostCommand(p, m, () => {
      if (this.phase === 'intro' || this.phase === 'out') this.draw();
      else if (this.phase === 'draw') this.toBets();
      else if (this.phase === 'bet') this.toDuel();
      // en duel : « Suivant » ne fait rien, l'animateur décide
    });
  }

  onPlayerJoin(p) {
    super.onPlayerJoin(p);
    if (!['draw', 'bet', 'duel'].includes(this.phase) || this.anim) return;
    this.pickAnim();
    this.changed();
  }

  onPlayerGone() {
    if (!['draw', 'bet', 'duel'].includes(this.phase)) return;
    const i = this.pair.findIndex((pid) => !this.here(pid));
    if (i >= 0) { // parti pour de bon (pas juste un téléphone en veille)
      if (this.phase === 'duel') { this.halt(); return this.win(1 - i); }
      this.rounds[this.r].duels[this.d].w = this.pair[1 - i];
      return this.draw();
    }
    const was = this.anim;
    this.pickAnim();
    if (was !== this.anim) { this.halt(); this.seq++; this.changed(); }
  }

  publicState() {
    // Personne pour animer (tout le monde déconnecté) : dès que quelqu'un revient, il anime
    if (!this.anim && ['draw', 'bet', 'duel'].includes(this.phase)) this.pickAnim();
    const s = { ...this.base('fatal'), index: this.index, sec: this.sec };
    if (this.phase === 'intro' || this.phase === 'podium') return { ...s, champion: this.champion ?? null };
    const t = [...this.t];
    if (this.run) t[this.hand] = Math.max(0, t[this.hand] - (Date.now() - this.since));
    Object.assign(s, {
      round: this.rounds[this.r].name, anim: this.anim, pair: this.pair, t, hand: this.hand, run: this.run, seq: this.seq,
      bonus: [...this.bonus], bonusSec: Math.round(this.sec / 3),
    });
    if (this.byAge) s.ages = Object.fromEntries(this.ages);
    if (this.phase === 'draw') Object.assign(s, { rounds: this.rounds, r: this.r, d: this.d });
    if (this.phase === 'bet') s.bets = [...this.bets.keys()]; // qui a parié, pas sur qui
    if (this.phase === 'duel') {
      s.shown = this.shown;
      s.last = this.last;
      if (this.shown && this.run) { const q = this.question(); s.category = q.category; s.question = q.question; s.level = q.level ?? 0; } // jamais la réponse ; cachée en pause
    }
    if (this.phase === 'out') { s.winner = this.pair[1 - this.hand]; s.final = this.rounds[this.r].name === 'Finale'; }
    return s;
  }

  playerState(pid) {
    const r = this.ranking().find((x) => x.pid === pid);
    const s = {
      anim: pid === this.anim,
      out: this.isOut(pid),
      bet: this.bets.get(pid) ?? null,
      score: r?.score ?? 0, rank: r?.rank ?? null, players: this.ranking().length,
    };
    if (this.phase === 'duel' && pid === this.anim) {
      const q = this.question();
      Object.assign(s, { q: this.qi, category: q.category, question: q.question, answer: q.good, undo: !!this.undo });
    }
    return s;
  }
}
