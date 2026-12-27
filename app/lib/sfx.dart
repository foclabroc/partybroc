import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music.dart';

/// Bruitages de l'écran TV (assets/sfx/*.ogg, fabriqués par tools/bruitages.py,
/// remplaçables par d'autres .ogg du même nom). Indépendants de la musique,
/// avec leur propre bouton « Bruitages ».
class Sfx {
  Sfx._();
  static final instance = Sfx._();

  static const names = ['pop', 'tick', 'whoosh', 'ding', 'buzz', 'fanfare', 'boom', 'applause', 'des', 'tic', 'tac', 'clochette', 'verre'];
  static const volume = 0.8;

  // Quelques lecteurs en tourniquet : deux sons peuvent se chevaucher (feu d'artifice…)
  final _players = <AudioPlayer>[];
  int _next = 0;
  bool muted = false;
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    try {
      final p = await SharedPreferences.getInstance();
      muted = p.getBool('pb_sfx_muted') ?? false;
      for (var i = 0; i < 4; i++) {
        final a = AudioPlayer();
        await pbMixAudio(a); // ne coupe pas la musique (focus audio Android)
        await a.setReleaseMode(ReleaseMode.stop);
        // Android : lecteur « basse latence » pour les sons courts
        if (!kIsWeb) await a.setPlayerMode(PlayerMode.lowLatency);
        _players.add(a);
      }
    } catch (_) {}
  }

  /// Joue un bruitage (sans jamais bloquer ni lever d'erreur)
  /// [always] : même avec les bruitages coupés (l'épreuve « Au son » se joue à l'oreille)
  void play(String name, {double vol = 1, bool always = false}) {
    if ((muted && !always) || _players.isEmpty) return;
    final a = _players[_next];
    _next = (_next + 1) % _players.length;
    unawaited(() async {
      try {
        await a.stop();
        await a.play(AssetSource('sfx/$name.ogg'), volume: volume * vol);
      } catch (_) {
        // navigateur : son bloqué tant qu'on n'a pas touché l'écran
      }
    }());
  }

  Future<bool> toggle() async {
    muted = !muted;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('pb_sfx_muted', muted);
    } catch (_) {}
    if (!muted) play('pop');
    return muted;
  }
}

/// Déclenche les bruitages d'après l'état du salon reçu par la TV :
/// arrivée d'un joueur, nouvelle question, 3 dernières secondes, révélation, élimination, podium.
class SfxDirector {
  String? _phaseKey;
  int _players = -1;
  final _ticks = <Timer>[];
  Timer? _show;
  int? _ymsRoll;
  int? _mngOk;
  DateTime _mngPop = DateTime(2000);

  static const _askPhases = {'question', 'ask', 'vote', 'write', 'draw', 'go'};

  // Course de réflexes : épreuves qui ont leurs propres bruits
  bool _rfxSounds(Map<String, dynamic> live, int endsIn) {
    final from = ((live['duration'] as num?)?.toInt() ?? 0) - endsIn;
    void at(Object? ms, String name, {double vol = 1, bool always = false}) {
      final d = (ms as num).toInt() - from;
      if (d >= 0) _ticks.add(Timer(Duration(milliseconds: d), () => Sfx.instance.play(name, vol: vol, always: always)));
    }

    List rows(String k) => (live[k] as List?) ?? const [];
    switch (live['type']) {
      case 'son':
        for (final s in rows('sounds')) {
          at(s[0], s[1] as String, always: true);
        }
      case 'soleil':
        for (final s in rows('stops')) {
          at(s[0], 'buzz', vol: .7);
        }
      case 'meche':
        at(live['at'], 'boom');
      case 'feinte' || 'pareil':
        break;
      default:
        return false;
    }
    return true;
  }

