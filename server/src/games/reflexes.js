// Course de réflexes : une série d'épreuves éclair, classement à chaque épreuve.
//   feu     : attendre le vert puis taper le plus vite possible (faux départ = 0)
//   taps    : taper le plus de fois possible en 8 s
//   couleur : toucher la couleur de l'ENCRE du mot affiché (pas le mot)
//   compte  : compter les emojis affichés 3 s, puis choisir le bon nombre
//   cible   : toucher 5 cibles qui apparaissent une par une sur le téléphone
//   fleches : 6 flèches, toucher la bonne direction (erreur = +1 s)
//   intrus  : trouver l'emoji différent dans une grille
//   chrono  : arrêter un chrono invisible pile au temps demandé
//   ordre   : toucher les nombres de 1 à 12 dans l'ordre (erreur = +1 s, comme les suivantes)
//   bulles  : éclater 12 ballons sans toucher les cactus
//   jumeaux : trouver les deux emojis identiques parmi 16
//   pigeon  : « pigeon vole » : 8 fois « ça vole » ou « ça ne vole pas »
//   contraire : 6 flèches, toucher la direction OPPOSÉE
//   taupes  : taper les taupes qui sortent, pas les bombes (10 s, le plus de taupes gagne)
//   pareil  : deux emojis défilent, taper dès qu'ils sont identiques (trop tôt = faux départ)
//   zone    : un curseur va et vient, l'arrêter au plus près du centre de la zone verte
//   soleil  : « 1, 2, 3, soleil » : garder le doigt appuyé pour avancer, lâcher à « Soleil ! » (sinon retour à zéro)
//   feinte  : le feu passe par d'autres couleurs avant le vert (trop tôt = faux départ)
//   son     : taper quand la TV joue la clochette, après des bruits pièges
//   meche   : garder le doigt sur la bombe et lâcher le plus tard possible avant l'explosion
//   attrape : 6 objets tombent un par un, les toucher avant le sol (le plus d'objets gagne)
//   mouche  : toucher 3 fois une mouche qui vole
//   coffre  : arrêter l'aiguille sur le cran, 3 fois de suite (raté = on recommence)
//   tranche : couper les fruits en glissant le doigt, pas les bombes (le plus de fruits gagne)
//   fil     : suivre un chemin étroit sans en sortir (sorti = retour au départ)
//   jacques : « Jacques a dit » : 8 ordres, n'obéir que si Jacques l'a dit
// Les temps de réaction sont mesurés par le téléphone (indépendant du réseau),
// avec des garde-fous côté serveur.
import crypto from 'node:crypto';
import { BaseGame, fastTimings, shuffle } from './common.js';

export const RFX = fastTimings({
  trials: [4, 6, 8, 12, 16, 26],
  defaultTrials: 6,
  introMs: 5000,
  readyMs: 4500,
  feuMinMs: 2000,
  feuMaxMs: 5000,
  feuGoMs: 3000,
  tapsMs: 8000,
  couleurMs: 5000,
  compteShowMs: 3000,
  compteMs: 6000,
  cibleMs: 12000,
  flechesMs: 12000,
  intrusMs: 8000,
  ordreMs: 20000,
  bullesMs: 12000,
  jumeauxMs: 15000,
  pigeonMs: 16000,
  contraireMs: 14000,
  taupesMs: 10000,
  taupeEveryMs: 560,    // une taupe (ou une bombe) toutes les…
  taupeUpMs: 950,       // … visible pendant
  pareilStepMs: 850,    // une paire d'emojis toutes les…
  pareilExtraMs: 2500,  // pour réagir une fois la bonne paire sortie
  zoneMs: 9000,
  zonePeriodMs: 1700,   // aller-retour du curseur
  soleilMs: 26000,
  soleilNeedMs: 5000,       // temps à avancer pour arriver
  soleilGoMinMs: 1300, soleilGoMaxMs: 3200,
  soleilStopMinMs: 1200, soleilStopMaxMs: 2200,
  soleilGraceMs: 400,       // temps pour lâcher après « Soleil ! »
  feinteFirstMs: 1000, feinteMinMs: 700, feinteMaxMs: 1700, feinteExtraMs: 2500,
  sonFirstMs: 1200, sonMinMs: 1200, sonMaxMs: 2600, sonExtraMs: 4000,
  mecheMinMs: 4000, mecheMaxMs: 7500, mecheExtraMs: 700,
  attrapeFallMs: 950, attrapeMinMs: 1100, attrapeMaxMs: 2000,
  moucheMs: 15000,
  coffreMs: 20000, coffrePeriodMs: 1900,
  trancheAirMs: 1700, trancheMinMs: 500, trancheMaxMs: 850,
  filMs: 25000,
  jacquesStepMs: 1900,
  chronoExtraMs: 4000,  // après le temps demandé
  arrowPenaltyMs: 1000,
  resultMs: 6000,
  podiumMs: 25000,
  points: [500, 400, 300, 200],  // 1er, 2e, 3e, les suivants
  minRt: 80,                     // en dessous : impossible pour un humain
  maxTapsPerSec: 18,
});

