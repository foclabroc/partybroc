// Contenu des jeux modifiable depuis /admin : description de chaque table, vérifications,
// recherche, ajout, modification, désactivation.
import { db } from './db.js';

const text = (k, label, o = {}) => ({ k, label, type: 'text', max: 200, required: true, ...o });
const long = (k, label, o = {}) => text(k, label, { type: 'long', max: 300, ...o });
const num = (k, label, values, names) => ({ k, label, type: 'choice', values, names, required: true });
const DIFF = num('difficulty', 'Difficulté', [1, 2, 3], ['Facile', 'Moyen', 'Difficile']);
const hole = (v) => ((v.match(/_{2,}/g) || []).length === 1 ? null : 'Mets un seul trou, écrit ___ (trois tirets bas)');

export const CONTENT = {
  quiz: { table: 'pb_quiz_questions', title: 'Quiz culture G', note: 'Aussi : Duel fatal (questions normales) et défis du Jeu de l’oie', main: 'question', fields: [
    text('category', 'Catégorie', { max: 40, list: true }), DIFF, long('question', 'Question'), text('good', 'Bonne réponse', { max: 80 }),
    text('bad1', 'Mauvaise réponse 1', { max: 80 }), text('bad2', 'Mauvaise réponse 2', { max: 80 }), text('bad3', 'Mauvaise réponse 3', { max: 80 })] },
  enfants: { table: 'pb_fatal_kids', title: 'Duel fatal : enfants', note: 'À répondre à voix haute : une seule réponse courte', main: 'question', fields: [
    num('level', 'Âge', [1, 2], ['7-10 ans', '11-16 ans']), text('category', 'Catégorie', { max: 40, list: true }), long('question', 'Question', { max: 140 }), text('good', 'Réponse', { max: 60 })] },
  selon: { table: 'pb_selon_prompts', title: 'Selon vous, qui… ?', note: 'La suite de « Selon vous, qui… », sans point d’interrogation. Ex. : est le plus drôle', main: 'prompt', fields: [
    num('theme', 'Thème', ['plus', 'noel'], ['Le plus…', 'Noël']), long('prompt', 'Selon vous, qui…', { max: 90, check: (v) => (/[?]\s*$/.test(v) || /^qui\s/i.test(v) ? 'Seulement la suite, sans « qui » ni « ? »' : null) })] },
  susceptible: { table: 'pb_qdn_prompts', title: 'Susceptible de…', note: 'La suite de « Qui est le plus susceptible de… ». Ex. : oublier ses clés', main: 'prompt', fields: [long('prompt', 'Qui est le plus susceptible de…', { max: 90 })] },
  dessin: { table: 'pb_dessin_words', title: 'Mots à dessiner', note: 'Dessin à deviner et Duel de dessin', main: 'word', fields: [text('word', 'Mot', { max: 40 }), DIFF] },
  mime: { table: 'pb_mime_words', title: 'Mots à mimer', note: 'Mime express', main: 'word', fields: [
    text('word', 'Mot ou action', { max: 60 }), text('alts', 'Autres réponses acceptées (séparées par |)', { required: false, max: 200 }), text('category', 'Catégorie', { max: 40, list: true }), num('difficulty', 'Difficulté', [1, 2], ['Facile', 'Difficile'])] },
  droles: { table: 'pb_drl_prompts', title: 'Réponses drôles', note: 'La phrase à compléter, avec ___ pour le trou', main: 'prompt', fields: [long('prompt', 'Phrase', { check: hole })] },
  quiadit: { table: 'pb_qad_prompts', title: 'Qui a dit ça ?', note: 'Une question personnelle. Ex. : Ton plat préféré', main: 'prompt', fields: [long('prompt', 'Question', { max: 140 })] },
  vraifaux: { table: 'pb_vf_statements', title: 'Vrai ou faux', note: 'Le dernier debout', main: 'statement', fields: [
    long('statement', 'Affirmation'), { k: 'truth', label: 'C’est…', type: 'choice', values: [true, false], names: ['Vrai', 'Faux'], required: true }, long('explain', 'Explication', { required: false })] },
  prix: { table: 'pb_jp_items', title: 'Le juste prix', note: 'Prix moyen en euros', main: 'name', fields: [
    text('emoji', 'Emoji', { max: 8 }), text('name', 'Objet', { max: 60 }), text('detail', 'Détail', { required: false, max: 80 }), { k: 'price', label: 'Prix (€)', type: 'number', required: true, min: 0.01, maxN: 9999999 }] },
  rebus: { table: 'pb_rebus', title: 'Emoji rébus', note: '', main: 'answer', fields: [
    text('emojis', 'Emojis', { max: 60 }), text('answer', 'Réponse', { max: 80 }), text('category', 'Catégorie', { max: 40, list: true }),
    text('wrong1', 'Mauvaise réponse 1', { max: 80 }), text('wrong2', 'Mauvaise réponse 2', { max: 80 }), text('wrong3', 'Mauvaise réponse 3', { max: 80 }), long('hint', 'Explication', { required: false })] },
  expressions: { table: 'pb_expressions', title: 'Expressions à trous', note: 'Avec ___ à la place du mot caché', main: 'text', fields: [
    long('text', 'Expression', { check: hole }), text('answer', 'Mot caché', { max: 60 }), text('wrong1', 'Faux mot 1', { max: 60 }), text('wrong2', 'Faux mot 2', { max: 60 }), text('wrong3', 'Faux mot 3', { max: 60 }), long('meaning', 'Ce que ça veut dire'), DIFF] },
};

