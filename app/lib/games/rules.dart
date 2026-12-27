import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Règles détaillées des jeux de société, ouvertes par le petit bouton « 📖 Règles »
/// en haut à gauche du téléphone pendant la partie. Garder à jour avec le serveur.
const gameRules = <String, (String, List<(String, List<String>)>)>{
  'pioche': (
    '🃏 Broc-Pioche',
    [
      ('But', ['Être le premier à poser toutes ses cartes.']),
      ('À ton tour', [
        'Pose une carte de la même couleur ou du même chiffre (ou du même symbole) que la carte du dessus.',
        'Les jokers se posent sur tout et tu choisis la nouvelle couleur.',
        'Tu ne peux pas jouer ? Pioche une carte. Si elle est jouable, tu peux la poser tout de suite, sinon « Passer ».',
        '25 secondes par tour.',
      ]),
      ('Cartes spéciales', [
        '⛔ Passe : le joueur suivant passe son tour.',
        '🔁 Sens inverse : on repart dans l’autre sens.',
        '+2 : le suivant pioche 2 cartes… sauf s’il pose lui aussi un +2 : ça s’additionne !',
        '+4 (joker) : le suivant pioche 4 cartes, et tu choisis la couleur. Les +2 et +4 se cumulent.',
      ]),
      ('« Dernière carte ! »', [
        'Quand il ne te reste qu’une carte, appuie sur « Dernière carte ! ».',
        'Si tu oublies, n’importe qui peut te dénoncer avant que le joueur suivant joue : tu pioches 2 cartes.',
      ]),
      ('Points', ['Classement dans l’ordre où on finit : 1000 pour le premier, puis 150 de moins à chaque place (100 au minimum).']),
    ],
  ),
  'oie': (
    '🪿 Jeu de l’oie',
    [
      ('But', ['Arriver le premier pile sur la case 63.']),
      ('À ton tour', [
        'Lance les 2 dés (20 secondes, sinon ils sont lancés pour toi) et avance de leur total.',
        'Si tu dépasses 63, tu recules du surplus.',
        'Premier lancer : 6 + 3 → case 26 ; 5 + 4 → case 53.',
      ]),
      ('Cases spéciales', [
        '🪿 Oie : tu avances encore du même nombre (les oies s’enchaînent).',
        '🌉 Pont (6) : tu vas directement en 12.',
        '🏨 Hôtel (19) : tu passes 2 tours.',
        '🕳️ Puits (31) et 🔒 Prison (52) : bloqué jusqu’à ce qu’un autre joueur y tombe et te délivre.',
        '🌀 Labyrinthe (42) : retour en 30.',
        '💀 Tête de mort (58) : retour au départ.',
        '❓ Défi (10, 26, 37, 48) : une question de quiz. Bonne réponse : +3 cases, mauvaise : -3.',
      ]),
      ('Points', ['Le gagnant marque 1000, les autres 12 points par case atteinte.']),
    ],
  ),
  'serpents': (
    '🐍 Serpents et échelles',
    [
      ('But', ['Arriver le premier sur la case 100.']),
      ('À ton tour', [
        'Lance le dé (20 secondes, sinon il est lancé pour toi) et avance case par case.',
        'Un 6 : tu rejoues !',
        'Option « Pile sur 100 » : il faut tomber exactement sur 100, sinon tu recules du surplus. Option « Dès 100 » : il suffit d’y arriver.',
      ]),
      ('Échelles et serpents', [
        '🪜 Tu t’arrêtes au pied d’une échelle : tu montes en haut.',
        '🐍 Tu t’arrêtes sur la tête d’un serpent : tu glisses jusqu’à sa queue.',
      ]),
      ('Points', ['Le gagnant marque 1000, les autres 8 points par case atteinte.']),
    ],
  ),
  'chevaux': (
    '🐴 Petits chevaux',
    [
      ('But', ['Être la première couleur à faire entrer tous ses chevaux au centre du plateau.']),
      ('À ton tour', [
        'Lance le dé (20 secondes, sinon il est lancé pour toi).',
        'Si plusieurs chevaux peuvent bouger, choisis lequel sur ton téléphone (les chevaux sont numérotés).',
        'Il faut un 6 pour sortir un cheval de l’écurie : il se pose sur sa case de départ (le rond entouré de blanc).',
        'Un 6 : tu rejoues ! (2 fois de suite au plus.)',
        'Les chevaux tournent dans le sens des aiguilles d’une montre.',
      ]),
      ('Manger', [
        'Si ton cheval s’arrête pile sur un cheval d’une autre couleur, celui-ci retourne à son écurie.',
        'Deux chevaux de la même couleur peuvent être sur la même case.',
      ]),
      ('L’escalier', [
        'Option « Escalier » (règle française) : il faut s’arrêter pile sur la flèche devant son escalier. Ensuite, il faut un 1 pour monter sur la marche 1, un 2 pour la marche 2… jusqu’à 6, puis encore un 6 pour entrer au centre.',
        'Option « Rapide » : on monte l’escalier avec n’importe quel dé, mais il faut tomber pile au centre.',
      ]),
      ('Équipes', ['Plus de 4 joueurs : une équipe par couleur. Les joueurs de l’équipe lancent le dé chacun leur tour.']),
      ('Points', ['La couleur gagnante marque 1000 (pour chacun de ses joueurs), les autres 4 points par case parcourue par leurs chevaux.']),
    ],
  ),
  'yams': (
    '🎲 Yams',
    [
      ('But', ['Faire le plus gros total en remplissant les 13 cases de sa feuille, en 13 tours.']),
      ('À ton tour', [
        'Lance les 5 dés. Tu as 3 lancers au maximum.',
        'Entre deux lancers, touche les dés que tu veux garder : seuls les autres sont relancés.',
        'Puis choisis une case libre de ta feuille. Elle vaut 0 si ta combinaison n’y est pas (tu « rayes » la case).',
        'Temps écoulé : les dés sont lancés si besoin et la meilleure case est remplie pour toi.',
      ]),
      ('Haut de la feuille', [
        'As, Deux… Six : le total des dés de ce chiffre (trois 5 = 15).',
        'Bonus de 35 points si le haut fait 63 ou plus (en gros, trois dés de chaque chiffre).',
      ]),
      ('Bas de la feuille', [
        'Brelan : 3 dés pareils, vaut le total des 5 dés.',
        'Carré : 4 dés pareils, vaut le total des 5 dés.',
        'Full : un brelan + une paire, 25 points.',
        'Petite suite : 4 chiffres qui se suivent, 30 points.',
        'Grande suite : 5 chiffres qui se suivent, 40 points.',
        'Yams : 5 dés pareils, 50 points.',
        'Chance : le total des 5 dés, n’importe quelle combinaison.',
      ]),
      ('Points', ['Ta note de la partie = le total de ta feuille.']),
    ],
  ),
  'skipbroc': (
    '🪜 Skip-Broc',
    [
      ('But', ['Vider son talon le premier.']),
      ('Les cartes', [
        'Des cartes de 1 à 12, et des ★ qui remplacent n’importe quel chiffre.',
        'Chacun a un talon caché (seule la carte du dessus est visible), une main de 5 cartes et 4 défausses à lui.',
        'Au milieu, 4 piles communes qu’on monte dans l’ordre de 1 à 12.',
      ]),
      ('À ton tour', [
        'Ta main est complétée à 5 cartes.',
        'Pose autant de cartes que tu veux sur les piles communes : une carte de ta main, le dessus de ton talon ou le dessus d’une de tes défausses. Il faut toujours le chiffre suivant (ou un ★).',
        'Tu as posé tes 5 cartes de main ? Tu en repioches 5 et tu continues.',
        'Pour finir ton tour, pose une carte de ta main sur une de tes 4 défausses (jamais une carte du talon).',
        '35 secondes par tour, plus 6 secondes à chaque carte posée. Temps écoulé : ta plus haute carte est défaussée pour toi.',
      ]),
      ('Piles complètes', ['Une pile qui arrive à 12 est retirée et ses cartes retournent dans la pioche.']),
      ('Astuces', [
        'Joue d’abord les cartes de ton talon : c’est lui qu’il faut vider.',
        'Range tes défausses en ordre descendant (9, 8, 7…) pour pouvoir les enchaîner.',
        'Garde tes ★ pour débloquer ton talon.',
      ]),
      ('Points', ['Le gagnant marque 1000, les autres 30 points par carte sortie de leur talon.']),
    ],
  ),
  'scrabroc': (
    '🔤 Scrabroc',
    [
      ('But', ['Marquer le plus de points en posant des mots sur le plateau.']),
      ('À ton tour', [
        'Touche une lettre de ton chevalet, puis une case du plateau. Touche une lettre posée pour la reprendre.',
        'Toutes les lettres d’un tour vont sur une même ligne ou une même colonne, sans trou.',
        'Le premier mot passe par l’étoile du centre. Ensuite, chaque mot touche un mot déjà posé.',
        'Le téléphone t’affiche les mots formés et les points avant de valider. Un mot inconnu est refusé : tu réessaies.',
        'Tu peux aussi échanger des lettres (s’il en reste au moins 7 dans le sac) ou passer.',
      ]),
      ('Points', [
        'Chaque lettre a sa valeur, écrite sur le jeton. Les jokers (sans lettre) valent 0.',
        'L×2 / L×3 : la lettre posée dessus compte double / triple.',
        'M×2 / M×3 (et l’étoile) : tout le mot compte double / triple.',
        'Les cases bonus ne comptent qu’au tour où on les recouvre.',
        'Tous les mots formés par ton coup comptent, y compris ceux en travers.',
        'Tes 7 lettres posées d’un coup : +50 !',
      ]),
      ('Fin de partie', [
        'Quand le sac est vide et qu’un joueur a posé toutes ses lettres : il gagne la valeur des lettres restantes des autres, qui la perdent.',
        'La partie s’arrête aussi si tout le monde passe plusieurs fois d’affilée.',
      ]),
    ],
  ),
  'pouilleux': (
    '🤡 Le Pouilleux',
    [
      ('But', ['Se débarrasser de toutes ses cartes et surtout ne pas garder le valet de pique : le Pouilleux !']),
      ('Le jeu', [
        '32 cartes jusqu’à 5 joueurs (du 7 à l’as), 52 au-delà. Le valet de trèfle est retiré : le valet de pique n’a plus de paire.',
        'Une paire = deux cartes de même valeur et de même couleur (rouge ou noire) : deux rois rouges, deux 8 noirs…',
        'Toutes les cartes sont distribuées et les paires déjà en main sont posées d’office au milieu.',
      ]),
      ('À ton tour', [
        'Touche une carte cachée chez ton voisin : tout le monde voit sur laquelle tu hésites. Change d’avis autant que tu veux, puis « Prendre cette carte ».',
        'Si elle forme une paire avec une de tes cartes, la paire part au milieu.',
        'Ensuite, c’est à ton voisin de piocher chez le sien.',
        'Sans réponse avant la fin du temps, une carte est prise au hasard.',
      ]),
      ('Ta main', [
        'Glisse tes cartes pour les ranger comme tu veux. Les autres les voient de dos, en miroir (comme assis en face).',
        'Range ou mélange ta main avant que ce soit à ton voisin de piocher : pendant qu’il choisit chez toi, tes cartes sont figées (la carte qu’il vise se soulève en rouge sur ton téléphone).',
      ]),
      ('Fin de partie', [
        'Plus de cartes = sauvé ! Le premier sauvé gagne 1000 points, puis 150 de moins à chaque place.',
        'Le dernier, qui garde le valet de pique, est le Pouilleux : 0 point… et un gage si l’option est choisie.',
      ]),
    ],
  ),
  'tas': (
    '💩 Le tas de merde',
    [
      ('But', ['Récolter le moins de kilos de merde possible à la fin des manches.']),
      ('Une manche', [
        'Chacun reçoit 4 cartes. Il y a en jeu autant de valeurs que de joueurs, avec leurs 4 cartes : tout le monde peut faire un carré. Le reste des cartes forme le tas au milieu.',
        'Tous en même temps, choisissez une carte à passer à votre voisin (touche-la ; touche-la encore pour changer d’avis). Sans choix à temps, une carte part au hasard.',
        'Les cartes passent, tu reçois celle de ton autre voisin (entourée en bleu), et on recommence.',
      ]),
      ('Taper sur le tas', [
        'Tu as 4 cartes de même valeur (un carré) ? Appuie sur « TAPE ! ».',
        'Dès que quelqu’un a tapé, tout le monde doit taper le plus vite possible !',
        'Le dernier à taper (ou ceux qui n’ont pas tapé à temps) pioche la carte du dessus du tas : sa valeur = ses kilos de merde. L’as vaut 11 (le pire !), les figures 10.',
        'Le 7, c’est la chasse d’eau : tous tes kilos partent !',
        'Taper sans carré : 2 kilos de pénalité.',
      ]),
      ('Fin de partie', [
        'Après les manches choisies par l’hôte (3, 5 ou 7), le moins de kilos gagne : 1000 points, puis 150 de moins à chaque place.',
      ]),
    ],
  ),
  'mime': (
    '🎭 Mime express',
    [
      ('But', ['Faire deviner ton mot en le mimant, et deviner ceux des autres.']),
      ('Ton tour', [
        'Ton téléphone te propose deux mots : un facile et un difficile (points doublés). Choisis-en un sans le montrer.',
        'Mime-le devant tout le monde : interdit de parler, de faire des bruits de mots ou de montrer un objet du doigt.',
        'Trop dur ? « Un autre mot » te donne un nouveau mot, une seule fois, tant que personne n’a trouvé.',
        'Les réponses des autres s’affichent sur la TV : regarde-les pour savoir s’ils sont sur la bonne piste.',
      ]),
      ('Deviner', [
        'Tape ta réponse sur ton téléphone, autant de fois que tu veux.',
        'Les accents, les petits mots et le pluriel ne comptent pas : « ski » suffit pour « faire du ski ».',
        'Mode équipes : seule l’équipe du mimeur devine.',
      ]),
      ('Points', [
        'Bonne réponse : 100 points, plus jusqu’à 300 selon ta rapidité.',
        'Mimeur : 50 points par joueur qui trouve, 100 avec un mot difficile.',
      ]),
    ],
  ),
  'fatal': (
    '⏱️ Duel fatal (Coup fatal)',
    [
      ('But', ['Gagner tous tes duels : le premier dont le chrono tombe à zéro est éliminé.']),
      ('Le duel', [
        'Chacun a 60 ou 30 secondes. On répond à voix haute, le téléphone ne sert pas.',
        'Au « Top », la question s’affiche et le chrono de celui qui a la main descend.',
        'Bonne réponse : le chrono s’arrête et la main passe. Il faut un nouveau « Top » pour lancer l’adversaire.',
        'Mauvaise réponse, ou « je passe » : question suivante, et ton chrono continue.',
      ]),
      ('L’animateur', [
        'L’hôte lit les questions, voit les réponses et appuie sur Bon, Faux ou Passe.',
        'Quand l’hôte joue, un autre joueur anime à sa place, puis il reprend.',
        'Annuler rattrape un mauvais appui, chronos compris.',
      ]),
      ('Le tournoi', [
        'Duels tirés au sort jusqu’à la finale. Nombre impair : un joueur est qualifié d’office.',
        'Questions normales, pour enfants (7-16 ans), ou selon l’âge : l’hôte indique l’âge des enfants et chacun reçoit des questions à son niveau.',
        'L’hôte peut donner un coup de pouce (+20 s ou +10 s) à certains, les enfants par exemple.',
      ]),
      ('Points', ['300 par duel gagné, 700 de plus pour le vainqueur du tournoi, 100 par bon pari.']),
    ],
  ),
  'trait': (
    '✍️ D’un seul trait',
    [
      ('But', ['Retracer toute la figure le plus vite possible, en passant une seule fois sur chaque trait.']),
      ('Jouer', [
        'Tout le monde a la même figure et 60 secondes.',
        'Pose ton doigt sur un point, puis glisse de point en point en suivant les traits.',
        'On peut repasser par un point, jamais sur un trait déjà pris.',
        'Tu peux lever le doigt et reprendre là où tu en étais.',
      ]),
      ('Bloqué ?', [
        'Reviens sur le point d’avant, ou touche « Annuler », pour effacer le dernier trait. « Recommencer » efface tout.',
        'Astuce : le point de départ compte. Commence par un point d’où part un nombre impair de traits, s’il y en a.',
      ]),
      ('Points', [
        'Figure finie : 500 points, plus jusqu’à 500 selon ta rapidité.',
        'Pas finie : jusqu’à 200 points selon ta meilleure avancée.',
      ]),
    ],
  ),
  'duel': (
    '✏️ Duel de dessin',
    [
      ('But', ['Faire deviner ton dessin au plus de monde, et deviner ceux des autres.']),
      ('Le duel', [
        'À chaque duel, deux joueurs tirés au hasard dessinent en même temps, chacun un mot différent.',
        'Les noms sont cachés : sur la TV, on voit « Joueur 1 » (jaune) et « Joueur 2 » (bleu). On les dévoile à la fin du duel.',
        'Tout le monde dessine une fois. Avec un nombre impair de joueurs, le dernier affronte un joueur déjà passé.',
      ]),
      ('Deviner', [
        'Choisis le dessin (Joueur 1 ou Joueur 2), puis tape ta réponse. Tu peux trouver les deux.',
        'Les accents ne comptent pas ; « Chaud ! » veut dire que tu y es presque.',
      ]),
      ('Points', [
        'Bonne réponse : 100 points, plus jusqu’à 300 selon ta rapidité.',
        'Dessinateur : 30 points par joueur qui a trouvé, et 300 de plus s’il gagne le duel.',
        'Gagne le duel : le dessin trouvé par le plus de joueurs (le plus vite en cas d’égalité).',
      ]),
    ],
  ),
  'loto': (
    '🎱 Loto',
    [
      ('But', ['Remplir des lignes de ses cartons avant les autres.']),
      ('Les cartons', [
        'Chaque carton a 3 lignes de 5 numéros (de 1 à 90).',
        'Au début, chacun choisit ses cartons dans sa liste (1 ou 2 selon l’hôte), puis appuie sur « Commencer ».',
      ]),
      ('Le tirage', [
        'La TV tire les boules une à une : l’hôte appuie sur « Tirer une boule », ou met le tirage en automatique (de 4 à 20 secondes entre deux boules). « Je répète » fait redire la dernière boule.',
        'Marquage « À la main » : touche les numéros sortis sur tes cartons, puis appuie sur le gros bouton pour annoncer ta ligne ou ton carton plein. Une fausse annonce te bloque 5 secondes.',
        'Marquage « Automatique » : tout se coche tout seul.',
        'Mode « Cartons papier » : on joue avec de vrais cartons, l’hôte vérifie quand quelqu’un crie. Carton imprimé de PartyBroc : il tape son numéro (N° 017/300) et la TV dit si c’est gagné.',
      ]),
      ('Prix', [
        'Une ligne : 300 points. Deux lignes : 500. Carton plein : 1000.',
        'Partie « Carton plein » : on joue seulement le carton plein.',
        'Deux gagnants sur la même boule se partagent le prix.',
      ]),
    ],
  ),
  'photoroulette': (
    '📸 Photo roulette',
    [
      ('But', ['Deviner à qui appartient chaque photo.']),
      ('Comment ça marche', [
        'Au début, chacun choisit 3 à 5 photos dans la galerie de son téléphone.',
        'La TV les montre une par une : touche le joueur à qui elle est.',
        'Le propriétaire de la photo ne vote pas.',
      ]),
      ('Points', [
        'Bonne réponse : 500 points, plus un bonus de rapidité.',
        'Le propriétaire gagne 50 points par joueur trompé.',
        'Les photos sont effacées à la fin de la partie.',
      ]),
    ],
  ),
};