  void onRoom(Map<String, dynamic> room) {
    final players = (room['players'] as List?)?.length ?? 0;
    final live = room['game'] as Map<String, dynamic>?;
    // Un joueur de plus au salon
    if (live == null && _players >= 0 && players > _players) Sfx.instance.play('pop');
    _players = players;

    // Yams, Petits chevaux : bruit des dés à chaque lancer
    final roll = (live?['id'] == 'yams' || live?['id'] == 'chevaux') ? (live!['rollSeq'] as num?)?.toInt() : null;
    if (roll != null && _ymsRoll != null && roll > _ymsRoll!) Sfx.instance.play('des');
    _ymsRoll = roll;

    // Bataille de méninges : petit « plop » à chaque bonne réponse (4 par seconde au plus)
    final ok = live?['id'] == 'meninges' ? (live!['correctSeq'] as num?)?.toInt() : null;
    if (ok != null && _mngOk != null && ok > _mngOk! && DateTime.now().difference(_mngPop).inMilliseconds > 250) {
      _mngPop = DateTime.now();
      Sfx.instance.play('pop', vol: .35);
    }
    _mngOk = ok;

    final phase = live?['phase'] as String?;
    // Duel fatal : un son à chaque action de l'animateur (seq)
    final fatSeq = live?['id'] == 'fatal' && phase == 'duel' ? '${live!['seq']}' : '';
    // Loto : carton imprimé vérifié
    final checked = live?['id'] == 'loto' && phase == 'check' ? live!['checked'] as Map? : null;
    final lotoNo = checked == null ? '' : '-${checked['no']}';
    final key = live == null ? null : '${live['id']}-${live['index'] ?? live['turn'] ?? ''}-$phase$fatSeq$lotoNo';
    if (key == _phaseKey) return;
    _phaseKey = key;
    _clearTicks();
    if (live == null || phase == null) return;

    final endsIn = (live['endsIn'] as num?)?.toInt() ?? 0;
    if (checked != null) {
      Sfx.instance.play(checked['ok'] == true ? 'ding' : 'buzz');
    } else if (live['id'] == 'fatal' && (phase == 'duel' || phase == 'out')) {
      _fatal(live, phase);
    } else if (phase == 'go' && live['id'] == 'reflexes' && _rfxSounds(live, endsIn)) {
      // les bruits de l'épreuve, sans tic-tac : il annoncerait le moment de taper
    } else if (_askPhases.contains(phase) && live['id'] == 'blindtest') {
      // Blind test : rien par-dessus l'extrait
    } else if (_askPhases.contains(phase)) {
      Sfx.instance.play('whoosh', vol: .7);
      // tic-tac des 3 dernières secondes
      for (final s in [3, 2, 1]) {
        final at = endsIn - s * 1000;
        if (at > 300) _ticks.add(Timer(Duration(milliseconds: at), () => Sfx.instance.play('tick')));
      }
    } else if (phase == 'reveal' || phase == 'result') {
      final out = (live['out'] as List?) ?? const [];
      Sfx.instance.play(out.isNotEmpty ? 'buzz' : 'ding');
    } else if (phase == 'count') {
      // Selon vous, qui… ? : un « plop » par vote dévoilé
      final n = (live['drops'] as List?)?.length ?? 0;
      final start = (live['startMs'] as num?)?.toInt() ?? 700, step = (live['stepMs'] as num?)?.toInt() ?? 500;
      final late = ((live['duration'] as num?)?.toInt() ?? endsIn) - endsIn;
      for (var i = 0; i < n; i++) {
        final at = start + i * step - late;
        if (at >= 0) _ticks.add(Timer(Duration(milliseconds: at), () => Sfx.instance.play('pop', vol: .8)));
      }
    } else if (phase == 'titres') {
      Sfx.instance.play('applause', vol: .7);
    } else if (phase == 'podium') {
      _celebrate();
    }
  }

  int? _fatQ; // pour ne jouer Bon / Faux qu'une fois par réponse
  void _fatal(Map<String, dynamic> live, String phase) {
    if (phase == 'out') {
      _fatQ = null;
      Sfx.instance.play('buzz');
      Sfx.instance.play('boom');
      return;
    }
    final last = live['last'] as Map?;
    final id = last == null ? null : Object.hash(last['ok'], last['text']);
    final run = live['run'] == true;
    if (id != null && id != _fatQ) {
      Sfx.instance.play(last!['ok'] == true ? 'clochette' : last['pass'] == true ? 'whoosh' : 'verre');
    } else if (run) {
      Sfx.instance.play('whoosh', vol: .7);
    }
    _fatQ = id;
    if (!run) return;
    // Chronomètre : tic, tac à chaque seconde, plus fort sous 10 secondes, deux fois plus vite sous 5
    final left = ((live['t'] as List?)?[(live['hand'] as num?)?.toInt() ?? 0] as num?)?.toInt() ?? 0;
    for (var h = left ~/ 500; h >= 1; h--) {
      if (h.isOdd && h > 10) continue; // h = demi-secondes restantes
      final tic = h > 10 ? (h ~/ 2).isEven : h.isEven;
      _ticks.add(Timer(Duration(milliseconds: left - h * 500), () => Sfx.instance.play(tic ? 'tic' : 'tac', vol: h > 20 ? .55 : 1)));
    }
  }

  // Podium : fanfare, feu d'artifice, applaudissements
  void _celebrate() {
    Sfx.instance.play('fanfare');
    for (final (ms, v) in [(1600, .9), (2600, .7), (3300, .8), (4400, .6), (5600, .7)]) {
      _ticks.add(Timer(Duration(milliseconds: ms), () => Sfx.instance.play('boom', vol: v)));
    }
    _ticks.add(Timer(const Duration(milliseconds: 2200), () => Sfx.instance.play('applause', vol: .8)));
  }

  void _clearTicks() {
    for (final t in _ticks) {
      t.cancel();
    }
    _ticks.clear();
    _show?.cancel();
  }

  void dispose() => _clearTicks();
}
