import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music.dart';

/// Animateur vocal : la TV lit les questions et annonce les résultats (synthèse vocale
/// d'Android, ou du navigateur). La musique baisse pendant qu'il parle.
class Voice {
  Voice._();
  static final instance = Voice._();

  final _tts = FlutterTts();
  final _clip = AudioPlayer(); // annonces enregistrées (boules du Loto)
  bool muted = false;
  bool _ready = false;
  String? _then; // lu par la synthèse vocale à la fin de l'annonce enregistrée

  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    try {
      final p = await SharedPreferences.getInstance();
      muted = p.getBool('pb_voice_muted') ?? false;
      await _tts.setLanguage('fr-FR');
      // Android : 0,5 = vitesse normale ; navigateur : 1 = normale
      await _tts.setSpeechRate(kIsWeb ? 1.0 : 0.5);
      await _tts.setVolume(1);
      await _tts.setPitch(1.05);
      _tts.setStartHandler(() => Music.instance.duck(true));
      _tts.setCompletionHandler(() => Music.instance.duck(false));
      _tts.setCancelHandler(() => Music.instance.duck(false));
      _tts.setErrorHandler((_) => Music.instance.duck(false));
      await pbMixAudio(_clip); // ne coupe pas la musique (focus audio Android)
      await _clip.setReleaseMode(ReleaseMode.stop);
      _clip.onPlayerComplete.listen((_) {
        final t = _then;
        _then = null;
        if (t != null && t.isNotEmpty) {
          say(t); // la suite de l'annonce, lue par la synthèse vocale
        } else {
          Music.instance.duck(false);
        }
      });
    } catch (_) {}
  }

  /// Joue une annonce enregistrée (`assets/voix/<name>.ogg`) ; si elle ne se lance pas,
  /// la synthèse vocale lit [fallback] à la place
  /// [then] : texte lu par la synthèse vocale juste après (expression du Loto modifiée)
  Future<void> play(String name, {String? fallback, String? then}) async {
    if (muted || !_ready) return;
    try {
      await _tts.stop();
      _then = null;
      await _clip.stop();
      Music.instance.duck(true);
      _then = then;
      await _clip.play(AssetSource('voix/$name.ogg'), volume: 1);
    } catch (_) {
      _then = null;
      Music.instance.duck(false);
      if (fallback != null) await say(fallback);
    }
  }

  /// Lit un texte (coupe le précédent)
  Future<void> say(String text) async {
    if (muted || !_ready) return;
    final t = clean(text);
    if (t.isEmpty) return;
    _then = null;
    try {
      await _clip.stop();
      await _tts.stop();
      await _tts.speak(t);
    } catch (_) {}
  }

  Future<void> stop() async {
    _then = null;
    try {
      await _clip.stop();
      await _tts.stop();
    } catch (_) {}
    Music.instance.duck(false);
  }

  Future<bool> toggle() async {
    muted = !muted;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('pb_voice_muted', muted);
    } catch (_) {}
    if (muted) {
      await stop();
    } else {
      await say('Je suis l’animateur de PartyBroc !');
    }
    return muted;
  }

  /// Texte prêt à lire : sans emojis, symboles de calcul en mots
  static String clean(String s) {
    var t = s
        .replaceAll('×', ' fois ')
        .replaceAll('÷', ' divisé par ')
        .replaceAll('−', ' moins ')
        .replaceAll('²', ' au carré')
        .replaceAll(' % de ', ' pour cent de ')
        .replaceAll(RegExp(r'_{2,}'), ' … ')
        .replaceAll('«', '')
        .replaceAll('»', '');
    // emojis et symboles : ignorés (sinon la voix les nomme en anglais ou se tait)
    t = String.fromCharCodes(t.runes.map((r) =>
        (r >= 0x1F000 && r <= 0x1FAFF) || (r >= 0x2600 && r <= 0x27BF) || (r >= 0x2B00 && r <= 0x2BFF) || r == 0xFE0F || r == 0x200D ? 0x20 : r));
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// 4,50 € → « 4 euros 50 »
  static String euros(num v) {
    final e = v.floor();
    final c = ((v - e) * 100).round();
    return c == 0 ? '$e euros' : '$e euros $c';
  }
}

