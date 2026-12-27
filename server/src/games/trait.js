// D'un seul trait : une figure faite de points et de traits, la même pour tous. Sur son téléphone,
// chacun la retrace au doigt en passant une seule fois sur chaque trait. Le plus rapide marque le plus.
// Le téléphone envoie tout son tracé (liste de points) à chaque trait ; le serveur le revérifie en entier.
import crypto from 'node:crypto';
import { fastTimings } from './common.js';
import { RoundGame } from './round.js';
import { pickFresh, seen } from '../seen.js';

export const TRT = fastTimings({
  rounds: [5, 8, 12, 16],
  defaultRounds: 8,
  introMs: 6000,
  askMs: 60000,
  revealMs: 10000,
  podiumMs: 25000,
  basePoints: 500,
  speedPoints: 500,
  partPoints: 200,   // pas fini : selon la part de la figure déjà tracée
  pushMs: 250,       // avancée des joueurs : rediffusée 4 fois par seconde au plus
});

const P = (s) => s.split(' ').map((x) => x.split(',').map(Number));
const E = (s) => s.split(' ').map((x) => x.split('-').map(Number));
const ring = (n, r, a, cy = 53) => Array.from({ length: n }, (_, i) => {
  const t = ((i * 360) / n + a) * Math.PI / 180;
  return [50 + r * Math.sin(t), cy - r * Math.cos(t)].map((v) => Math.round(v * 10) / 10);
});

// Points dans un carré 0-100, traits = paires de points. Possible d'un seul trait si la figure est
// d'un seul tenant et si 0 ou 2 points ont un nombre impair de traits (vérifié par trait.test.js).
export const FIGURES = [
  { id: 'triangles', name: 'Les triangles', p: P('50,12 90,84 10,84 70,48 50,84 30,48'), e: E('0-3 3-1 1-4 4-2 2-5 5-0 3-4 4-5 5-3') },
  { id: 'poisson', name: 'Le poisson', p: P('8,50 36,24 66,50 36,76 92,24 92,76'), e: E('0-1 1-2 2-3 3-0 1-3 2-4 4-5 5-2') },
  { id: 'maison', name: 'La maison', p: P('20,90 80,90 80,42 20,42 50,10'), e: E('0-1 1-2 2-3 3-0 0-2 1-3 3-4 2-4') },
  { id: 'bateau', name: 'Le bateau', p: P('10,66 90,66 72,90 28,90 50,10 50,66 80,44'), e: E('0-5 5-1 1-2 2-3 3-0 5-4 4-0 4-6 6-5') },
  { id: 'etoile', name: 'L’étoile', p: ring(5, 42, 0), e: E('0-1 1-2 2-3 3-4 4-0 0-2 2-4 4-1 1-3 3-0') },
  { id: 'enveloppe', name: 'L’enveloppe', p: P('10,34 90,34 90,88 10,88 50,8 50,64'), e: E('0-1 1-2 2-3 3-0 0-4 4-1 0-5 1-5 3-5 2-5') },
  { id: 'couronne', name: 'La couronne', p: P('14,84 86,84 8,26 31,54 50,14 69,54 92,26'), e: E('0-1 0-2 2-3 3-4 4-5 5-6 6-1 0-3 3-5 5-1') },
  { id: 'moulin', name: 'Le moulin', p: [[50, 50], ...ring(8, 43, 0, 50)], e: E('0-1 1-2 2-0 0-3 3-4 4-0 0-5 5-6 6-0 0-7 7-8 8-0') },
  { id: 'fusee', name: 'La fusée', p: P('50,7 34,32 66,32 34,66 66,66 12,92 88,92 50,92'), e: E('0-1 0-2 1-2 1-3 2-4 3-4 3-5 4-6 3-7 4-7 5-7 7-6') },
  { id: 'papillon', name: 'Le papillon', p: P('50,34 50,68 14,12 22,50 16,88 86,12 78,50 84,88'), e: E('0-1 0-2 2-3 3-0 3-1 3-4 4-1 0-5 5-6 6-0 6-1 6-7 7-1') },
  { id: 'diamant', name: 'Le diamant', p: P('28,18 72,18 8,42 36,42 64,42 92,42 50,90 50,18'), e: E('0-7 7-1 7-3 7-4 0-2 1-5 2-3 3-4 4-5 2-6 3-6 4-6 5-6') },
  { id: 'sapin', name: 'Le sapin', p: P('50,7 28,36 72,36 12,68 88,68 39,68 61,68 39,92 61,92'), e: E('0-1 0-2 1-2 1-3 2-4 3-5 5-6 6-4 5-7 7-8 8-6 1-6 2-5') },
  { id: 'chat', name: 'Le chat', p: P('12,10 34,30 66,30 88,10 90,62 50,92 10,62 50,56'), e: E('0-1 1-2 2-3 3-4 4-5 5-6 6-0 7-1 7-2 6-1 4-2 7-6 7-4') },
  { id: 'cadeau', name: 'Le cadeau', p: P('12,40 50,40 88,40 88,92 50,92 12,92 26,10 74,10'), e: E('0-1 1-2 2-3 3-4 4-5 5-0 1-4 1-6 6-0 1-7 7-2 0-4 2-4') },
  { id: 'vitrail', name: 'Le vitrail', p: P('10,10 50,10 90,10 10,50 50,50 90,50 10,90 50,90 90,90'), e: E('0-1 1-2 2-5 5-8 8-7 7-6 6-3 3-0 1-4 4-7 3-4 4-5 1-5 7-3 0-4 4-8') },
  { id: 'rosace', name: 'La rosace', p: [...ring(5, 43, 0), ...ring(5, 21, 36)], e: [0, 1, 2, 3, 4].flatMap((i) => [[i, 5 + i], [i, 5 + ((i + 4) % 5)], [5 + i, 5 + ((i + 1) % 5)], [i, (i + 1) % 5]]) },
];

