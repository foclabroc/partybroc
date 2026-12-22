// Réglages de la page /admin, gardés dans admin.json à la racine du dossier (hors dépôt) :
// empreinte du mot de passe, accès hors de la maison, jeux masqués, réglages par défaut des
// jeux, playlists Deezer ajoutées au Blind test.
// Mot de passe perdu : supprimer admin.json, redémarrer le service, puis rouvrir
// http://localhost:4100/admin sur le PC du serveur.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const file = process.env.PB_ADMIN_FILE || path.resolve(here, '../../admin.json');

const defaults = { hash: '', remote: false, hidden: [], options: {}, playlists: [] };
let data = { ...defaults };
try {
  data = { ...defaults, ...JSON.parse(fs.readFileSync(file, 'utf8')) };
  if (!Array.isArray(data.hidden)) data.hidden = [];
  if (!data.options || typeof data.options !== 'object') data.options = {};
  if (!Array.isArray(data.playlists)) data.playlists = [];
} catch (e) {
  if (e.code !== 'ENOENT') console.warn('[admin] admin.json illisible :', e.message);
}

export const settings = {
  get hash() { return data.hash; },
  get remote() { return data.remote === true; },
  get hidden() { return data.hidden; },
  get options() { return data.options; },       // { jeu: { réglage: valeur } }, seulement ce qui change
  get playlists() { return data.playlists; },   // [{ name, id, title, mix }]
  // Valeur de départ d'un réglage : celle choisie dans /admin si elle existe toujours, sinon celle du jeu
  optionOf(game, key, o) {
    const v = data.options[game]?.[key];
    return o.values.includes(v) ? v : o.def;
  },
  isHidden: (id) => data.hidden.includes(id),
  save(patch) {
    const next = { ...data, ...patch };
    const tmp = `${file}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(next, null, 2), { mode: 0o600 });
    fs.renameSync(tmp, file);
    data = next;
  },
};
