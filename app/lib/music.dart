import 'dart:math';

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Musique de fond de l'écran TV : « salon » au salon et au podium, « jeu » pendant les parties.
/// Salon : les morceaux salon_*.ogg en lecture aléatoire (le suivant démarre tout seul,
/// jamais deux fois le même d'affilée). Jeu : jeu.ogg en boucle. Fichiers dans assets/music/
/// (jeu : Mixkit, licence gratuite sans mention obligatoire ; licence Pixabay pour les autres :
/// salon_cocktail Alex Morgan, salon_happy The_Mountain, salon_funky BombinSound,
/// noel1…3 Melodigne, pour le Loto en thème Noël).
/// Android : aucun de nos lecteurs ne prend le « focus audio ». Par défaut, chaque
/// lecteur le prend en démarrant, et Android met alors en pause celui qui jouait :
/// le bruitage d'arrivée d'un joueur coupait la musique du salon pour de bon.
final AudioContext pbAudioContext = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();

Future<void> pbMixAudio(AudioPlayer p) async {
  if (kIsWeb) return;
  try {
    await p.setAudioContext(pbAudioContext);
  } catch (_) {}
}

class Music {
  Music._();
  static final instance = Music._();

  static const playlists = <String, List<String>>{
    'salon': ['salon_cocktail', 'salon_happy', 'salon_funky'],
    'jeu': ['jeu'],
    // Loto en thème Noël : 3 musiques de Noël (Melodigne, Pixabay) enchaînées, jamais la même deux fois d'affilée
    'noel': ['noel1', 'noel2', 'noel3'],
  };

  final _player = AudioPlayer();
  final _rnd = Random();
  String? _want; // ambiance demandée ('salon' ou 'jeu')
  String? _playing; // ambiance réellement lancée
  String? _last; // dernier morceau joué (pour ne pas le rejouer tout de suite)
  bool muted = false;
  bool _ready = false;
  bool _held = false; // pause voulue (appli en arrière-plan)
  bool _switching = false; // changement de morceau en cours
  static const volume = 0.45;

  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    try {
      final p = await SharedPreferences.getInstance();
      muted = p.getBool('pb_muted') ?? false;
      await pbMixAudio(_player);
      await _player.setVolume(volume);
      // Filet de sécurité : si autre chose met la musique en pause (Android), on la relance
      _player.onPlayerStateChanged.listen((s) {
        if (s == PlayerState.paused && !_held && !_switching && !muted && _playing != null && _playing == _want) {
          Timer(const Duration(milliseconds: 400), () {
            if (_player.state == PlayerState.paused && !_held && !muted && _playing == _want) _player.resume();
          });
        }
      });
      // Fin d'un morceau du salon : le suivant, au hasard
      _player.onPlayerComplete.listen((_) {
        if (!muted && _playing != null && _playing == _want && playlists[_playing]!.length > 1) _start();
      });
    } catch (_) {}
  }

  /// Demande une piste ('salon' ou 'jeu'). Ne relance rien si c'est déjà elle.
  Future<void> play(String track) async {
    _want = track;
    if (muted || _playing == track) return;
    await _start();
  }

  Future<void> _start() async {
    final t = _want;
    if (t == null) return;
    // « off » : silence (Blind test, l'extrait joue à la place)
    if (t == 'off') {
      _switching = true;
      try {
        await _player.stop();
      } catch (_) {}
      _switching = false;
      _playing = 'off';
      return;
    }
    final list = playlists[t] ?? [t];
    final choices = list.length > 1 ? list.where((x) => x != _last).toList() : list;
    final track = choices[_rnd.nextInt(choices.length)];
    _switching = true;
    try {
      await _player.stop();
      // Une seule piste (jeu) : en boucle ; une liste (salon) : on enchaîne à la fin
      await _player.setReleaseMode(list.length > 1 ? ReleaseMode.stop : ReleaseMode.loop);
      await _player.play(AssetSource('music/$track.ogg'), volume: volume);
      _playing = t;
      _last = track;
    } catch (_) {
      // Navigateur : la lecture automatique est bloquée tant qu'on n'a pas touché l'écran.
      _playing = null;
    } finally {
      _switching = false;
    }
  }

  /// Musique plus basse pendant que l'animateur parle
  Future<void> duck(bool on) async {
    try {
      await _player.setVolume(on ? volume * 0.3 : volume);
    } catch (_) {}
  }

  /// À appeler au premier appui (clic, télécommande) : débloque le son dans un navigateur
  Future<void> unlock() async {
    if (!muted && _playing == null && _want != null) await _start();
  }

  /// Appli en arrière-plan : on coupe le son ; au retour on le remet
  Future<void> pause() async {
    _held = true;
    try {
      await _player.pause();
    } catch (_) {}
  }

  Future<void> resume() async {
    _held = false;
    if (muted || _want == null) return;
    try {
      if (_playing == _want) {
        await _player.resume();
      } else {
        await _start();
      }
    } catch (_) {}
  }

  Future<bool> toggle() async {
    muted = !muted;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('pb_muted', muted);
    } catch (_) {}
    if (muted) {
      await _player.stop();
      _playing = null;
    } else {
      await _start();
    }
    return muted;
  }
}
