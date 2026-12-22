// Réglages de la page /admin, gardés dans admin.json à la racine du dossier (hors dépôt) :
// empreinte du mot de passe, accès hors de la maison, jeux masqués.
// Mot de passe perdu : supprimer admin.json, redémarrer le service, puis rouvrir
// http://localhost:4100/admin sur le PC du serveur.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const file = process.env.PB_ADMIN_FILE || path.resolve(here, '../../admin.json');

const defaults = { hash: '', remote: false, hidden: [] };
let data = { ...defaults };
try {
  data = { ...defaults, ...JSON.parse(fs.readFileSync(file, 'utf8')) };
  if (!Array.isArray(data.hidden)) data.hidden = [];
} catch (e) {
  if (e.code !== 'ENOENT') console.warn('[admin] admin.json illisible :', e.message);
}

export const settings = {
  get hash() { return data.hash; },
  get remote() { return data.remote === true; },
  get hidden() { return data.hidden; },
  isHidden: (id) => data.hidden.includes(id),
  save(patch) {
    const next = { ...data, ...patch };
    const tmp = `${file}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(next, null, 2), { mode: 0o600 });
    fs.renameSync(tmp, file);
    data = next;
  },
};
