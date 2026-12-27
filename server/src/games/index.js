// Catalogue des jeux de PartyBroc. cat : onglet « Jeux de société » (societe) ou « Jeux fun » (fun).
// Un jeu prêt a une classe `impl` (create, start, stop, onMessage, publicState, playerState…).
// Tant que `ready` est faux, il s'affiche dans le salon mais ne peut pas être lancé.
import { QuizGame, QUIZ } from './quiz.js';
import { QuiDeNousGame, QDN } from './quidenous.js';
import { DrolesGame, DRL } from './droles.js';
import { ReflexesGame, RFX } from './reflexes.js';
import { DessinGame, DSN } from './dessin.js';
import { DuelGame, DUEL } from './duel.js';
import { MimeGame, MIME } from './mime.js';
import { FatalGame, FAT } from './fatal.js';
import { JustePrixGame, JP } from './justeprix.js';
import { QuiAditGame, QAD } from './quiadit.js';
import { CalculGame, CALC } from './calcul.js';
import { MemoireGame, MEM } from './memoire.js';
import { PreferencesGame, PRF } from './preferences.js';
import { ZoomGame, ZOOM } from './zoom.js';
import { SurvieGame, SURV } from './survie.js';
import { PhotoRouletteGame, PHR } from './photoroulette.js';
import { RebusGame, RBS } from './rebus.js';
import { ExpressionsGame, EXP } from './expressions.js';
import { PiocheGame, PCH } from './pioche.js';
import { OieGame } from './oie.js';
import { SerpentsGame, SNK } from './serpents.js';
import { ChevauxGame, CHV } from './chevaux.js';
import { YamsGame, YMS } from './yams.js';
import { SkipBrocGame, SBR, STOCK_OPTIONS } from './skipbroc.js';
import { ScrabrocGame, SCR } from './scrabroc.js';
import { PouilleuxGame, POU } from './pouilleux.js';
import { TasGame, TAS } from './tas.js';
import { LotoGame, LOTO } from './loto.js';
import { BlindTestGame, BT, BT_CHOICES } from './blindtest.js';
import { CineGame, CINE, CINE_CHOICES, CINE_HINTS } from './cine.js';
import { MeningesGame, MNG } from './meninges.js';
import { BluffGame, BLF } from './bluff.js';
import { ChiffresGame, CEL } from './chiffres.js';
import { TraitGame, TRT } from './trait.js';

