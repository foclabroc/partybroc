"""Fabrique sql/17_mimes.sql depuis tools/mimes_data.py (Mime express).

    python tools/mimes_sql.py

Vérifie : pas de doublon (accents et majuscules ignorés), difficulté 1 ou 2.
"""
import pathlib
import sys
import unicodedata

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from mimes_data import MIMES  # noqa: E402


def fold(s):
    s = unicodedata.normalize('NFD', s.lower())
    return ''.join(c for c in s if c.isalnum())


def q(s):
    return "'" + s.replace("'", "''") + "'"


rows, seen = [], set()
for cat, levels in MIMES.items():
    for diff, items in levels.items():
        assert diff in (1, 2), diff
        for it in items:
            parts = [p.strip() for p in it.split('|') if p.strip()]
            word = parts[0]
            key = fold(word)
            assert key not in seen, f'doublon : {word}'
            seen.add(key)
            rows.append((word, '|'.join(parts[1:]), cat, diff))

out = pathlib.Path(__file__).parent.parent / 'sql' / '17_mimes.sql'
lines = [
    '-- PartyBroc : « Mime express » (mots à mimer). Relançable.',
    '-- Fabriqué par tools/mimes_sql.py depuis tools/mimes_data.py : modifier le .py puis relancer.',
    '-- À lancer dans la base party, avec le rôle partybroc :',
    '--',
    '--   psql -h localhost -U partybroc -d party -f sql\\17_mimes.sql',
    '',
    '\\set ON_ERROR_STOP on',
    "SET client_encoding = 'UTF8';",
    'BEGIN;',
    'SET search_path = pb;',
    '',
    'CREATE TABLE IF NOT EXISTS pb_mime_words (',
    '  id         integer  GENERATED ALWAYS AS IDENTITY PRIMARY KEY,',
    '  word       text     NOT NULL UNIQUE,',
    "  alts       text     NOT NULL DEFAULT '',   -- autres réponses acceptées, séparées par |",
    '  category   text     NOT NULL,',
    '  difficulty smallint NOT NULL DEFAULT 1 CHECK (difficulty BETWEEN 1 AND 2),',
    '  active     boolean  NOT NULL DEFAULT true',
    ');',
    '',
    'INSERT INTO pb_mime_words (word, alts, category, difficulty) VALUES',
    ',\n'.join(f'  ({q(w)}, {q(a)}, {q(c)}, {d})' for w, a, c, d in rows),
    'ON CONFLICT (word) DO UPDATE SET alts = excluded.alts, category = excluded.category, difficulty = excluded.difficulty;',
    '',
    'COMMIT;',
    '',
    "SELECT category, difficulty, count(*) AS mots FROM pb_mime_words WHERE active GROUP BY 1, 2 ORDER BY 1, 2;",
    "\\echo 'Mots du Mime express prêts.'",
    '',
]
out.write_text('\n'.join(lines), encoding='utf-8')
print(f'{len(rows)} mots → {out}')