export const COLORS = ['rouge', 'bleu', 'jaune', 'vert'];
const EMOJIS = ['🍕', '🐸', '⭐', '🎈', '🍩', '🦄', '⚽', '🍓', '🐱', '🎁'];
export const TYPES = ['feu', 'taps', 'couleur', 'compte', 'cible', 'fleches', 'intrus', 'chrono',
  'ordre', 'bulles', 'jumeaux', 'pigeon', 'contraire', 'taupes', 'pareil', 'zone',
  'soleil', 'feinte', 'son', 'meche', 'attrape', 'mouche', 'coffre', 'tranche', 'fil', 'jacques'];
const MULTI = ['taps', 'taupes', 'soleil', 'attrape', 'tranche', 'jacques'];   // plusieurs envois, le plus grand nombre gagne
// Épreuves à étapes : nombre de touches au minimum (garde-fou), erreurs comptées en secondes
const STEPS = { cible: 5, fleches: 6, contraire: 6, ordre: 12, bulles: 12, jumeaux: 2, pigeon: 8, mouche: 3, coffre: 3, fil: 10 };
// Attendre un signal caché à t.at ms : taper avant = faux départ
const WAIT = ['pareil', 'feinte', 'son'];
const DECOYS = ['buzz', 'pop', 'verre', 'whoosh', 'tac'];
export const ACTIONS = ['tape', 'gauche', 'droite', 'haut', 'bas', 'rien'];
// Nombre au hasard entre deux réglages (…MinMs, …MaxMs)
const between = (k) => RFX[`${k}MinMs`] + crypto.randomInt(Math.max(1, RFX[`${k}MaxMs`] - RFX[`${k}MinMs`]));
const BIRDS = [['🕊️', 'Pigeon', 1], ['✈️', 'Avion', 1], ['🦋', 'Papillon', 1], ['🐝', 'Abeille', 1], ['🚁', 'Hélicoptère', 1], ['🦅', 'Aigle', 1],
  ['🦆', 'Canard', 1], ['🦇', 'Chauve-souris', 1], ['🐞', 'Coccinelle', 1], ['🦟', 'Moustique', 1], ['🦜', 'Perroquet', 1], ['🦉', 'Chouette', 1],
  ['🦢', 'Cygne', 1], ['🦩', 'Flamant rose', 1], ['🚀', 'Fusée', 1],
  ['🐧', 'Manchot', 0], ['🐄', 'Vache', 0], ['🐢', 'Tortue', 0], ['🚲', 'Vélo', 0], ['🐌', 'Escargot', 0], ['🐘', 'Éléphant', 0], ['🐕', 'Chien', 0],
  ['🛋️', 'Canapé', 0], ['👟', 'Chaussure', 0], ['🐊', 'Crocodile', 0], ['🐖', 'Cochon', 0], ['🐸', 'Grenouille', 0], ['🚂', 'Train', 0], ['🚗', 'Voiture', 0],
  ['🐳', 'Baleine', 0], ['🍕', 'Pizza', 0]];
