-- PartyBroc : 61 questions sur la série « Malcolm » (thème du Quiz). Relançable.
-- À lancer APRÈS 02_quiz.sql, dans la base party, avec le rôle partybroc :
--
--   psql -h localhost -U partybroc -d party -f 19_malcolm.sql
--
-- La catégorie « Malcolm » ne sort que si l'hôte choisit ce thème (THEMES de server/src/games/quiz.js).
-- Relancer ajoute ce qui manque, sans toucher à tes modifications de la page /admin.

\set ON_ERROR_STOP on
SET client_encoding = 'UTF8';
BEGIN;
SET search_path = pb;

INSERT INTO pb_quiz_questions (category, difficulty, question, good, bad) VALUES
  ('Malcolm', 1, 'Dans « Malcolm », combien de frères Malcolm a-t-il au début de la série ?', 'Trois', ARRAY['Un', 'Deux', 'Cinq']),
  ('Malcolm', 1, 'Quel est le titre original de la série « Malcolm » ?', 'Malcolm in the Middle', ARRAY['Malcolm and Family', 'My Name Is Malcolm', 'Everybody Hates Malcolm']),
  ('Malcolm', 1, 'Dans « Malcolm », comment s’appelle la mère de famille ?', 'Lois', ARRAY['Ida', 'Piama', 'Kitty']),
  ('Malcolm', 1, 'Dans « Malcolm », comment s’appelle le père de famille ?', 'Hal', ARRAY['Abe', 'Craig', 'Otto']),
  ('Malcolm', 1, 'Dans « Malcolm », qui est l’aîné des frères ?', 'Francis', ARRAY['Reese', 'Malcolm', 'Dewey']),
  ('Malcolm', 1, 'Dans « Malcolm », quel frère est la brute de l’école ?', 'Reese', ARRAY['Dewey', 'Francis', 'Jamie']),
  ('Malcolm', 1, 'Dans quel magasin travaille Lois, la mère de Malcolm ?', 'Lucky Aide', ARRAY['Walmart', 'Quick Stop', 'Big Value']),
  ('Malcolm', 1, 'Quel est le QI de Malcolm ?', '165', ARRAY['120', '140', '210']),
  ('Malcolm', 1, 'En version française, comment surnomme-t-on les élèves de la classe de surdoués de Malcolm ?', 'Les têtes d’ampoule', ARRAY['Les grosses têtes', 'Les petits génies', 'Les cerveaux']),
  ('Malcolm', 1, 'Comment s’appelle le meilleur ami de Malcolm ?', 'Stevie', ARRAY['Craig', 'Lloyd', 'Otto']),
  ('Malcolm', 1, 'Comment se déplace Stevie, le meilleur ami de Malcolm ?', 'En fauteuil roulant', ARRAY['En trottinette', 'À vélo', 'En skateboard']),
  ('Malcolm', 1, 'Que fait souvent Malcolm au milieu d’une scène ?', 'Il parle à la caméra', ARRAY['Il se met à chanter', 'Il s’endort', 'Il change de costume']),
  ('Malcolm', 1, 'Quel acteur joue Hal, le père de Malcolm ?', 'Bryan Cranston', ARRAY['Tim Allen', 'Ray Romano', 'Ed O’Neill']),
  ('Malcolm', 1, 'L’acteur qui joue Hal dans « Malcolm » est aussi la vedette de quelle série ?', 'Breaking Bad', ARRAY['Dexter', 'Lost', 'Les Soprano']),
  ('Malcolm', 1, 'Qui joue Malcolm dans la série ?', 'Frankie Muniz', ARRAY['Justin Berfield', 'Erik Per Sullivan', 'Macaulay Culkin']),
  ('Malcolm', 1, 'Au début de « Malcolm », où Francis a-t-il été envoyé ?', 'Dans une école militaire', ARRAY['En prison', 'Chez sa grand-mère', 'Dans une école d’art']),
  ('Malcolm', 1, 'Dans « Malcolm », comment s’appelle le petit dernier, né pendant la série ?', 'Jamie', ARRAY['Lloyd', 'Dabney', 'Stevie']),
  ('Malcolm', 1, 'Quelle chaîne a fait connaître « Malcolm » au grand public en France ?', 'M6', ARRAY['TF1', 'France 2', 'Canal+']),
  ('Malcolm', 1, 'À la fin de « Malcolm », dans quelle université part-il étudier ?', 'Harvard', ARRAY['Yale', 'Stanford', 'Princeton']),
  ('Malcolm', 2, 'Qui joue Lois dans « Malcolm » ?', 'Jane Kaczmarek', ARRAY['Patricia Heaton', 'Katey Sagal', 'Cloris Leachman']),
  ('Malcolm', 2, 'Qui joue Reese dans « Malcolm » ?', 'Justin Berfield', ARRAY['Christopher Masterson', 'Frankie Muniz', 'Erik Per Sullivan']),
  ('Malcolm', 2, 'Qui joue Dewey dans la série « Malcolm » d’origine ?', 'Erik Per Sullivan', ARRAY['Justin Berfield', 'Frankie Muniz', 'Christopher Masterson']),
  ('Malcolm', 2, 'Qui joue Francis dans « Malcolm » ?', 'Christopher Masterson', ARRAY['Justin Berfield', 'Frankie Muniz', 'Craig Lamar Traylor']),
  ('Malcolm', 2, 'Dans « Malcolm », dans quel État américain se trouve l’école militaire de Francis ?', 'L’Alabama', ARRAY['Le Texas', 'La Floride', 'Le Nevada']),
  ('Malcolm', 2, 'Dans « Malcolm », qui dirige l’école militaire de Francis ?', 'Le commandant Spangler', ARRAY['Le colonel Herkabe', 'Le capitaine Feldspar', 'Le major Kenarban']),
  ('Malcolm', 2, 'Dans « Malcolm », où part Francis en quittant l’école militaire ?', 'En Alaska', ARRAY['Au Mexique', 'À Hawaï', 'À New York']),
  ('Malcolm', 2, 'Dans « Malcolm », quel métier Francis fait-il en Alaska ?', 'Bûcheron', ARRAY['Pêcheur', 'Pilote d’avion', 'Chercheur d’or']),
  ('Malcolm', 2, 'Dans « Malcolm », comment s’appelle la femme de Francis ?', 'Piama', ARRAY['Gretchen', 'Cynthia', 'Jessica']),
  ('Malcolm', 2, 'Dans « Malcolm », Francis travaille dans un ranch. Qui en est le propriétaire ?', 'Otto', ARRAY['Craig', 'Abe', 'Spangler']),
  ('Malcolm', 2, 'De quelle nationalité est Otto, le patron du ranch dans « Malcolm » ?', 'Allemande', ARRAY['Suédoise', 'Italienne', 'Russe']),
  ('Malcolm', 2, 'Quel talent inattendu Reese se découvre-t-il dans « Malcolm » ?', 'La cuisine', ARRAY['Le piano', 'La danse classique', 'Les échecs']),
  ('Malcolm', 2, 'Dans « Malcolm », de quel instrument Dewey joue-t-il à merveille ?', 'Du piano', ARRAY['Du violon', 'De la batterie', 'De la trompette']),
  ('Malcolm', 2, 'Dans « Malcolm », dans quelle classe Dewey est-il placé ?', 'Celle des enfants perturbés', ARRAY['Celle des surdoués', 'Celle des sportifs', 'Celle des petits']),
  ('Malcolm', 2, 'Dans « Malcolm », comment s’appelle la terrible mère de Lois ?', 'Ida', ARRAY['Gretchen', 'Caroline', 'Kitty']),
  ('Malcolm', 2, 'Dans « Malcolm », que perd la grand-mère Ida en saison 6 ?', 'Une jambe', ARRAY['Un œil', 'Un bras', 'La mémoire']),
  ('Malcolm', 2, 'Dans quelle discipline Hal, le père de Malcolm, est-il un ancien champion ?', 'Le patin à roulettes', ARRAY['Le ping-pong', 'Le ski nautique', 'La boxe']),
  ('Malcolm', 2, 'Dans « Malcolm », quel collègue de Lois est amoureux d’elle ?', 'Craig', ARRAY['Abe', 'Otto', 'Lloyd']),
  ('Malcolm', 2, 'Dans « Malcolm », comment s’appelle le père de Stevie, ami de Hal ?', 'Abe', ARRAY['Craig', 'Otto', 'Lionel']),
  ('Malcolm', 2, 'Quel groupe chante le générique de « Malcolm » ?', 'They Might Be Giants', ARRAY['The Rembrandts', 'Blink-182', 'Green Day']),
  ('Malcolm', 2, 'Quel est le titre du générique de « Malcolm » ?', 'Boss of Me', ARRAY['I’ll Be There for You', 'Bad Boys', 'Woke Up This Morning']),
  ('Malcolm', 2, 'Qui a créé la série « Malcolm » ?', 'Linwood Boomer', ARRAY['Chuck Lorre', 'Matt Groening', 'Vince Gilligan']),
  ('Malcolm', 2, 'Combien de saisons compte la série « Malcolm » d’origine ?', 'Sept', ARRAY['Quatre', 'Cinq', 'Dix']),
  ('Malcolm', 2, 'Quelle chaîne américaine diffusait « Malcolm » ?', 'Fox', ARRAY['NBC', 'ABC', 'CBS']),
  ('Malcolm', 2, 'À la fin de « Malcolm », quel petit boulot fait-il à l’université ?', 'Homme de ménage', ARRAY['Serveur', 'Bibliothécaire', 'Gardien de nuit']),
  ('Malcolm', 2, 'Selon Lois, que doit devenir Malcolm un jour ?', 'Président des États-Unis', ARRAY['Astronaute', 'Prix Nobel de physique', 'Milliardaire']),
  ('Malcolm', 2, 'À la fin de « Malcolm », qui devient le colocataire de Reese ?', 'Craig', ARRAY['Stevie', 'Dewey', 'Otto']),
  ('Malcolm', 2, 'Quelle nouvelle Lois apprend-elle dans le dernier épisode de « Malcolm » ?', 'Elle est enceinte', ARRAY['Elle a gagné au loto', 'Elle est renvoyée', 'Elle va déménager']),
  ('Malcolm', 2, 'Quel est le titre français de la suite de « Malcolm » sortie en 2026 ?', 'Rien n’a changé', ARRAY['Le Retour', 'Toujours au milieu', 'La famille au complet']),
  ('Malcolm', 2, 'Sur quelle plateforme est sortie en France la suite de « Malcolm », en 2026 ?', 'Disney+', ARRAY['Netflix', 'Prime Video', 'Max']),
  ('Malcolm', 2, 'Combien d’épisodes compte la suite de « Malcolm » sortie en 2026 ?', 'Quatre', ARRAY['Deux', 'Huit', 'Dix']),
  ('Malcolm', 2, 'Quelle actrice de « Scènes de ménages » était la voix française de Lois dans « Malcolm » ?', 'Marion Game', ARRAY['Valérie Karsenti', 'Audrey Lamy', 'Anne Loiret']),
  ('Malcolm', 3, 'Combien d’épisodes compte la série « Malcolm » d’origine ?', '151', ARRAY['98', '208', '236']),
  ('Malcolm', 3, 'Quel nom de famille aperçoit-on sur un badge dans le premier épisode de « Malcolm » ?', 'Wilkerson', ARRAY['Henderson', 'Patterson', 'Robertson']),
  ('Malcolm', 3, 'D’après Hal, le prénom de Malcolm vient d’une célébrité. Laquelle ?', 'Un pilote de course', ARRAY['Un chanteur', 'Un boxeur', 'Un président']),
  ('Malcolm', 3, 'Comment s’appelle l’école militaire de Francis dans « Malcolm » ?', 'Marlin Academy', ARRAY['Lincoln Academy', 'Eagle Academy', 'Jackson Academy']),
  ('Malcolm', 3, 'Quelle récompense le générique de « Malcolm » a-t-il reçue ?', 'Un Grammy Award', ARRAY['Un Oscar', 'Une Palme d’or', 'Un Tony Award']),
  ('Malcolm', 3, 'Quel professeur de Malcolm est un ancien patron de start-up ruiné ?', 'M. Herkabe', ARRAY['M. Feldspar', 'M. Kenarban', 'M. Mannkusser']),
  ('Malcolm', 3, 'En version française, comment s’appelle le chat de Craig dans « Malcolm » ?', 'Caramel', ARRAY['Réglisse', 'Biscuit', 'Moustache']),
  ('Malcolm', 3, 'Quel personnage de « Malcolm » change d’acteur dans la suite de 2026 ?', 'Dewey', ARRAY['Reese', 'Francis', 'Hal']),
  ('Malcolm', 3, 'Dans la suite de « Malcolm » (2026), comment s’appelle sa fille ?', 'Leah', ARRAY['Emma', 'Zoey', 'Lily']),
  ('Malcolm', 3, 'Dans la suite de 2026, quel événement réunit la famille de Malcolm ?', 'Les 40 ans de mariage de ses parents', ARRAY['Le mariage de Dewey', 'La retraite de Hal', 'Les 18 ans de Jamie'])
ON CONFLICT (question) DO NOTHING;

COMMIT;

SELECT count(*) AS questions_malcolm FROM pb_quiz_questions WHERE category = 'Malcolm' AND active;