/// Ce que dit l'animateur, d'après l'état du salon (une seule fois par étape)
class VoiceDirector {
  String? _key;

  void onRoom(Map<String, dynamic> room) {
    final v = Voice.instance;
    if (v.muted) return;
    final live = room['game'] as Map<String, dynamic>?;
    final so = room['soiree'] as Map<String, dynamic>?;
    final players = {for (final p in (room['players'] as List? ?? const [])) (p as Map)['pid']: p['name'] as String? ?? ''};
    String name(Object? pid) => players[pid] ?? '';

    // Entre deux jeux d'une soirée, et à la fin
    if (live == null) {
      if (so != null && (so['step'] == 'interlude' || so['step'] == 'final')) {
        final key = 'soiree-${so['index']}-${so['step']}';
        if (key == _key) return;
        _key = key;
        final rk = (so['ranking'] as List? ?? const []).cast<Map>();
        final first = rk.where((r) => r['rank'] == 1).map((r) => name(r['pid'])).where((n) => n.isNotEmpty).toList();
        final who = first.join(' et ');
        if (so['step'] == 'final') {
          v.say(first.isEmpty ? 'Fin de la soirée ! Bravo à tous !' : '$who remporte la soirée ! Bravo à tous !');
        } else {
          v.say(first.isEmpty ? 'Classement de la soirée.' : 'Classement de la soirée. En tête : $who !');
        }
      } else {
        _key = null;
      }
      return;
    }

    final id = live['id'] as String? ?? '';
    final phase = live['phase'] as String? ?? '';
    // repeat : « Je répète » de l'hôte au Loto (la dernière boule est redite)
    final key = '$id-${live['index'] ?? ''}-${live['turn'] ?? ''}-$phase-${live['repeat'] ?? ''}-${(live['checked'] as Map?)?['no'] ?? ''}';
    if (key == _key) return;
    _key = key;
    final text = _line(room, live, id, phase, name);
    if (text == null || text.isEmpty) return;
    // Loto : la boule est annoncée par une voix enregistrée (tools/voix_loto.py)
    if (id == 'loto' && phase == 'draw' && live['last'] is num) {
      final n = (live['last'] as num).toInt();
      if (live['nickVoice'] == 'num') {
        // Expression modifiée dans ce salon : numéro enregistré, puis l'expression par la TV
        final nick = live['nick'] as String?;
        v.play('lotonum_$n', fallback: text, then: nick == null || nick.isEmpty ? null : '${nick[0].toUpperCase()}${nick.substring(1)} !');
      } else {
        v.play('loto_$n', fallback: text);
      }
    } else {
      v.say(text);
    }
  }