/// Le petit bouton « 📖 Règles » par-dessus le jeu en cours, en haut à gauche du téléphone
Widget withRules(String? gameId, Widget child) {
  final rules = gameId == null ? null : gameRules[gameId];
  if (rules == null) return child;
  return Stack(children: [
    child,
    Positioned(
      top: 0,
      left: 8,
      child: SafeArea(
        child: Builder(
          builder: (context) => TextButton(
            style: TextButton.styleFrom(
              backgroundColor: Colors.black26,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
            ),
            onPressed: () => showRules(context, gameId!),
            child: Text('📖 Règles', style: Pb.t(13, weight: 600, color: Pb.muted)),
          ),
        ),
      ),
    ),
  ]);
}

void showRules(BuildContext context, String gameId) {
  final (title, sections) = gameRules[gameId]!;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Pb.bg2,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * .82,
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 44, height: 5, decoration: BoxDecoration(color: Pb.muted.withValues(alpha: .4), borderRadius: BorderRadius.circular(9))),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 10, 4),
            child: Row(children: [
              Expanded(child: Text(title, style: Pb.t(24, weight: 700))),
              IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, color: Pb.muted)),
            ]),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
              children: [
                for (final (head, lines) in sections) ...[
                  const SizedBox(height: 12),
                  Text(head, style: Pb.t(18, weight: 700, color: Pb.yellow)),
                  const SizedBox(height: 6),
                  for (final l in lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('•  ', style: Pb.t(16, color: Pb.muted)),
                        Expanded(child: Text(l, style: Pb.t(16, color: Pb.text).copyWith(height: 1.35))),
                      ]),
                    ),
                ],
              ],
            ),
          ),
        ]),
      ),
    ),
  );
}

