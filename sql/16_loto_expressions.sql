-- PartyBroc : expressions des numéros du Loto modifiées dans un salon permanent. Relançable.
-- À lancer dans la base party, avec le rôle partybroc, après 06_salons.sql :
--
--   psql -h localhost -U partybroc -d party -f 16_loto_expressions.sql
--
-- Un numéro absent garde l'expression par défaut (NICKNAMES dans server/src/games/loto.js) ;
-- texte vide = pas d'expression pour ce numéro.

\set ON_ERROR_STOP on
SET client_encoding = 'UTF8';
BEGIN;
SET search_path = pb;

CREATE TABLE IF NOT EXISTS pb_loto_nicks (
  code       text        NOT NULL REFERENCES pb_rooms (code) ON DELETE CASCADE,
  n          smallint    NOT NULL CHECK (n BETWEEN 1 AND 90),
  text       text        NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (code, n)
);

COMMIT;

\echo 'Expressions du Loto prêtes.'