const TWINS = ['🍕', '🐸', '⭐', '🎈', '🍩', '🦄', '⚽', '🍓', '🐱', '🎁', '🚗', '🌵', '🍔', '🐙', '🎸', '🍉', '👑', '🚀', '🐼', '🔔', '🍦', '🦊', '🌈', '🧀'];
// Place du curseur (0 à 1) après ms : va-et-vient régulier, même calcul sur le téléphone
export const zonePos = (ms, period) => { const x = (ms % period) / period; return x < 0.5 ? x * 2 : 2 - x * 2; };
// Paires d'emojis presque pareils (l'intrus)
const LOOKALIKE = [['😀', '😃'], ['🙂', '🙃'], ['😐', '😑'], ['🐶', '🐕'], ['🐱', '🐈'], ['🍎', '🍅'], ['⭐', '🌟'],
  ['🌑', '🌚'], ['🍊', '🍑'], ['🚗', '🚙'], ['❤️', '🧡'], ['😺', '😸'], ['🌕', '🌝'], ['🐢', '🦎'], ['🍋', '🍌']];
const CHRONO_TARGETS = [3000, 4000, 5000, 6000, 7000];
const r2 = (v) => Math.round(v * 100) / 100;

export class ReflexesGame extends BaseGame {
  static id = 'reflexes';

  static async create(room, opts, hooks) {
    const n = RFX.trials.includes(opts?.trials) ? opts.trials : RFX.defaultTrials;
    // Toutes les épreuves une fois avant de se répéter, jamais deux fois de suite
    const seq = [];
    while (seq.length < n) {
      const pack = shuffle([...TYPES]);
      if (seq.length && pack[0] === seq[seq.length - 1]) pack.push(pack.shift());
      seq.push(...pack);
    }
    return new ReflexesGame(room, seq.slice(0, n), hooks);
  }

  constructor(room, seq, hooks) {
    super(room, hooks);
    this.seq = seq;
    this.index = -1;
    this.trial = null;
    this.podiumMs = RFX.podiumMs;
    this.throttle = null;
  }

  get type() { return this.seq[this.index]; }

  start() {
    this.schedule(RFX.introMs, () => this.nextTrial());
  }

  stop() {
    super.stop();
    clearTimeout(this.throttle);
  }

  // Les taps arrivent très souvent : on regroupe les rediffusions (4 par seconde)
  changedSoon() {
    if (this.throttle) return;
    this.throttle = setTimeout(() => { this.throttle = null; if (!this.over) this.changed(); }, 250);
  }