export class BadInput extends Error {}

// Colonnes : le Quiz range ses 3 mauvaises réponses dans un tableau
const isQuiz = (c) => c.table === 'pb_quiz_questions';
const selectOf = (c) => c.fields.map((f) => (isQuiz(c) && /^bad\d$/.test(f.k) ? `bad[${f.k[3]}] as ${f.k}` : f.k === 'price' ? 'price::float8 as price' : f.k)).join(', ');
const FROM = 'àâäáãéèêëíîïìóôöòõúùûüçñ’';
const TO = 'aaaaaeeeeiiiiooooouuuucn\'';
export const plain = (col) => `translate(lower(${col}::text), '${FROM}', '${TO.replace("'", "''")}')`;
export const plainJs = (s) => [...s.toLowerCase()].map((ch) => { const i = FROM.indexOf(ch); return i < 0 ? ch : TO[i]; }).join('');

export function table(key) {
  const c = Object.hasOwn(CONTENT, key) ? CONTENT[key] : null;
  if (!c) throw new BadInput('Liste inconnue');
  return c;
}

export function clean(c, row) {
  const out = {};
  for (const f of c.fields) {
    let v = row?.[f.k];
    if (f.type === 'choice') {
      const i = f.values.findIndex((x) => String(x) === String(v));
      if (i < 0) throw new BadInput(`${f.label} : choisis une valeur`);
      v = f.values[i];
    } else if (f.type === 'number') {
      v = Number(String(v ?? '').replace(',', '.').replace(/[^\d.]/g, ''));
      if (!(v >= f.min && v <= f.maxN)) throw new BadInput(`${f.label} : nombre incorrect`);
      v = Math.round(v * 100) / 100;
    } else {
      v = String(v ?? '').normalize('NFC').replace(/[\u0000-\u001f\u007f]/g, ' ').replace(/\s+/g, ' ').trim();
      if (!v && f.required) throw new BadInput(`${f.label} : à remplir`);
      if ([...v].length > f.max) throw new BadInput(`${f.label} : ${f.max} caractères maximum`);
      const bad = v && f.check?.(v);
      if (bad) throw new BadInput(`${f.label} : ${bad}`);
      if (/_{2,}/.test(v)) v = v.replace(/_{2,}/g, '___');
    }
    out[f.k] = v;
  }
  // Réponses toutes différentes
  const answers = c.fields.filter((f) => /^(good|answer|bad\d|wrong\d)$/.test(f.k)).map((f) => plainJs(String(out[f.k])));
  if (new Set(answers).size !== answers.length) throw new BadInput('Deux réponses sont identiques');
  return out;
}