/// Règles du jeu choisi en grand sur la TV (au salon) : affichées quand l'hôte
/// choisit un jeu, ou avec son bouton « Règles sur la TV ». Les sections sont
/// réparties en 3 colonnes, le tout rétrécit si c'est trop long.
class TvRules extends StatelessWidget {
  const TvRules({super.key, required this.gameId, required this.code, this.host});
  final String gameId, code;
  final String? host;

  @override
  Widget build(BuildContext context) {
    final (title, sections) = gameRules[gameId]!;
    // Sections en colonnes, dans l'ordre de lecture : 3 ou 4 colonnes, découpées
    // pour que la plus haute soit la plus courte (hauteur estimée en lignes)
    double height((String, List<String>) s, int perLine) =>
        1.8 + s.$2.fold<double>(0, (a, l) => a + .3 + (l.length / perLine).ceil());
    (List<List<(String, List<String>)>>, double) split(int n, int perLine) {
      final h = [for (final s in sections) height(s, perLine)];
      // meilleur découpage en n morceaux contigus (petit nombre de sections : on essaie tout)
      List<int>? bestCuts;
      var bestMax = double.infinity;
      void go(int from, int left, List<int> cuts) {
        if (left == 1) {
          final all = [...cuts, sections.length];
          var start = 0, mx = 0.0;
          for (final e in all) {
            mx = max(mx, h.sublist(start, e).fold<double>(0, (a, b) => a + b));
            start = e;
          }
          if (mx < bestMax) (bestMax, bestCuts) = (mx, all);
          return;
        }
        for (var e = from; e <= sections.length; e++) {
          go(e, left - 1, [...cuts, e]);
        }
      }
      go(0, n, []);
      final cols = <List<(String, List<String>)>>[];
      var start = 0;
      for (final e in bestCuts!) {
        if (e > start) cols.add(sections.sublist(start, e));
        start = e;
      }
      return (cols, bestMax);
    }
    // ~21 lignes tiennent dans une colonne ; on garde la disposition qui rétrécit le moins
    final (c3, h3) = split(3, 34);
    final (c4, h4) = split(4, 25);
    final four = h4 < h3 * .82 && h3 > 21;
    final ordered = four ? c4 : c3;
    // trop long : on écrit plus large puis tout rétrécit, pour garder toute la largeur
    final widen = max(1.0, (four ? h4 : h3) / 21);
    Widget section((String, List<String>) s) => Container(
          margin: const EdgeInsets.only(bottom: 26),
          padding: const EdgeInsets.fromLTRB(30, 24, 30, 18),
          decoration: BoxDecoration(color: Lt.card, borderRadius: BorderRadius.circular(32), boxShadow: Lt.shadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.$1, style: Lt.t(38, weight: 700, color: Lt.pink)),
            const SizedBox(height: 10),
            for (final l in s.$2)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('•  ', style: Lt.t(30, weight: 700, color: Lt.blue)),
                  Expanded(child: Text(l, style: Lt.t(30, height: 1.3))),
                ]),
              ),
          ]),
        );
    return Container(
      color: Lt.bg,
      padding: const EdgeInsets.fromLTRB(70, 50, 70, 40),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Text('📖 Règles', style: Lt.t(44, weight: 700, color: Lt.muted)),
          const SizedBox(width: 30),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(title, style: Lt.t(72, weight: 700, height: 1.1)),
            ),
          ),
          const SizedBox(width: 30),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            decoration: BoxDecoration(color: Lt.blue, borderRadius: BorderRadius.circular(28)),
            child: Text('Code : $code', style: Lt.t(40, weight: 700, color: Colors.white)),
          ),
        ]),
        const SizedBox(height: 30),
        Expanded(
          child: LayoutBuilder(
            builder: (_, c) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: c.maxWidth * sqrt(widen),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (i, col) in ordered.indexed) ...[
                    if (i > 0) const SizedBox(width: 30),
                    Expanded(child: Column(children: [for (final s in col) section(s)])),
                  ],
                  for (var i = ordered.length; i < 3; i++) ...[
                    const SizedBox(width: 30),
                    const Expanded(child: SizedBox()),
                  ],
                ]),
              ),
            ),
          ),
        ),
        Text(
          '${host ?? 'L’hôte'} peut cacher les règles depuis son téléphone · elles disparaissent au lancement de la partie',
          style: Lt.t(26, color: Lt.muted),
        ),
      ]),
    );
  }
}