  nextTrial() {
    this.index++;
    if (this.index >= this.seq.length) return this.podium(RFX.podiumMs);
    this.gains.clear();
    this.trial = { type: this.type, results: new Map(), falseStart: new Set(), startedAt: 0 };
    if (this.type === 'couleur') {
      const word = crypto.randomInt(4);
      let ink = crypto.randomInt(3);
      if (ink >= word) ink++; // l'encre n'est jamais la couleur écrite
      this.trial.word = word;
      this.trial.ink = ink;
    }
    if (this.type === 'compte') {
      const n = 5 + crypto.randomInt(11); // 5 à 15
      const emoji = EMOJIS[crypto.randomInt(EMOJIS.length)];
      // positions sur une grille 6×4, sans doublon
      const cells = shuffle([...Array(24).keys()]).slice(0, n);
      const opts = new Set([n]);
      while (opts.size < 4) {
        const d = n + (crypto.randomInt(2) ? 1 : -1) * (1 + crypto.randomInt(3));
        if (d > 0) opts.add(d);
      }
      Object.assign(this.trial, { n, emoji, cells, options: [...opts].sort((a, b) => a - b) });
    }
    if (this.type === 'cible') {
      this.trial.targets = Array.from({ length: 5 }, () => [r2(0.12 + Math.random() * 0.76), r2(0.12 + Math.random() * 0.76)]);
    }
    if (this.type === 'fleches' || this.type === 'contraire') this.trial.arrows = Array.from({ length: 6 }, () => crypto.randomInt(4));
    if (this.type === 'intrus') {
      const [a, b] = LOOKALIKE[crypto.randomInt(LOOKALIKE.length)];
      const flip = crypto.randomInt(2) === 1;
      Object.assign(this.trial, { base: flip ? b : a, odd: flip ? a : b, pos: crypto.randomInt(20), size: 20 });
    }
    if (this.type === 'chrono') this.trial.target = CHRONO_TARGETS[crypto.randomInt(CHRONO_TARGETS.length)];
    if (this.type === 'ordre') this.trial.nums = shuffle(Array.from({ length: 12 }, (_, i) => i + 1));
    if (this.type === 'bulles') this.trial.bubbles = shuffle([...Array(12).fill(1), ...Array(3).fill(2), ...Array(5).fill(0)]); // 1 ballon, 2 cactus
    if (this.type === 'jumeaux') {
      const e = shuffle([...TWINS]).slice(0, 15);
      Object.assign(this.trial, { twin: e[0], grid: shuffle([...e, e[0]]) });
    }
    if (this.type === 'pigeon') {
      const yes = 3 + crypto.randomInt(3); // 3 à 5 qui volent sur 8
      const pick = (v, n) => shuffle(BIRDS.filter((b) => b[2] === v)).slice(0, n);
      this.trial.birds = shuffle([...pick(1, yes), ...pick(0, 8 - yes)]);
    }
    if (this.type === 'taupes') {
      const n = Math.floor((RFX.taupesMs - RFX.taupeUpMs) / RFX.taupeEveryMs) + 1;
      const bombs = new Set(shuffle([...Array(n).keys()].slice(2)).slice(0, 4));
      const cells = [];
      for (let i = 0; i < n; i++) {
        let c;
        do c = crypto.randomInt(12); while (cells.slice(-3).includes(c)); // jamais deux à la fois dans un trou
        cells.push(c);
      }
      this.trial.moles = cells.map((c, i) => [c, bombs.has(i) ? 1 : 0]);
      this.trial.max = n - bombs.size;
    }
    if (this.type === 'pareil') {
      const m = 3 + crypto.randomInt(7); // la bonne paire sort en 4e à 10e
      const frames = Array.from({ length: m }, () => shuffle([...TWINS]).slice(0, 2));
      const e = TWINS[crypto.randomInt(TWINS.length)];
      Object.assign(this.trial, { frames: [...frames, [e, e]], at: m * RFX.pareilStepMs });
    }
    if (this.type === 'zone') this.trial.center = r2(0.2 + Math.random() * 0.6);
    this.makeMore(this.trial);
    this.phase = 'ready';
    this.schedule(RFX.readyMs, () => this.go());
    this.changed();
  }