function columns(c, row) {
  const cols = [], vals = [];
  for (const f of c.fields) {
    if (isQuiz(c) && /^bad\d$/.test(f.k)) continue;
    cols.push(f.k); vals.push(row[f.k]);
  }
  if (isQuiz(c)) { cols.push('bad'); vals.push([row.bad1, row.bad2, row.bad3]); }
  return { cols, vals };
}

export const content = {
  async summary() {
    const out = [];
    for (const [key, c] of Object.entries(CONTENT)) {
      let n = null, off = 0;
      try {
        const r = await db.run(`select count(*) filter (where active)::int as n, count(*) filter (where not active)::int as off from pb.${c.table}`);
        n = r.rows[0].n; off = r.rows[0].off;
      } catch { /* table pas encore créée : n = null */ }
      out.push({ key, title: c.title, note: c.note, main: c.main, n, off, fields: c.fields.map(({ check, ...f }) => f) });
    }
    return out;
  },

  async list(key, { q = '', page = 0, state = 'all', category = '', size = 50 } = {}) {
    const c = table(key);
    const where = [], p = [];
    for (const w of plainJs(q).split(/\s+/).filter(Boolean).slice(0, 12)) {
      p.push(`%${w.replace(/[\\%_]/g, '\\$&')}%`);
      const cols = c.fields.filter((f) => f.type === 'text' || f.type === 'long').map((f) => (isQuiz(c) && /^bad\d$/.test(f.k) ? `bad[${f.k[3]}]` : f.k));
      where.push(plain(`concat_ws(' ', ${cols.join(', ')})`) + ` like $${p.length}`);
    }
    if (state === 'on') where.push('active');
    if (state === 'off') where.push('not active');
    const hasCat = c.fields.some((f) => f.k === 'category');
    if (category && hasCat) { p.push(category); where.push(`category = $${p.length}`); }
    const w = where.length ? `where ${where.join(' and ')}` : '';
    const total = (await db.run(`select count(*)::int as n from pb.${c.table} ${w}`, p)).rows[0].n;
    const rows = (await db.run(`select id, active, ${selectOf(c)} from pb.${c.table} ${w} order by id desc limit ${size} offset ${Math.max(0, page | 0) * size}`, p)).rows;
    const categories = hasCat ? (await db.run(`select category, count(*)::int as n from pb.${c.table} group by 1 order by 1`)).rows : [];
    return { total, rows, size, categories };
  },

  async save(key, id, row) {
    const c = table(key);
    const { cols, vals } = columns(c, clean(c, row));
    try {
      if (id) {
        const r = await db.run(`update pb.${c.table} set ${cols.map((k, i) => `${k} = $${i + 2}`).join(', ')} where id = $1`, [id, ...vals]);
        if (!r.rowCount) throw new BadInput('Cette ligne n’existe plus');
        return id;
      }
      const r = await db.run(`insert into pb.${c.table} (${cols.join(', ')}) values (${cols.map((_, i) => `$${i + 1}`).join(', ')}) returning id`, vals);
      return r.rows[0].id;
    } catch (e) {
      if (e.code === '23505') throw new BadInput('Elle existe déjà dans la liste');
      throw e;
    }
  },

  async active(key, id, on) { await db.run(`update pb.${table(key).table} set active = $2 where id = $1`, [id, on]); },
  async remove(key, id) { await db.run(`delete from pb.${table(key).table} where id = $1`, [id]); },

  // Une ligne = une question, champs séparés par « ; » (ou tabulation), dans l'ordre des champs
  async bulk(key, raw) {
    const c = table(key);
    const res = { added: 0, errors: [] };
    const lines = String(raw).split(/\r?\n/).filter((l) => l.trim()).slice(0, 500);
    for (const [i, line] of lines.entries()) {
      const cells = line.split(line.includes('\t') ? '\t' : /\s*;\s*/);
      const row = {};
      c.fields.forEach((f, j) => {
        let v = cells[j]?.trim();
        // Choix écrits en toutes lettres : « Facile », « 7-10 ans », « Vrai »
        if (f.type === 'choice') { const k = f.names.findIndex((n) => plainJs(n) === plainJs(v ?? '')); if (k >= 0) v = f.values[k]; }
        row[f.k] = v;
      });
      try {
        if (cells.length > c.fields.length) throw new BadInput('trop de colonnes');
        await this.save(key, null, row);
        res.added++;
      } catch (e) {
        if (!(e instanceof BadInput)) throw e;
        res.errors.push(`Ligne ${i + 1} : ${e.message}`);
      }
    }
    return res;
  },

  // Sauvegarde de toutes les listes (fichier .json) ; à l'import, on ajoute seulement ce qui manque
  async exportAll() {
    const lists = {};
    for (const [key, c] of Object.entries(CONTENT)) {
      try { lists[key] = (await db.run(`select active, ${selectOf(c)} from pb.${c.table} order by id`)).rows; } catch (e) { if (e.code !== '42P01') throw e; }
    }
    return { app: 'partybroc', version: 1, date: new Date().toISOString(), lists };
  },

  async importAll(data) {
    if (data?.app !== 'partybroc' || !data.lists || typeof data.lists !== 'object') throw new BadInput('Ce n’est pas une sauvegarde de PartyBroc');
    const res = { added: 0, same: 0, bad: 0 };
    for (const key of Object.keys(CONTENT)) {
      if (!Array.isArray(data.lists[key])) continue;
      const c = CONTENT[key];
      for (const row of data.lists[key].slice(0, 20000)) {
        let clean1;
        try { clean1 = clean(c, row); } catch { res.bad++; continue; }
        const { cols, vals } = columns(c, clean1);
        cols.push('active'); vals.push(row.active !== false);
        const r = await db.run(`insert into pb.${c.table} (${cols.join(', ')}) values (${cols.map((_, i) => `$${i + 1}`).join(', ')}) on conflict do nothing`, vals);
        if (r.rowCount) res.added++; else res.same++;
      }
    }
    return res;
  },
};