const key = (a, b) => (a < b ? `${a}-${b}` : `${b}-${a}`);

// Nombre de traits d'un tracé, ou -1 s'il triche (trait qui n'existe pas ou pris deux fois)
export function checkPath(fig, path) {
  if (!Array.isArray(path) || path.length > fig.e.length + 1) return -1;
  if (!path.every((v) => Number.isInteger(v) && v >= 0 && v < fig.p.length)) return -1;
  const left = new Set(fig.e.map(([a, b]) => key(a, b)));
  for (let i = 1; i < path.length; i++) if (!left.delete(key(path[i - 1], path[i]))) return -1;
  return Math.max(0, path.length - 1);
}

// Un tracé complet de la figure (algorithme de Hierholzer)
export function solve(fig) {
  const next = fig.p.map(() => []);
  fig.e.forEach(([a, b], i) => { next[a].push([b, i]); next[b].push([a, i]); });
  const used = new Set();
  const stack = [Math.max(0, next.findIndex((l) => l.length % 2))];
  const out = [];
  while (stack.length) {
    const n = next[stack.at(-1)].find(([, i]) => !used.has(i));
    if (n) { used.add(n[1]); stack.push(n[0]); } else out.push(stack.pop());
  }
  return out;
}

export class TraitGame extends RoundGame {
  static id = 'trait';

  static async create(room, opts, hooks) { return new TraitGame(room, hooks, opts); }

  constructor(room, hooks, opts) {
    const count = TRT.rounds.includes(opts?.rounds) ? opts.rounds : TRT.defaultRounds;
    super(room, hooks, { id: 'trait', count, answerType: 'trt_path', ...TRT });
    // Moitié faciles, moitié difficiles, les jamais vues d'abord, de la plus simple à la plus dure
    const used = ((room.used ??= {}).trait ??= seen('trait'));
    const half = FIGURES.length / 2;
    const easy = Math.ceil(count / 2);
    this.figures = [...pickFresh(FIGURES.slice(0, half), easy, used), ...pickFresh(FIGURES.slice(half), count - easy, used)];
    for (const f of this.figures) used.add(f.id);
    this.figures.sort((a, b) => FIGURES.indexOf(a) - FIGURES.indexOf(b));
    this.paths = new Map();    // pid -> tracé en cours (pour un téléphone qui revient)
    this.best = new Map();     // pid -> plus grand nombre de traits atteint
    this.push = null;
  }

  // Une fois sur deux en miroir : une figure déjà vue ne se refait pas de mémoire
  makeRound(i) {
    this.paths.clear();
    this.best.clear();
    const f = this.figures[i];
    return crypto.randomInt(2) ? { ...f, p: f.p.map(([x, y]) => [Math.round((100 - x) * 10) / 10, y]) } : f;
  }

  accept(p, m) {
    const n = checkPath(this.round, m.path);
    if (n < 0) return undefined;
    this.paths.set(p.pid, m.path);
    if (n === this.round.e.length) { this.best.set(p.pid, n); return m.path; }
    if (n > (this.best.get(p.pid) || 0)) {
      this.best.set(p.pid, n);
      this.push ??= setTimeout(() => { this.push = null; if (!this.over) this.changed(); }, TRT.pushMs);
    }
    return undefined;
  }

  stop() { clearTimeout(this.push); super.stop(); }

  scoreRound() {
    const all = this.round.e.length;
    for (const [pid, n] of this.best) {
      const a = this.answers.get(pid);
      this.addPoints(pid, a
        ? TRT.basePoints + Math.round((TRT.speedPoints * this.speed(a.at)) / 10) * 10
        : Math.round((TRT.partPoints * n) / all / 10) * 10);
    }
  }

  publicRound(reveal) {
    const { name, p, e } = this.round;
    const s = {
      name, p, e,
      prog: Object.fromEntries(this.best),
      done: [...this.answers].map(([pid, a]) => ({ pid, ms: a.at - this.askStart })).sort((a, b) => a.ms - b.ms),
    };
    if (reveal) s.solution = solve(this.round);
    return s;
  }

  playerRound(pid) { return { path: this.paths.get(pid) ?? [] }; }
}