  String? _line(Map<String, dynamic> room, Map<String, dynamic> live, String id, String phase, String Function(Object?) name) {
    String s(String k) => live[k] as String? ?? '';
    List<String> list(String k) => [for (final x in (live[k] as List? ?? const [])) '$x'];

    if (phase == 'intro') {
      final g = (room['games'] as List? ?? const []).cast<Map>().where((g) => g['id'] == id).firstOrNull;
      return g == null ? null : '${g['title']} ! C’est parti !';
    }
    if (id == 'meninges') return _meninges(live, phase, name);
    if (phase == 'podium') {
      final rk = (live['ranking'] as List? ?? const []).cast<Map>();
      final first = rk.where((r) => r['rank'] == 1 && (r['score'] as num? ?? 0) > 0).map((r) => name(r['pid'])).toList();
      return first.isEmpty ? 'Fin de la partie !' : 'Bravo ${first.join(' et ')} !';
    }
    switch (id) {
      case 'quiz':
        if (phase == 'question') return s('question');
        if (phase == 'reveal') {
          final a = list('answers');
          final c = (live['correct'] as num?)?.toInt();
          return c != null && c < a.length ? 'La bonne réponse : ${a[c]}' : null;
        }
      case 'quidenous':
        if (phase == 'write') return 'Inventez une question en secret sur votre téléphone !';
        if (phase == 'vote') return 'Selon vous… ${s('prompt')}';
        if (phase == 'reveal') {
          final w = list('winners').map(name).where((n) => n.isNotEmpty).toList();
          if (w.isEmpty) return 'Personne n’a voté !';
          return w.length == 1 ? 'C’est ${w.first} !' : 'Égalité entre ${w.sublist(0, w.length - 1).join(', ')} et ${w.last} !';
        }
        if (phase == 'titres') return 'Et voici vos titres !';
      case 'droles':
        if (phase == 'write') return s('prompt');
        if (phase == 'vote') return 'Votez pour la réponse la plus drôle !';
      case 'fatal':
        // Pendant le duel, c'est l'animateur qui parle
        final pair = list('pair');
        if (pair.length < 2) return null;
        if (phase == 'bet') return '${s('round')} ! ${name(pair[0])}, contre ${name(pair[1])} ! Faites vos paris !';
        if (phase == 'out') {
          final lost = (live['hand'] as num?)?.toInt() ?? 0;
          return '${name(pair[lost])} est éliminé ! ${name(live['winner'])} ${live['final'] == true ? 'remporte le tournoi' : 'gagne le duel'} !';
        }
      case 'mime':
        if (phase == 'choose') return 'À ${name(live['mimer'])} de mimer !';
        if (phase == 'mime') return 'Mimez ! Sans parler !';
        if (phase == 'reveal') return 'C’était : ${live['word'] ?? ''} !';
      case 'duel':
        if (phase == 'ready') return 'Duel ${(live['index'] as num? ?? 0).toInt() + 1} ! Qui dessine ? Mystère !';
        if (phase == 'draw') return 'À vos crayons !';
        if (phase == 'reveal') {
          final d = list('drawers');
          final w = list('words');
          if (d.length < 2 || w.length < 2) return null;
          final win = (live['winner'] as num?)?.toInt();
          final res = win == null ? 'Égalité !' : '${name(d[win])} gagne le duel !';
          return 'Joueur 1, c’était ${name(d[0])}, avec ${w[0]}. Joueur 2, c’était ${name(d[1])}, avec ${w[1]}. $res';
        }
      case 'dessin':
        if (phase == 'draw') return '${name(live['drawer'])} dessine !';
        if (phase == 'reveal') return 'C’était : ${s('word')}';
      case 'justeprix':
        if (phase == 'ask') return 'Combien coûte : ${s('name')}, ${s('detail')} ?';
        if (phase == 'reveal' && live['price'] is num) return 'Le prix moyen : ${Voice.euros(live['price'] as num)}';
      case 'quiadit':
        if (phase == 'write') return 'Répondez en secret sur votre téléphone !';
        if (phase == 'ask') return '${s('prompt')} : ${s('text')}. Qui a écrit ça ?';
        if (phase == 'reveal') return 'C’était ${name(live['author'])} !';
      case 'photoroulette':
        if (phase == 'pick') return 'Choisissez vos photos sur votre téléphone !';
        if (phase == 'ask') return 'À qui est cette photo ?';
        if (phase == 'reveal') return 'C’était à ${name(live['owner'])} !';
      case 'bluff':
        if (phase == 'write') return 'Écrivez votre anecdote en secret !';
        if (phase == 'ask') return '${name(live['author'])}, défends ton histoire ! Vrai, ou bluff ?';
        if (phase == 'reveal') return live['truth'] == 'v' ? 'C’était vrai !' : 'C’était un bluff !';
      case 'chiffres':
        if (phase == 'draw' && (live['letters'] as List? ?? const []).isEmpty) return '${name(live['drawer'])} fait le tirage !';
        if (phase == 'think' && live['kind'] == 'C') return 'Le compte est bon : ${live['target']} !';
        if (phase == 'think' && live['kind'] == 'L') return 'Le mot le plus long, c’est parti !';
      case 'trait':
        if (phase == 'ask') return '${s('name')} ! D’un seul trait !';
        if (phase == 'reveal') {
          final d = (live['done'] as List? ?? const []).cast<Map>();
          return d.isEmpty ? 'Personne n’a trouvé ! Voici la solution.' : '${name(d.first['pid'])} a été le plus rapide !';
        }
      case 'calcul':
        if (phase == 'ask') return '${s('expr')} ?';
        if (phase == 'reveal') return 'Résultat : ${live['value']}';
      case 'memoire':
        if (phase == 'show') return 'Mémorisez bien !';
        if (phase == 'ask') return s('say');
      case 'zoom':
        if (phase == 'ask') return 'Qu’est-ce que c’est ?';
        if (phase == 'reveal') {
          final a = list('choices');
          final c = (live['correct'] as num?)?.toInt();
          return c != null && c < a.length ? 'C’était : ${a[c]}' : null;
        }
      case 'survie':
        if (phase == 'ask') return '${s('statement')} Vrai ou faux ?';
        if (phase == 'reveal') return '${live['truth'] == true ? 'Vrai !' : 'Faux !'} ${s('explain')}';
      case 'reflexes':
        if (phase == 'ready') {
          const names = {
            'feu': 'Feu vert ! Attendez le vert.',
            'taps': 'Marathon de taps !',
            'couleur': 'Bonne couleur ! Touchez la couleur de l’encre.',
            'compte': 'Compte vite !',
            'cible': 'Cibles !',
            'fleches': 'Flèches ! Attention aux erreurs.',
            'intrus': 'Trouvez l’intrus !',
            'chrono': 'Chrono à l’aveugle !',
            'ordre': 'Dans l’ordre ! De 1 à 12.',
            'bulles': 'Éclatez les ballons ! Attention aux cactus.',
            'jumeaux': 'Trouvez les jumeaux !',
            'pigeon': 'Pigeon vole !',
            'contraire': 'Flèches à l’envers ! Touchez la direction opposée.',
            'taupes': 'Tape-taupe ! Attention aux bombes.',
            'pareil': 'Stop aux pareils ! Tapez quand les deux sont identiques.',
            'zone': 'Pile dedans ! Arrêtez le curseur au milieu du vert.',
            'soleil': 'Un, deux, trois, soleil !',
            'feinte': 'Le faux départ ! Seulement sur le vert.',
            'son': 'Au son ! Attendez la clochette.',
            'meche': 'La mèche ! Lâchez avant le boum.',
            'attrape': 'Attrape-le ! Avant le sol.',
            'mouche': 'Le moustique ! Écrasez-le trois fois.',
            'coffre': 'Le coffre ! Trois crans de suite.',
            'tranche': 'Tranchez les fruits ! Pas les bombes.',
            'fil': 'Le fil ! Sans toucher les bords.',
            'jacques': 'Jacques a dit !',
          };
          final t = names[s('type')];
          if (t == null) return null;
          final target = (live['target'] as num?)?.toInt();
          return s('type') == 'chrono' && target != null ? '$t Arrêtez-le à ${target ~/ 1000} secondes.' : t;
        }
      case 'expressions':
        if (phase == 'ask') {
          final t = s('text');
          return s('kind') == 'sens' ? 'Que veut dire : $t ?' : t.replaceAll('___', 'quoi');
        }
        if (phase == 'reveal') {
          final full = s('full');
          return s('kind') == 'sens' ? '$full : ${s('meaning')}' : full;
        }
      case 'rebus':
        if (phase == 'ask') return 'Emoji rébus : ${s('category')} !';
        if (phase == 'reveal') {
          final a = list('choices');
          final c = (live['correct'] as num?)?.toInt();
          return c != null && c < a.length ? 'C’était : ${a[c]}' : null;
        }
      case 'yams':
        final e = live['event'];
        if (phase == 'turn') {
          final who = name(live['current']);
          return who.isEmpty ? null : 'À toi, $who !';
        }
        if (phase == 'scored' && e is Map && e['k'] == 'yams' && (e['v'] as num? ?? 0) > 0) return 'Yams ! Bravo ${name(e['pid'])} !';
      case 'loto':
        if (phase == 'choose') return 'Choisissez vos cartons sur votre téléphone !';
        if (phase == 'check') {
          // Carton imprimé vérifié par son numéro
          final c = live['checked'];
          if (c is! Map) return 'On vérifie !';
          final miss = [for (final n in (c['missing'] as List? ?? const [])) '$n'];
          if (c['ok'] == true) return 'Carton ${c['no']} : c’est gagné !';
          if (miss.length > 4) return 'Carton ${c['no']} : pas encore ! Il manque ${miss.length} numéros.';
          return 'Carton ${c['no']} : pas encore ! Il manque le ${miss.length == 1 ? miss.first : '${miss.sublist(0, miss.length - 1).join(', le ')} et le ${miss.last}'}.';
        }
        if (phase == 'draw' && live['last'] is num) {
          // « Le 22 ! 2 et 2. Les deux canards. »
          final n = (live['last'] as num).toInt();
          final nick = s('nick');
          return [
            'Le $n !',
            if (n >= 10 && n % 10 != 0) '${n ~/ 10} et ${n % 10}.',
            if (nick.isNotEmpty) '${nick[0].toUpperCase()}${nick.substring(1)}.',
          ].join(' ');
        }
        if (phase == 'win') {
          final e = live['event'];
          if (e is Map && e['k'] == 'win') {
            final what = switch (e['prize']) { 'ligne' => 'Une ligne', 'deux' => 'Deux lignes', _ => 'Carton plein' };
            final who = [
              for (final p in (e['pids'] as List? ?? const [])) name(p),
              for (final n in (e['names'] as List? ?? const [])) '$n',
            ].join(' et ');
            if (who.isEmpty) return '$what !';
            return '$what pour $who !';
          }
        }
      case 'preferences':
        if (phase == 'fill') return 'Répondez en secret sur votre téléphone !';
        // Sans l'emoji du début (« 🔵 Bleu » → « Bleu »)
        final v = s('value').replaceAll(RegExp(r'^[^\p{L}\d]+', unicode: true), '');
        if (phase == 'ask') return '${s('ask').replaceAll('…', '')} $v ?';
        if (phase == 'reveal') {
          final who = [for (final h in list('holders')) name(h)].where((n) => n.isNotEmpty).toList();
          if (who.isEmpty) return null;
          return who.length == 1 ? 'C’était ${who.first} !' : 'C’était ${who.sublist(0, who.length - 1).join(', ')} et ${who.last} !';
        }
    }
    return null;
  }