// Texte affiché par un jeu → où le retrouver dans les listes (bouton « Corriger » de l'accueil)
const BY_GAME = { quiz: ['quiz', 'question'], fatal: ['quiz', 'question'], oie: ['quiz', 'question'], droles: ['droles', 'prompt'], quiadit: ['quiadit', 'prompt'], survie: ['vraifaux', 'statement'],
  justeprix: ['prix', 'name'], rebus: ['rebus', 'emojis'], expressions: ['expressions', 'text'], dessin: ['dessin', 'word'], mime: ['mime', 'word'], quidenous: ['selon', 'prompt'] };
export function shownBy(state) {
  const [key, field] = BY_GAME[state?.id] ?? [];
  let t = key && (state[field] ?? (state.defi && state.defi.question));
  if (typeof t !== 'string' || !t) return null;
  if (state.id === 'fatal' && state.level) return { key: 'enfants', text: t, find: t };
  if (state.id === 'quidenous') {
    const old = t.match(/^Qui est le plus susceptible d(?:e |’)(.*) \?$/);
    return old ? { key: 'susceptible', text: t, find: old[1] } : { key, text: t, find: t.replace(/^Qui /, '').replace(/ \?$/, '') };
  }
  return { key, text: t, find: t.replace(/_{2,}/g, '___') };
}
