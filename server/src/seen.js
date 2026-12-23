// Ce qui a déjà été posé (questions, mots, musiques, films…), pour tous les salons, gardé d'un jour
// à l'autre dans vus.json à la racine du dossier (hors dépôt). Un jeu prend d'abord ce qui n'est
// jamais sorti, puis ce qui est sorti il y a le plus longtemps.
// Repartir de zéro : arrêter le service, supprimer vus.json, redémarrer.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { shuffle } from './games/common.js';

const here = path.dirname(fileURLToPath(import.meta.url));
// Tests (PB_FAST) : rien sur le disque, sauf si un fichier est demandé
const file = process.env.PB_SEEN_FILE || (process.env.PB_FAST ? null : path.resolve(here, '../../vus.json'));
const MAX = 5000; // par sorte

const kinds = new Map();
let timer = null;

// Ensemble rangé du plus ancien au plus récent : revoir une question la remet à la fin
class Seen extends Set {
  add(k) {
    super.delete(k);
    super.add(k);
    if (this.size > MAX) super.delete(this.values().next().value);
    if (file) timer ??= setTimeout(saveSeen, 1000).unref();
    return this;
  }
}

export function seen(kind) {
  if (!kinds.has(kind)) kinds.set(kind, new Seen());
  return kinds.get(kind);
}

export function saveSeen() {
  if (!timer) return;
  clearTimeout(timer);
  timer = null;
  try {
    fs.writeFileSync(`${file}.tmp`, JSON.stringify(Object.fromEntries([...kinds].map(([k, s]) => [k, [...s]]))));
    fs.renameSync(`${file}.tmp`, file);
  } catch (e) { console.warn('[vus] vus.json non enregistré :', e.message); }
}

if (file) {
  try {
    for (const [kind, list] of Object.entries(JSON.parse(fs.readFileSync(file, 'utf8')))) {
      const s = seen(kind);
      if (Array.isArray(list)) for (const k of list) Set.prototype.add.call(s, k);
    }
  } catch (e) { if (e.code !== 'ENOENT') console.warn('[vus] vus.json illisible, on repart de zéro :', e.message); }
}

// n éléments de pool : les jamais vus d'abord (au hasard), puis les plus anciens
export function pickFresh(pool, n, used, key = (x) => x.id) {
  const rank = new Map([...(used ?? [])].map((k, i) => [k, i]));
  return shuffle([...pool]).map((x) => [rank.get(key(x)) ?? -1, x]).sort((a, b) => a[0] - b[0]).slice(0, n).map(([, x]) => x);
}