export const GAMES = [
  { id: 'dessin',    title: 'Dessin à deviner', emoji: '🎨', min: 3, cat: 'fun', ready: true, impl: DessinGame,
    pitch: 'Un joueur dessine sur son tel, les autres devinent.',
    options: { turns: { label: 'Tours chacun', values: DSN.turns, def: DSN.defaultTurns } } },
  { id: 'duel',      title: 'Duel de dessin',   emoji: '✏️', min: 3, cat: 'fun', ready: true, impl: DuelGame,
    pitch: 'Deux dessinateurs secrets, deux mots : le plus deviné gagne.',
    options: { temps: { label: 'Temps', values: DUEL.times, def: DUEL.defaultTime } } },
  { id: 'fatal',     title: 'Duel fatal', aka: 'Coup fatal', emoji: '⏱️', min: 3, cat: 'fun', ready: true, impl: FatalGame,
    pitch: 'Duels à voix haute : le premier chrono à zéro est éliminé !',
    options: { chrono: { label: 'Chrono', values: FAT.chronos, def: FAT.chronos[0] },
      questions: { label: 'Questions', values: FAT.questions, def: FAT.questions[0] } } },
  { id: 'mime',      title: 'Mime express',     emoji: '🎭', min: 2, cat: 'fun', ready: true, impl: MimeGame,
    pitch: 'Mime le mot de ton téléphone, les autres devinent.',
    options: {
      turns: { label: 'Tours chacun', values: MIME.turns, def: MIME.defaultTurns },
      temps: { label: 'Temps', values: MIME.times, def: MIME.defaultTime },
      devinent: { label: 'Qui devine', values: MIME.modes, def: MIME.modes[0] },
    } },
  { id: 'quiz',      title: 'Quiz culture G',   emoji: '🧠', min: 1, cat: 'fun', ready: true, impl: QuizGame,
    pitch: 'Le plus rapide à trouver la bonne réponse marque.',
    options: {
      theme: { label: 'Thème', values: QUIZ.themes, def: QUIZ.themes[0] },
      count: { label: 'Questions', values: QUIZ.counts, def: QUIZ.defaultCount } } },
  { id: 'quidenous', title: 'Selon vous, qui… ?', emoji: '👀', min: 3, cat: 'fun', ready: true, impl: QuiDeNousGame,
    pitch: 'Le plus drôle, le plus radin… ? Votes anonymes !',
    options: {
      theme: { label: 'Thème', values: QDN.themes, def: QDN.themes[0] },
      rounds: { label: 'Questions', values: QDN.rounds, def: QDN.defaultRounds },
      perso: { label: 'Vos propres questions', values: QDN.persos, def: QDN.persos[0] },
    } },
  { id: 'reflexes',  title: 'Course de réflexes', emoji: '⚡', min: 1, cat: 'fun', ready: true, impl: ReflexesGame,
    pitch: '26 épreuves éclair : feu vert, 1, 2, 3, soleil, la mèche, Jacques a dit… le plus rapide gagne.',
    options: { trials: { label: 'Épreuves', values: RFX.trials, def: RFX.defaultTrials } } },
  { id: 'droles',    title: 'Réponses drôles',  emoji: '😂', min: 3, cat: 'fun', ready: true, impl: DrolesGame,
    pitch: 'Complète la phrase, tout le monde vote pour la meilleure.',
    options: { rounds: { label: 'Manches', values: DRL.rounds, def: DRL.defaultRounds } } },
  { id: 'justeprix', title: 'Le juste prix',    emoji: '💶', min: 1, cat: 'fun', ready: true, impl: JustePrixGame,
    pitch: 'Un objet du quotidien : le prix le plus proche gagne.',
    options: { rounds: { label: 'Objets', values: JP.rounds, def: JP.defaultRounds } } },
  { id: 'quiadit',   title: 'Qui a dit ça ?',   emoji: '💬', min: 3, cat: 'fun', ready: true, impl: QuiAditGame,
    pitch: 'Réponds en secret, puis devine qui a écrit quoi.',
    options: { rounds: { label: 'Réponses', values: QAD.rounds, def: QAD.defaultRounds } } },
  { id: 'calcul',    title: 'Course de calcul', emoji: '➗', min: 1, cat: 'fun', ready: true, impl: CalculGame,
    pitch: 'Le plus rapide à trouver le bon résultat.',
    options: {
      level: { label: 'Niveau', values: CALC.levels, def: CALC.defaultLevel },
      rounds: { label: 'Calculs', values: CALC.rounds, def: CALC.defaultRounds },
    } },
  { id: 'memoire',   title: 'Mémoire',          emoji: '🧩', min: 1, cat: 'fun', ready: true, impl: MemoireGame,
    pitch: 'Regarde bien l’image, elle va disparaître…',
    options: { rounds: { label: 'Images', values: MEM.rounds, def: MEM.defaultRounds } } },
  { id: 'preferences', title: 'Qui préfère… ?', emoji: '💖', min: 3, cat: 'fun', ready: true, impl: PreferencesGame,
    pitch: 'Couleur, plat, saison… préférés : devine qui a choisi quoi !',
    options: {
      questions: { label: 'Questions chacun', values: PRF.questions, def: PRF.defaultQuestions },
      rounds: { label: 'Manches', values: PRF.rounds, def: PRF.defaultRounds },
    } },
  { id: 'zoom',      title: 'Zoom mystère',     emoji: '🔍', min: 1, cat: 'fun', ready: true, impl: ZoomGame,
    pitch: 'Une image très zoomée : trouve ce que c’est avant les autres.',
    options: { rounds: { label: 'Images', values: ZOOM.rounds, def: ZOOM.defaultRounds } } },
  { id: 'survie',    title: 'Le dernier debout', emoji: '🏁', min: 2, cat: 'fun', ready: true, impl: SurvieGame,
    pitch: 'Vrai ou faux ? Une erreur et tu es éliminé.',
    options: { rounds: { label: 'Questions max', values: SURV.rounds, def: SURV.defaultRounds } } },
  { id: 'photoroulette', title: 'Photo roulette', emoji: '📸', min: 3, cat: 'societe', ready: true, impl: PhotoRouletteGame,
    pitch: 'Chacun choisit des photos de son tel : à qui est celle-ci ?',
    options: { per: { label: 'Photos chacun', values: PHR.perPlayer, def: PHR.defaultPerPlayer } } },
  { id: 'rebus',     title: 'Emoji rébus',      emoji: '🧐', min: 1, cat: 'fun', ready: true, impl: RebusGame,
    pitch: 'Des emojis sur la TV : quel film, quelle expression, quel métier ?',
    options: { rounds: { label: 'Rébus', values: RBS.rounds, def: RBS.defaultRounds } } },
  { id: 'expressions', title: 'Expressions à trous', emoji: '🗣️', min: 1, cat: 'fun', ready: true, impl: ExpressionsGame,
    pitch: 'Avoir un poil dans la… ? Trouve le mot qui manque !',
    options: { rounds: { label: 'Expressions', values: EXP.rounds, def: EXP.defaultRounds } } },
  { id: 'blindtest', title: 'Blind test',      emoji: '🎵', min: 1, cat: 'fun', ready: true, impl: BlindTestGame,
    pitch: 'Un extrait passe sur la TV : trouve l’artiste et le titre !',
    options: {
      playlist: { label: 'Musiques', values: BT_CHOICES, def: BT_CHOICES[0] },
      rounds: { label: 'Extraits', values: BT.rounds, def: BT.defaultRounds },
      listen: { label: 'Écoute', values: BT.listens, def: BT.defaultListen },
    } },
  { id: 'cine',      title: 'Quiz cinéma',     emoji: '🎬', min: 1, cat: 'fun', ready: true, impl: CineGame,
    pitch: 'Une scène de film sur la TV : trouve le titre sur ton téléphone !',
    options: {
      categorie: { label: 'Films', values: CINE_CHOICES, def: CINE_CHOICES[0] },
      rounds: { label: 'Images', values: CINE.rounds, def: CINE.defaultRounds },
      temps: { label: 'Temps', values: CINE.times, def: CINE.defaultTime },
      indice: { label: 'Indice', values: CINE_HINTS, def: 'Avec' },
    } },
  { id: 'meninges',  title: 'Bataille de méninges', emoji: '🧠', min: 1, cat: 'fun', ready: true, bots: true, impl: MeningesGame,
    pitch: '7 catégories d’épreuves éclair, chacun à son rythme : le cerveau le plus lourd gagne !',
    options: {
      rounds: { label: 'Manches', values: MNG.rounds, def: MNG.defaultRounds },
      without: { label: 'Sans', values: MNG.without, def: MNG.without[0] },
    } },
  { id: 'bluff',     title: 'Vrai ou Bluff',    emoji: '🤥', min: 3, cat: 'fun', ready: true, impl: BluffGame,
    pitch: 'Raconte une anecdote sur toi… vraie ou inventée ? Les autres votent !',
    options: {
      ecriture: { label: 'Temps pour écrire', values: BLF.writes, def: BLF.defaultWrite },
      vote: { label: 'Temps de vote', values: BLF.votes, def: BLF.defaultVote },
    } },
  { id: 'chiffres',  title: 'Chiffres et lettres', emoji: '🔢', min: 1, cat: 'fun', ready: true, impl: ChiffresGame,
    pitch: 'Le mot le plus long et le compte est bon, comme à la télé !',
    options: {
      mode: { label: 'Manches', values: CEL.modes, def: CEL.modes[0] },
      rounds: { label: 'Nombre', values: CEL.rounds, def: CEL.defaultRounds },
      temps: { label: 'Temps', values: CEL.times, def: CEL.defaultTime },
    } },
  { id: 'trait',     title: 'D’un seul trait',  emoji: '✍️', min: 1, cat: 'fun', ready: true, impl: TraitGame,
    pitch: 'Retrace la figure au doigt, sans repasser deux fois sur le même trait !',
    options: { rounds: { label: 'Figures', values: TRT.rounds, def: TRT.defaultRounds } } },
  { id: 'pioche',    title: 'Broc-Pioche', aka: 'Uno',      emoji: '🃏', min: 2, cat: 'societe', ready: true, bots: true, impl: PiocheGame,
    pitch: 'Pose la même couleur ou le même symbole, vide ta main le premier !',
    options: { cards: { label: 'Cartes en main', values: PCH.hands, def: PCH.defaultHand } } },
  { id: 'oie',       title: 'Jeu de l’oie',     emoji: '🎲', min: 2, cat: 'societe', ready: true, bots: true, impl: OieGame,
    pitch: 'Lance les dés, avance sur le plateau, gare au puits !' },
  { id: 'serpents',  title: 'Serpents et échelles', emoji: '🐍', min: 2, cat: 'societe', ready: true, bots: true, impl: SerpentsGame,
    pitch: 'Grimpe aux échelles, évite les serpents, premier sur la 100 !',
    options: { arrivee: { label: 'Arrivée', values: SNK.ends, def: SNK.defaultEnd } } },
  { id: 'chevaux',   title: 'Petits chevaux',   emoji: '🐴', min: 2, cat: 'societe', ready: true, bots: true, impl: ChevauxGame,
    pitch: 'Un 6 pour sortir, mange les chevaux des autres, monte l’escalier jusqu’au centre !',
    options: {
      arrivee: { label: 'Arrivée', values: CHV.ends, def: CHV.ends[0] },
      chevaux: { label: 'Chevaux', values: CHV.horses, def: 4 },
    } },
  { id: 'yams',      title: 'Yams', aka: 'Yahtzee',             emoji: '🎲', min: 1, cat: 'societe', ready: true, bots: true, impl: YamsGame,
    pitch: '5 dés, 3 lancers, 13 cases à remplir : vise le Yams !',
    options: { temps: { label: 'Secondes par tour', values: YMS.times, def: YMS.defaultTime } } },
  { id: 'skipbroc',  title: 'Skip-Broc', aka: 'Skip-Bo',        emoji: '🪜', min: 2, cat: 'societe', bots: true, ready: true, impl: SkipBrocGame,
    pitch: 'Monte les piles de 1 à 12 et vide ton talon le premier !',
    options: { talon: { label: 'Talon', values: STOCK_OPTIONS, def: `${SBR.defaultSize} cartes` } } },
  { id: 'scrabroc',  title: 'Scrabroc', aka: 'Scrabble',         emoji: '🔤', min: 2, cat: 'societe', bots: true, ready: true, impl: ScrabrocGame,
    pitch: 'Pose tes lettres sur le plateau et vise les cases qui comptent triple !',
    options: { temps: { label: 'Temps par tour', values: SCR.times, def: SCR.defaultTime } } },
  { id: 'pouilleux', title: 'Le Pouilleux', aka: 'Mistigri',     emoji: '🤡', min: 2, cat: 'societe', bots: true, ready: true, impl: PouilleuxGame,
    pitch: 'Pioche chez ton voisin, fais tes paires… et ne garde pas le valet de pique !',
    options: { gage: { label: 'Gage', values: POU.gages, def: POU.gages[0] } } },
  { id: 'tas', title: 'Le tas de merde',  emoji: '💩', min: 3, cat: 'societe', bots: true, ready: true, impl: TasGame,
    pitch: 'Fais un carré, tape sur le tas… et ne sois pas le dernier à taper !',
    options: { manches: { label: 'Manches', values: TAS.manches, def: 5 } } },
  { id: 'loto',      title: 'Loto',             emoji: '🎱', min: 1, cat: 'societe', ready: true, bots: (o) => o.mode !== 'Cartons papier', impl: LotoGame,
    pitch: 'La TV tire les boules : quine, double quine, carton plein !',
    options: {
      mode: { label: 'On joue avec', values: LOTO.modes, def: LOTO.defaultMode },
      partie: { label: 'Partie', values: LOTO.parties, def: LOTO.defaultPartie },
      cartons: { label: 'Cartons chacun', values: LOTO.cartons, def: LOTO.defaultCartons },
      vitesse: { label: 'Vitesse', values: LOTO.speeds, def: LOTO.defaultSpeed },
      marquage: { label: 'Marquage', values: LOTO.marks, def: LOTO.defaultMarks },
      theme: { label: 'Thème', values: LOTO.themes, def: LOTO.defaultTheme },
    } },
];

// Onglets du choix des jeux (téléphone de l'hôte et salon TV)
export const CATEGORIES = [
  { id: 'societe', title: 'Jeux de société', emoji: '🎲' },
  { id: 'fun', title: 'Jeux fun', emoji: '🎉' },
];

export const gameById = (id) => GAMES.find((g) => g.id === id) || null;
