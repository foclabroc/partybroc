import 'package:flutter/material.dart';

import '../models.dart';
import 'calcul_ui.dart';
import 'blindtest_ui.dart';
import 'cine_ui.dart';
import 'meninges_ui.dart';
import 'rebus_ui.dart';
import 'expressions_ui.dart';
import 'dessin_ui.dart';
import 'duel_ui.dart';
import 'mime_ui.dart';
import 'justeprix_ui.dart';
import 'memoire_ui.dart';
import 'preferences_ui.dart';
import 'quiadit_ui.dart';
import 'bluff_ui.dart';
import 'chevaux_ui.dart';
import 'chiffres_ui.dart';
import 'photoroulette_ui.dart';
import 'loto_ui.dart';
import 'oie_ui.dart';
import 'serpents_ui.dart';
import 'yams_ui.dart';
import 'skipbroc_ui.dart';
import 'scrabroc_ui.dart';
import 'pouilleux_ui.dart';
import 'tas_ui.dart';
import 'pioche_ui.dart';
import 'fatal_ui.dart';
import 'survie_ui.dart';
import 'zoom_ui.dart';
import 'droles_ui.dart';
import 'quidenous_ui.dart';
import 'quiz_state.dart';
import 'quiz_tv.dart';
import 'reflexes_ui.dart';
import 'trait_ui.dart';

/// Ce que montre l'écran TV pendant une partie (toile 1920×1080).
/// Servi aussi aux téléphones des joueurs à distance, en petit.
Widget tvGameView(RoomView room) {
  final live = room.live!;
  return switch (live['id']) {
    'quiz' => QuizTv(room: room, q: QuizState.fromJson(live)),
    'quidenous' => QdnTv(room: room, live: live),
    'droles' => DrlTv(room: room, live: live),
    'reflexes' => RfxTv(room: room, live: live),
    'dessin' => DsnTv(room: room, live: live),
    'duel' => DuelTv(room: room, live: live),
    'fatal' => FatTv(room: room, live: live),
    'mime' => MimeTv(room: room, live: live),
    'justeprix' => JpTv(room: room, live: live),
    'quiadit' => QadTv(room: room, live: live),
    'photoroulette' => PhrTv(room: room, live: live),
    'calcul' => CalcTv(room: room, live: live),
    'memoire' => MemTv(room: room, live: live),
    'preferences' => PrfTv(room: room, live: live),
    'zoom' => ZoomTv(room: room, live: live),
    'survie' => SurvTv(room: room, live: live),
    'rebus' => RbsTv(room: room, live: live),
    'blindtest' => BtTv(room: room, live: live),
    'cine' => CineTv(room: room, live: live),
    'meninges' => MngTv(room: room, live: live),
    'expressions' => ExpTv(room: room, live: live),
    'pioche' => PchTv(room: room, live: live),
    'oie' => OieTv(room: room, live: live),
    'serpents' => SnkTv(room: room, live: live),
    'chevaux' => ChvTv(room: room, live: live),
    'yams' => YmsTv(room: room, live: live),
    'skipbroc' => SbrTv(room: room, live: live),
    'scrabroc' => ScrTv(room: room, live: live),
    'pouilleux' => PouTv(room: room, live: live),
    'tas' => TasTv(room: room, live: live),
    'loto' => LotoTv(room: room, live: live),
    'bluff' => BlfTv(room: room, live: live),
    'chiffres' => CelTv(room: room, live: live),
    'trait' => TrtTv(room: room, live: live),
    _ => const SizedBox.shrink(),
  };
}
