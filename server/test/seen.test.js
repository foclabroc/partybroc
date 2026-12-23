// Questions déjà posées : gardées après un redémarrage, jamais vues d'abord, puis les plus anciennes.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'pb-vus-'));
const file = path.join(dir, 'vus.json');
const run = (code) => execFileSync(process.execPath, ['--input-type=module', '-e', `import { seen, saveSeen, pickFresh } from './src/seen.js';
${code}`], { env: { ...process.env, PB_SEEN_FILE: file }, encoding: 'utf8' }).trim();

run(`for (const k of [3, 1, 2, 3]) seen('quiz').add(k); seen('zoom').add('🐶'); saveSeen();`);
assert.deepEqual(JSON.parse(fs.readFileSync(file, 'utf8')), { quiz: [1, 2, 3], zoom: ['🐶'] });
console.log('  ✔ enregistré, la dernière posée à la fin');

const pick = (n) => JSON.parse(run(`const p = [1, 2, 3, 4, 5].map((id) => ({ id })); console.log(JSON.stringify(pickFresh(p, ${n}, seen('quiz')).map((x) => x.id)));`));
assert.deepEqual(pick(2).sort(), [4, 5]);
assert.deepEqual(pick(4).slice(2), [1, 2]);
console.log('  ✔ après un redémarrage : les nouvelles d’abord, puis les plus anciennes');

fs.writeFileSync(file, '{pas du json');
assert.deepEqual(run(`console.log(seen('quiz').size)`), '0');
console.log('  ✔ fichier abîmé : on repart de zéro');

// Duel fatal d'un soir à l'autre : aucune question commune (questions enfants, sans base)
fs.rmSync(file);
const soir = () => JSON.parse(run(`process.env.PB_DB_URL = ''; const { FatalGame } = await import('./src/games/fatal.js');
  const pl = new Map(['a', 'b', 'c'].map((pid) => [pid, { pid, name: pid, connected: true }]));
  const g = await FatalGame.create({ players: pl, hostPid: 'a', used: {} }, { questions: 'Enfants 7-16 ans' }, { changed() {}, finished() {} });
  const l = []; for (let i = 0; i < 60; i++) { g.pair = ['a', 'b']; g.hand = 0; g.nextQuestion(); g.markUsed(); l.push(g.cur.question); }
  saveSeen(); console.log(JSON.stringify(l)); process.exit(0);`));
const [s1, s2] = [soir(), soir()];
assert.equal(new Set([...s1, ...s2]).size, 120);
console.log('  ✔ Duel fatal, deux soirs de suite : 120 questions différentes');
fs.rmSync(dir, { recursive: true });
console.log('\n4 étapes OK');