  // Bataille de méninges : l'épreuve, les annonces en direct (prise de tête, séries…), la pesée finale
  String? _meninges(Map<String, dynamic> live, String phase, String Function(Object?) name) {
    final e = (live['epr'] as Map?) ?? const {};
    final cat = (live['cats'] as List? ?? const []).cast<Map>().where((c) => c['id'] == e['cat']).firstOrNull;
    final news = (live['news'] as Map?)?['text'] as String?;
    if (phase == 'announce') return '${cat?['name'] ?? ''} : ${e['title'] ?? ''} ! ${e['desc'] ?? ''}';
    if (phase == 'go') return news ?? 'Partez !';
    if (phase == 'result') return news;
    if (phase == 'podium') {
      final pl = ((live['players'] as Map?) ?? const {}).entries.toList()
        ..sort((a, b) => (((a.value as Map)['w'] as num?) ?? 0).compareTo(((b.value as Map)['w'] as num?) ?? 0));
      if (pl.isEmpty) return 'Fin de la partie !';
      final parts = [for (final p in pl.length > 4 ? pl.sublist(pl.length - 4) : pl) '${name(p.key)}, ${(p.value as Map)['w']} grammes'];
      final last = parts.removeLast();
      return '${parts.isEmpty ? '' : '${parts.join('… ')}… '}Et le cerveau le plus lourd : $last ! Bravo !';
    }
    return null;
  }
}