  // Épreuves de la 0.51. t.show = ce que les écrans reçoivent au départ, t.ms = durée
  makeMore(t) {
    switch (t.type) {
      case 'soleil': {
        const stops = [];
        for (let ms = between('soleilGo'); ms < RFX.soleilMs;) {
          const end = ms + between('soleilStop');
          stops.push([ms, end]);
          ms = end + between('soleilGo');
        }
        t.max = 100; // n = chemin parcouru, en %
        t.show = { stops, need: RFX.soleilNeedMs, grace: RFX.soleilGraceMs };
        t.ms = RFX.soleilMs;
        break;
      }
      case 'feinte': {
        const lights = [[0, 0]]; // 0 rouge, 1 à 5 autres couleurs, 9 vert
        let ms = RFX.feinteFirstMs;
        for (const c of shuffle([1, 2, 3, 4, 5]).slice(0, 2 + crypto.randomInt(3))) { lights.push([ms, c]); ms += between('feinte'); }
        t.at = ms;
        t.show = { lights: [...lights, [ms, 9]] };
        t.ms = ms + RFX.feinteExtraMs;
        break;
      }
      case 'son': {
        const sounds = [];
        let ms = RFX.sonFirstMs + crypto.randomInt(RFX.sonFirstMs);
        for (const d of shuffle([...DECOYS]).slice(0, 1 + crypto.randomInt(3))) { sounds.push([ms, d]); ms += between('son'); }
        t.at = ms;
        t.show = { sounds: [...sounds, [ms, 'clochette']] };
        t.ms = ms + RFX.sonExtraMs;
        break;
      }
      case 'meche':
        t.at = between('meche');
        t.show = { at: t.at };
        t.ms = t.at + RFX.mecheExtraMs;
        break;
      case 'attrape': {
        const drops = [];
        let ms = between('attrape');
        for (let i = 0; i < 6; i++) { drops.push([ms, r2(0.1 + Math.random() * 0.8)]); ms += between('attrape'); }
        t.max = drops.length;
        t.show = { drops, fall: RFX.attrapeFallMs };
        t.ms = drops.at(-1)[0] + RFX.attrapeFallMs + RFX.mecheExtraMs;
        break;
      }
      case 'mouche': // trajectoire : vitesses (rad/s) et départs, une par coup réussi, de plus en plus vite
        t.show = { flies: [0, 1, 2].map((i) => [r2(1.7 + i * 0.35 + Math.random() * 0.6), r2(Math.random() * 6), r2(2.1 + i * 0.35 + Math.random() * 0.6), r2(Math.random() * 6)]) };
        break;
      case 'coffre': {
        const notches = [r2(0.3 + Math.random() * 0.5)]; // en tours ; l'aiguille part d'en haut (0)
        while (notches.length < 3) notches.push(r2((notches.at(-1) + 0.25 + Math.random() * 0.5) % 1));
        t.show = { notches, period: RFX.coffrePeriodMs };
        break;
      }
      case 'tranche': {
        const kinds = shuffle([...Array(12).fill(1), ...Array(4).fill(0)]); // 1 fruit, 0 bombe
        let ms = 300;
        const items = kinds.map((k) => {
          const x = r2(0.12 + Math.random() * 0.76);
          const it = [ms, x, r2(0.12 + Math.random() * 0.76 - x), k ? 1 + crypto.randomInt(6) : 0];
          ms += between('tranche');
          return it;
        });
        t.max = 12;
        t.show = { items, air: RFX.trancheAirMs };
        t.ms = items.at(-1)[0] + RFX.trancheAirMs + 300;
        break;
      }
      case 'fil': {
        const pts = [];
        let left = crypto.randomInt(2) === 1;
        for (let i = 0; i < 7; i++) {
          pts.push([r2((left ? 0.12 : 0.62) + Math.random() * 0.26), r2(0.93 - i * 0.145)]);
          left = !left;
        }
        t.show = { pts };
        break;
      }
      case 'jacques': {
        const said = shuffle([1, 1, 1, 1, 1, 0, 0, 0]);
        const rien = said.lastIndexOf(1); // une seule fois : « Jacques a dit : ne touche pas ! »
        let prev = -1;
        t.show = {
          orders: said.map((j, i) => {
            let a;
            do a = crypto.randomInt(5); while (a === prev);
            prev = a;
            return [j, i === rien ? 'rien' : ACTIONS[a]];
          }),
          step: RFX.jacquesStepMs,
        };
        t.max = 8;
        t.ms = 8 * RFX.jacquesStepMs + 500;
        break;
      }
    }
  }

