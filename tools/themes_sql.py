"""Fabrique sql/20_themes.sql (thèmes du Quiz) depuis themes_data.txt. Refuse doublons et réponses répétées."""
import collections, pathlib, re, sys
ici = pathlib.Path(__file__).parent
themes, cur = collections.OrderedDict(), None
vues, erreurs = set(), []
for n, l in enumerate((ici / 'themes_data.txt').read_text('utf-8').splitlines(), 1):
    if not l.strip() or l.startswith('#'): continue
    if l.startswith('== '): cur = themes.setdefault(l[3:].strip(), []); continue
    p = [x.strip() for x in l.split('|')]
    if len(p) != 6 or p[0] not in '123' or not all(p): erreurs.append(f'ligne {n} : format'); continue
    if len({x.lower() for x in p[2:]}) != 4: erreurs.append(f'ligne {n} : réponses répétées')
    if p[1].lower() in vues: erreurs.append(f'ligne {n} : doublon')
    if "'" in l: erreurs.append(f'ligne {n} : apostrophe droite')
    if len(p[1]) > 140 or max(map(len, p[2:])) > 40: erreurs.append(f'ligne {n} : trop long')
    vues.add(p[1].lower()); cur.append(p)
for t, q in themes.items(): print(t, len(q), dict(sorted(collections.Counter(x[0] for x in q).items())))
if erreurs: sys.exit('\n'.join(erreurs))
val = ',\n'.join(f"  ('{t}', {p[0]}, '{p[1]}', '{p[2]}', ARRAY['{p[3]}', '{p[4]}', '{p[5]}'])" for t, q in themes.items() for p in q)
noms = ', '.join(f"'{t}'" for t in themes)
(ici.parent / 'sql' / '20_themes.sql').write_text(f"""-- PartyBroc : thèmes du Quiz ({' ; '.join(f'{t} : {len(q)} questions' for t, q in themes.items())}). Relançable.
-- Fabriqué par tools/themes_sql.py depuis tools/themes_data.txt. À lancer APRÈS 02_quiz.sql :
--
--   psql -h localhost -U partybroc -d party -f 20_themes.sql
--
-- Ces catégories ne sortent que si l'hôte choisit le thème (QUIZ_THEMES de server/src/db.js).

\\set ON_ERROR_STOP on
SET client_encoding = 'UTF8';
BEGIN;
SET search_path = pb;

INSERT INTO pb_quiz_questions (category, difficulty, question, good, bad) VALUES
{val}
ON CONFLICT (question) DO NOTHING;

COMMIT;

SELECT category AS theme, count(*) AS questions FROM pb_quiz_questions WHERE category IN ({noms}) AND active GROUP BY 1 ORDER BY 1;
""", 'utf-8')
