// Fabrique sql/18_admin.sql depuis les questions du code (fatal_data.js, quidenous_data.js) :
//   node tools/admin_sql.mjs
import fs from 'node:fs';
import { KIDS_7_10, KIDS_11_16 } from '../server/src/games/fatal_data.js';
import { LE_PLUS, NOEL } from '../server/src/games/quidenous_data.js';

const s = (t) => `'${t.replace(/'/g, "''")}'`;
const kids = [...KIDS_7_10, ...KIDS_11_16];
const selon = [...LE_PLUS.map((t) => ['plus', t]), ...NOEL.map((t) => ['noel', t])];
for (const l of [kids.map((q) => q.question), selon.map((x) => x[1])]) {
  const twice = l.filter((x, i) => l.indexOf(x) !== i);
  if (twice.length) throw new Error('doublons : ' + twice.join(' / '));
}
fs.writeFileSync(new URL('../sql/18_admin.sql', import.meta.url), `-- PartyBroc : questions modifiables depuis la page /admin. Relançable.
-- (questions enfants du Duel fatal, et « Selon vous, qui… ? »)
-- Fabriqué par tools/admin_sql.mjs. Relancer ajoute ce qui manque, sans toucher à tes modifications.
-- À lancer dans la base party, avec le rôle partybroc :
--
--   psql -h localhost -U partybroc -d party -f sql\\18_admin.sql

\\set ON_ERROR_STOP on
SET client_encoding = 'UTF8';
BEGIN;
SET search_path = pb;

CREATE TABLE IF NOT EXISTS pb_fatal_kids (
  id       integer  GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  level    smallint NOT NULL CHECK (level BETWEEN 1 AND 2),   -- 1 = 7-10 ans, 2 = 11-16 ans
  category text     NOT NULL,
  question text     NOT NULL UNIQUE,
  good     text     NOT NULL,
  active   boolean  NOT NULL DEFAULT true
);

CREATE TABLE IF NOT EXISTS pb_selon_prompts (
  id     integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  theme  text    NOT NULL CHECK (theme IN ('plus', 'noel')),
  prompt text    NOT NULL UNIQUE,   -- la suite de « Selon vous, qui… »
  active boolean NOT NULL DEFAULT true
);

INSERT INTO pb_fatal_kids (level, category, question, good) VALUES
${kids.map((q) => `  (${q.level}, ${s(q.category)}, ${s(q.question)}, ${s(q.good)})`).join(',\n')}
ON CONFLICT (question) DO NOTHING;

INSERT INTO pb_selon_prompts (theme, prompt) VALUES
${selon.map(([t, p]) => `  (${s(t)}, ${s(p)})`).join(',\n')}
ON CONFLICT (prompt) DO NOTHING;

COMMIT;

SELECT 'Duel fatal enfants' AS liste, count(*) AS questions FROM pb_fatal_kids UNION ALL SELECT 'Selon vous, qui', count(*) FROM pb_selon_prompts;
\\echo 'Questions de la page admin prêtes.'
`);