  go() {
    const t = this.trial;
    switch (t.type) {
      case 'feu':
        this.phase = 'wait';
        this.schedule(RFX.feuMinMs + crypto.randomInt(RFX.feuMaxMs - RFX.feuMinMs), () => {
          this.phase = 'go';
          t.startedAt = Date.now();
          this.schedule(RFX.feuGoMs, () => this.result());
          this.changed();
        });
        break;
      case 'taps':
        this.phase = 'go';
        t.startedAt = Date.now();
        this.schedule(RFX.tapsMs, () => this.result());
        break;
      case 'couleur':
        this.phase = 'go';
        t.startedAt = Date.now();
        this.schedule(RFX.couleurMs, () => this.result());
        break;
      case 'cible':
      case 'fleches':
      case 'intrus':
      case 'chrono':
      case 'ordre':
      case 'bulles':
      case 'jumeaux':
      case 'pigeon':
      case 'contraire':
      case 'taupes':
      case 'pareil':
      case 'zone':
      case 'soleil':
      case 'feinte':
      case 'son':
      case 'meche':
      case 'attrape':
      case 'mouche':
      case 'coffre':
      case 'tranche':
      case 'fil':
      case 'jacques':
        this.phase = 'go';
        t.startedAt = Date.now();
        this.schedule(t.type === 'chrono' ? t.target + RFX.chronoExtraMs
          : t.type === 'pareil' ? t.at + RFX.pareilExtraMs : t.ms ?? RFX[`${t.type}Ms`], () => this.result());
        break;
      case 'compte':
        this.phase = 'show';
        this.schedule(RFX.compteShowMs, () => {
          this.phase = 'go';
          t.startedAt = Date.now();
          this.schedule(RFX.compteMs, () => this.result());
          this.changed();
        });
        break;
    }
    this.changed();
  }

  // Temps de réaction annoncé par le téléphone, borné par ce que le serveur a vu
  rt(m) {
    const seen = Date.now() - this.trial.startedAt;
    const v = Number(m.rt);
    if (!Number.isFinite(v)) return seen;
    return Math.max(RFX.minRt, Math.min(Math.round(v), seen + 300));
  }

  allDone() {
    const t = this.trial;
    return this.active().every((p) => t.results.has(p.pid) || t.falseStart.has(p.pid));
  }

  onMessage(p, m) {
    const t = this.trial;
    if (m.t === 'rfx' && t && m.k === this.index) {
      this.onPlayerJoin(p);
      if (t.results.has(p.pid) || t.falseStart.has(p.pid)) {
        // Marathon et taupes : plusieurs envois (le compteur grimpe)
        if (!(MULTI.includes(t.type) && this.phase === 'go' && t.results.has(p.pid))) return;
      }
      if (t.type === 'feu') {
        if (this.phase === 'wait' || this.phase === 'ready') t.falseStart.add(p.pid);
        else if (this.phase === 'go') t.results.set(p.pid, { rt: this.rt(m), ok: true });
        else return;
      } else if (t.type === 'taps') {
        if (this.phase !== 'go') return;
        const elapsed = (Date.now() - t.startedAt) / 1000;
        const cap = Math.ceil((elapsed + 0.5) * RFX.maxTapsPerSec);
        const n = Math.max(0, Math.min(Math.floor(Number(m.n) || 0), cap));
        const prev = t.results.get(p.pid)?.n || 0;
        t.results.set(p.pid, { n: Math.max(prev, n), ok: true });
        return this.changedSoon();
      } else if (t.type === 'couleur') {
        if (this.phase !== 'go' || !Number.isInteger(m.c)) return;
        t.results.set(p.pid, { rt: this.rt(m), ok: m.c === t.ink, choice: m.c });
      } else if (t.type === 'compte') {
        if (this.phase !== 'go' || !Number.isInteger(m.c)) return;
        t.results.set(p.pid, { rt: this.rt(m), ok: m.c === t.n, choice: m.c });
      } else if (STEPS[t.type]) {
        if (this.phase !== 'go') return;
        const e = Math.max(0, Math.min(30, Math.floor(Number(m.e) || 0)));
        t.results.set(p.pid, { rt: Math.max(this.rt(m), STEPS[t.type] * RFX.minRt) + e * RFX.arrowPenaltyMs, ok: true, e });
      } else if (t.type === 'soleil') {
        if (this.phase !== 'go' || t.results.get(p.pid)?.n >= 100) return; // arrivé : c'est fini
        const seen = Date.now() - t.startedAt + 300;
        const n = Math.max(0, Math.min(Math.floor(Number(m.n) || 0), 100, Math.floor((seen / RFX.soleilNeedMs) * 100)));
        t.results.set(p.pid, { n, rt: Math.max(0, Math.min(Math.floor(Number(m.rt) || 0), seen)), ok: true });
        if (this.active().every((x) => t.results.get(x.pid)?.n >= 100)) this.schedule(600, () => this.result());
        return this.changedSoon();
      } else if (MULTI.includes(t.type)) {
        // n = taupes tapées − bombes (ou objets, fruits, ordres) ; à égalité, le plus rapide (rt = temps de réaction cumulé)
        if (this.phase !== 'go') return;
        const n = Math.max(0, Math.min(Math.floor(Number(m.n) || 0), t.max));
        t.results.set(p.pid, { n, rt: Math.max(n * RFX.minRt, Math.floor(Number(m.rt) || 0)), ok: true });
        return this.changedSoon();
      } else if (t.type === 'meche') {
        if (this.phase !== 'go') return;
        // rt = temps qui restait avant l'explosion ; trop tard = explosé (compté comme un faux départ)
        const v = t.at - Math.max(0, Math.round(Number(m.rt) || 0));
        if (v <= 0) t.falseStart.add(p.pid);
        else t.results.set(p.pid, { rt: v, ok: true });
      } else if (WAIT.includes(t.type)) {
        if (this.phase !== 'go') return;
        const seen = Date.now() - t.startedAt;
        const v = Math.min(Math.round(Number(m.rt) || 0), seen + 300) - t.at;
        if (v < 0) t.falseStart.add(p.pid);
        else t.results.set(p.pid, { rt: Math.max(RFX.minRt, v), ok: true });
      } else if (t.type === 'zone') {
        if (this.phase !== 'go') return;
        const seen = Date.now() - t.startedAt;
        const v = Math.max(0, Math.min(Math.round(Number(m.rt) || 0), seen + 300));
        // rt = écart avec le centre, en millièmes de la barre
        t.results.set(p.pid, { rt: Math.round(Math.abs(zonePos(v, RFX.zonePeriodMs) - t.center) * 1000), ok: true });
      } else if (t.type === 'intrus') {
        if (this.phase !== 'go' || !Number.isInteger(m.c)) return;
        t.results.set(p.pid, { rt: this.rt(m), ok: m.c === t.pos, choice: m.c });
      } else if (t.type === 'chrono') {
        if (this.phase !== 'go') return;
        // temps arrêté (borné à ce que le serveur a vu), et l'écart avec le temps demandé
        const seen = Date.now() - t.startedAt;
        const v = Math.max(0, Math.min(Math.round(Number(m.rt) || seen), seen + 300));
        t.results.set(p.pid, { rt: Math.abs(v - t.target), stopped: v, ok: true });
      }
      if (!MULTI.includes(t.type) && this.allDone()) this.schedule(600, () => this.result());
      this.changed();
      return;
    }
    this.hostCommand(p, m, () => {
      if (this.phase === 'intro' || this.phase === 'result') this.nextTrial();
      else if (this.phase === 'ready') this.go();
      else if (['wait', 'show'].includes(this.phase)) { /* on laisse finir l'attente */ }
      else this.result();
    });
  }

  onPlayerGone() {
    if (this.trial && ['go', 'wait'].includes(this.phase) && !MULTI.includes(this.trial.type)
        && this.active().length && this.allDone()) {
      this.schedule(600, () => this.result());
    }
  }

  // Classement de l'épreuve et points
  result() {
    if (this.phase === 'result') return;
    const t = this.trial;
    const valid = [...t.results].filter(([, r]) => r.ok);
    const multi = MULTI.includes(t.type);
    if (multi) valid.sort((a, b) => b[1].n - a[1].n || (a[1].rt ?? 0) - (b[1].rt ?? 0));
    else valid.sort((a, b) => a[1].rt - b[1].rt);
    t.order = [];
    let place = 0;
    let prevKey = null;
    valid.forEach(([pid, r], i) => {
      const key = multi ? `${r.n}-${r.rt ?? 0}` : r.rt;
      if (key !== prevKey) { place = i; prevKey = key; }
      if (multi && r.n === 0) return;
      const pts = RFX.points[Math.min(place, RFX.points.length - 1)];
      this.addPoints(pid, pts);
      t.order.push({ pid, place: place + 1, ...r, pts });
    });
    this.phase = 'result';
    const last = this.index === this.seq.length - 1;
    this.schedule(RFX.resultMs, () => (last ? this.podium(RFX.podiumMs) : this.nextTrial()));
    this.changed();
  }

  publicState() {
    const s = { ...this.base('reflexes'), index: this.index, count: this.seq.length };
    const t = this.trial;
    if (!t || this.phase === 'podium' || this.phase === 'intro') return s;
    s.type = t.type;
    s.done = [...t.results.keys()];
    s.falseStart = [...t.falseStart];
    if (MULTI.includes(t.type)) s.taps = Object.fromEntries([...t.results].map(([pid, r]) => [pid, r.n]));
    if (t.type === 'couleur' && this.phase !== 'ready') { s.word = t.word; s.ink = t.ink; }
    if (t.type === 'compte') {
      if (this.phase === 'show') { s.emoji = t.emoji; s.cells = t.cells; }
      if (this.phase === 'go' || this.phase === 'result') s.options = t.options;
    }
    // Ce que les téléphones doivent afficher, seulement une fois l'épreuve lancée
    if (this.phase === 'go' || this.phase === 'result') {
      if (t.show) Object.assign(s, t.show);
      if (t.type === 'cible') s.targets = t.targets;
      if (t.type === 'fleches' || t.type === 'contraire') s.arrows = t.arrows;
      if (t.type === 'ordre') s.nums = t.nums;
      if (t.type === 'bulles') s.bubbles = t.bubbles;
      if (t.type === 'jumeaux') Object.assign(s, { grid: t.grid, twin: t.twin });
      if (t.type === 'pigeon') s.birds = t.birds;
      if (t.type === 'taupes') Object.assign(s, { moles: t.moles, every: RFX.taupeEveryMs, up: RFX.taupeUpMs });
      if (t.type === 'pareil') Object.assign(s, { frames: t.frames, step: RFX.pareilStepMs });
      if (t.type === 'zone') Object.assign(s, { center: t.center, period: RFX.zonePeriodMs });
      if (t.type === 'intrus') Object.assign(s, { base: t.base, odd: t.odd, pos: t.pos, size: t.size });
    }
    if (t.type === 'chrono') s.target = t.target;
    if (this.phase === 'result') {
      s.order = t.order;
      if (t.type === 'compte') { s.answer = t.n; s.emoji = t.emoji; s.cells = t.cells; }
    }
    return s;
  }

  playerState(pid) {
    const t = this.trial;
    const r = this.ranking().find((x) => x.pid === pid);
    const mine = t?.results.get(pid);
    return {
      done: !!mine || !!t?.falseStart.has(pid),
      falseStart: !!t?.falseStart.has(pid),
      result: mine ?? null,
      place: this.phase === 'result' ? (t.order.find((o) => o.pid === pid)?.place ?? null) : null,
      gain: this.phase === 'result' ? (this.gains.get(pid) || 0) : null,
      score: r?.score ?? 0,
      rank: r?.rank ?? null,
      players: this.ranking().length,
    };
  }
}
