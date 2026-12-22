import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/countdown.dart';
import '../widgets/fireworks.dart';
import 'common_ui.dart';
import 'loto_machine.dart';

const _green = Color(0xFF3DAA3D);
const _red = Color(0xFFE53935);
const _ink = Color(0xFF111111);

/// Thème du Loto (option « Thème » de l'hôte) : « noel » = Noël doré (fond vert sapin, or,
/// boules métallisées, titre « Grand Loto de Noël »). Posé autour de la TV et du téléphone,
/// lu par les boules, les cartons, le tableau et le boulier.
class LotoTheme extends InheritedWidget {
  const LotoTheme({super.key, required this.noel, required super.child});
  final bool noel;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LotoTheme>()?.noel ?? false;

  @override
  bool updateShouldNotify(LotoTheme old) => old.noel != noel;
}

bool _isNoel(Map<String, dynamic> live) => live['theme'] == 'noel';

// Couleurs du thème Noël doré
const noelGold = Color(0xFFD8B25A);
const noelGoldLight = Color(0xFFF3D58A);
const noelGreen = Color(0xFF0D3A2B);
const noelGreenDark = Color(0xFF082419);
const noelMuted = Color(0xFFCFE3D6);

/// Couleur d'une boule selon sa dizaine (Noël : rouge, or, vert, argent, bordeaux… métallisés)
Color lotoBallColor(int n, {bool noel = false}) => (noel
    ? const [
        Color(0xFFC0182B), Color(0xFFD4A640), Color(0xFF1E7A52), Color(0xFFB9C3CC), Color(0xFF8E1B3A),
        Color(0xFFE0B85C), Color(0xFF2A8F8A), Color(0xFFC87A3A), Color(0xFF6E4AB0),
      ]
    : const [
        Color(0xFFE53935), Color(0xFFFF8A3D), Color(0xFFF5C318), Color(0xFF3DAA3D), Color(0xFF2EC4B6),
        Color(0xFF2D7FE0), Color(0xFF7B5CFF), Color(0xFFC86BFF), Color(0xFFFF4FA3),
      ])[(n >= 90 ? 8 : n ~/ 10)];

/// Dégradé d'une boule : brillant normal, ou métal poli avec un éclat blanc (Noël)
RadialGradient lotoBallGradient(Color c, {bool noel = false}) => noel
    ? RadialGradient(center: const Alignment(-.36, -.44), colors: [Colors.white, Color.lerp(c, Colors.white, .45)!, c, Color.lerp(c, Colors.black, .55)!], stops: const [0, .14, .52, 1])
    : RadialGradient(center: const Alignment(-.35, -.4), colors: [Color.lerp(c, Colors.white, .45)!, c, Color.lerp(c, Colors.black, .35)!], stops: const [0, .55, 1]);

/// Une boule de loto
class LotoBall extends StatelessWidget {
  const LotoBall({super.key, required this.n, required this.size});
  final int n;
  final double size;

  @override
  Widget build(BuildContext context) {
    final noel = LotoTheme.of(context);
    final c = lotoBallColor(n, noel: noel);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: lotoBallGradient(c, noel: noel),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .4), offset: Offset(0, size * .05))],
      ),
      alignment: Alignment.center,
      child: Container(
        width: size * .58,
        height: size * .58,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: noel ? const Color(0xFFFFFAF0) : Colors.white, shape: BoxShape.circle),
        child: Text('$n', style: Pb.t(size * .3, weight: 700, color: noel ? const Color(0xFF1D2A22) : _ink, height: 1)),
      ),
    );
  }
}

/// Un carton : 3 lignes × 9 colonnes, cases vides de couleur (comme un carton papier),
/// cadre décoré et numéro de série (« N° 017/300 »)
class LotoCarton extends StatelessWidget {
  const LotoCarton({super.key, required this.grid, required this.marks, this.no, this.series = 300, this.onTap, this.width = 358, this.tint = _green});
  final List<List<int>> grid;
  final Set<int> marks;
  final int? no;
  final int series;
  final ValueChanged<int>? onTap;
  final double width;
  final Color tint;

  static const _outer = BorderRadius.only(topLeft: Radius.circular(22), bottomRight: Radius.circular(22), topRight: Radius.circular(8), bottomLeft: Radius.circular(8));

  @override
  Widget build(BuildContext context) {
    final inner = width - 16;
    final cw = (inner - 6) / 9;
    final ch = cw * 1.28;
    final k = width / 358; // échelle des petits textes
    final noel = LotoTheme.of(context);
    final red = noel ? noelGold : _red; // couleur du cadre et des traits
    final ink = noel ? noelGreen : _red; // en-tête
    final tint = noel ? noelGreen : this.tint;
    return Container(
      width: width,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: _outer,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: noel ? const [Color(0xFFA77C2A), Color(0xFFFBE7A8), Color(0xFFA77C2A)] : [_red, Color.lerp(_red, Pb.yellow, .55)!, _red]),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 16, offset: Offset(0, 7))],
      ),
      child: Container(
        padding: EdgeInsets.fromLTRB(5, 4 * k, 5, 5),
        decoration: const BoxDecoration(
          color: Color(0xFFFFFBF2),
          borderRadius: BorderRadius.only(topLeft: Radius.circular(19), bottomRight: Radius.circular(19), topRight: Radius.circular(5), bottomLeft: Radius.circular(5)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // En-tête : nom du jeu et numéro de série dans un onglet rouge
          Row(children: [
            Icon(Icons.star_rounded, size: 13 * k, color: noel ? noelGold : _red),
            SizedBox(width: 3 * k),
            Text(noel ? 'PartyBroc · Grand Loto de Noël' : 'PartyBroc · Loto', style: Pb.t(11.5 * k, weight: 700, color: ink).copyWith(fontStyle: FontStyle.italic)),
            const Spacer(),
            if (no != null)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8 * k, vertical: 2 * k),
                decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(6 * k)),
                child: Text('N° ${no.toString().padLeft(3, '0')}/$series', style: Pb.t(11.5 * k, weight: 700, color: noel ? noelGoldLight : Colors.white)),
              ),
          ]),
          SizedBox(height: 3 * k),
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(color: red, borderRadius: BorderRadius.only(topLeft: Radius.circular(12), bottomRight: Radius.circular(12), topRight: Radius.circular(2), bottomLeft: Radius.circular(2))),
            child: ClipRRect(
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(10), bottomRight: Radius.circular(10), topRight: Radius.circular(1), bottomLeft: Radius.circular(1)),
              child: Column(children: [
                for (var r = 0; r < 3; r++)
                  Row(children: [
                    for (var c = 0; c < 9; c++) _cell(grid[r][c], cw, ch, r, c, red, tint, noel),
                  ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _cell(int n, double w, double h, int r, int c, Color red, Color tint, bool noel) {
    final border = Border(
      right: c < 8 ? BorderSide(color: red, width: 1.2) : BorderSide.none,
      bottom: r < 2 ? BorderSide(color: red, width: 1.2) : BorderSide.none,
    );
    if (n == 0) return Container(width: w, height: h, decoration: BoxDecoration(color: tint, border: border));
    final marked = marks.contains(n);
    final number = FittedBox(
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Text('$n', style: Pb.t(h * .56, weight: 700, color: _ink, height: 1)),
        ),
      );
    return GestureDetector(
      onTap: onTap == null ? null : () => onTap!(n),
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(color: noel ? const Color(0xFFFFFAF0) : Colors.white, border: border),
        child: Stack(alignment: Alignment.center, children: [
          if (!noel) number,
          // Le jeton posé sur le numéro
          AnimatedScale(
            duration: const Duration(milliseconds: 160),
            scale: marked ? 1 : 0,
            child: Container(
              width: w * .86,
              height: w * .86,
              // Noël : une boule dorée posée sur le numéro (le numéro reste lisible)
              decoration: noel
                  ? BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(center: const Alignment(-.36, -.44), colors: [Colors.white.withValues(alpha: .9), const Color(0xFFF6DD94).withValues(alpha: .8), const Color(0xFFD4A640).withValues(alpha: .7), const Color(0xFF7A5716).withValues(alpha: .75)], stops: const [0, .18, .55, 1]),
                    )
                  : BoxDecoration(
                      shape: BoxShape.circle,
                      color: Pb.pink.withValues(alpha: .62),
                      border: Border.all(color: Pb.pink, width: 2.5),
                    ),
            ),
          ),
          // Noël : le numéro par-dessus la boule dorée
          if (noel) number,
        ]),
      ),
    );
  }
}

String _prizeShout(String? id) => switch (id) { 'ligne' => 'UNE LIGNE !', 'deux' => 'DEUX LIGNES !', 'plein' => 'CARTON PLEIN !', _ => '' };

List<List<int>> _grid(Object? g) => [for (final r in g as List) [for (final n in r as List) (n as num).toInt()]];

// =================================================================== TV

class LotoTv extends StatelessWidget {
  const LotoTv({super.key, required this.room, required this.live});
  final RoomView room;
  final Map<String, dynamic> live;

  @override
  Widget build(BuildContext context) {
    final noel = _isNoel(live);
    final body = LotoTheme(noel: noel, child: Builder(builder: (_) => _body(noel)));
    if (!noel) return body;
    // Noël doré : fond vert sapin étoilé, boules suspendues
    return Stack(children: [
      const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _NoelBackdrop()))),
      Positioned.fill(child: body),
    ]);
  }

  Widget _body(bool noel) {
    final ph = live.phase;
    final paper = live['paper'] == true;
    if (ph == 'podium') return paper ? _paperWinners() : TvPodium(room: room, live: live);
    if (ph == 'intro' && paper) {
      return TvIntro(
        emoji: '🎱',
        title: 'Loto',
        sub: 'Sortez vos cartons et vos jetons !',
        rules: const [
          'La TV tire les boules de 1 à 90 : marquez vos numéros sur vos cartons.',
          'On joue une ligne, puis deux lignes, puis le carton plein.',
          'Vous avez gagné ? Criez-le ! L’hôte arrête le tirage et on vérifie ensemble.',
        ],
        live: live,
      );
    }
    if (ph == 'intro') {
      return TvIntro(
        emoji: '🎱',
        title: 'Loto',
        sub: 'Une ligne, deux lignes, carton plein !',
        rules: [
          'Choisis ${live.i('perPlayer') == 2 ? 'tes 2 cartons' : 'ton carton'} sur ton téléphone, puis la TV tire les boules de 1 à 90.',
          live['auto'] == true
              ? 'Marquage automatique : les numéros se cochent tout seuls.'
              : 'Touche tes numéros pour poser un jeton, puis annonce « Une ligne ! » au bon moment. Faux = 5 s de pénalité.',
          'Une ligne (300), deux lignes (500), carton plein (1000).',
        ],
        live: live,
      );
    }
    if (ph == 'choose') return _choose();
    final drawn = {for (final n in (live['drawn'] as List? ?? const [])) (n as num).toInt()};
    final last = (live['last'] as num?)?.toInt();
    final prize = live['prize'] as Map?;
    final winners = [for (final w in (live['winners'] as List? ?? const [])) w as Map];
    final near = [for (final n in (live['near'] as List? ?? const [])) n as Map];
    final ev = live['event'] as Map?;
    final win = ph == 'win' && ev?['k'] == 'win';

    final rolling = (live['rolling'] as num?)?.toInt();
    final recent = [for (final n in (live['drawn'] as List? ?? const []).reversed.take(5)) (n as num).toInt()];
    final nick = live.s('nick');

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(56, 34, 56, 30),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Le boulier, la boule posée sur son présentoir, le prix en jeu
        SizedBox(
          width: 720,
          child: Column(children: [
            if (noel)
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                const NoelTitle(size: 54),
                const Spacer(),
                Text('Boule ${drawn.length} / 90', style: Pb.t(30, weight: 600, color: noelMuted)),
              ])
            else
              Text('Boule ${drawn.length} / 90', style: Pb.t(34, weight: 600, color: Pb.muted)),
            LotoMachine(drawn: drawn, rolling: rolling, last: last, width: 720, height: noel ? 780 : 760),
            SizedBox(
              height: 60,
              child: Text(rolling != null || nick == null || last == null ? '' : '$last : « $nick »', style: Pb.t(40, weight: 600, color: noel ? noelGoldLight : Pb.yellow)),
            ),
            if (prize != null)
              TvChip(
                text: paper ? 'On joue : ${prize['title']}' : 'On joue : ${prize['title']} (${prize['points']} pts)',
                bg: noel ? const Color(0xFF8E1B3A) : Pb.pink,
                color: noel ? noelGoldLight : Pb.text,
                size: 36,
              ),
          ]),
        ),
        const SizedBox(width: 40),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Le tableau des 90 numéros, en ampoules
              Expanded(
                child: _board(drawn, last, noel: noel),
              ),
              const SizedBox(width: 16),
              // Les dernières boules, la plus récente en haut
              Container(
                width: 124,
                padding: const EdgeInsets.fromLTRB(8, 16, 8, 18),
                decoration: BoxDecoration(color: noel ? noelGreenDark.withValues(alpha: .7) : Pb.bg2.withValues(alpha: .8), borderRadius: BorderRadius.circular(24), border: Border.all(color: noel ? noelGold.withValues(alpha: .6) : Pb.cardHi, width: 2)),
                child: Column(children: [
                  Text('Dernières', style: Pb.t(22, weight: 600, color: noel ? noelMuted : Pb.muted)),
                  const SizedBox(height: 14),
                  for (var i = 0; i < recent.length; i++)
                    Padding(padding: const EdgeInsets.only(bottom: 14), child: LotoBall(n: recent[i], size: i == 0 ? 96 : 70)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            if (ph == 'draw' && live['paused'] != true && live['autoDraw'] == true) TimeBar(endsIn: live.endsIn, duration: live.duration, height: 10),
            const SizedBox(height: 14),
            // Qui s'approche, et les gagnants
            Wrap(spacing: 18, runSpacing: 12, children: [
              for (final w in winners) ...[
                for (final pid in [for (final p in (w['pids'] as List)) p as String])
                  if (room.player(pid) case final p?)
                    _chip(p, '🏆 ${w['title']}', Pb.yellow),
                for (final name in [for (final n in (w['names'] as List? ?? const [])) n as String])
                  _nameChip(name, '🏆 ${w['title']}'),
              ],
              for (final n in near)
                if (room.player(n['pid'] as String) case final p?)
                  _chip(p, n['miss'] == 1 ? 'attend 1 numéro !' : 'en attend 2', n['miss'] == 1 ? Pb.red : Pb.muted),
              if (ev?['k'] == 'wrong')
                if (room.player(ev!['pid'] as String) case final p?) _chip(p, '😅 s’est trompé !', Pb.red),
            ]),
          ]),
        ),
      ]),
    );

    // Toujours le même arbre autour du tableau, pour que le boulier garde ses boules
    // (pause, vérification et gain ne font que l'assombrir et poser un panneau par-dessus)
    final paused = live['paused'] == true;
    final check = !paused && ph == 'check';
    final dim = paused ? .12 : check ? .2 : win ? .25 : 1.0;
    final reveal = !paused && ph == 'draw' && rolling == null && last != null;
    return Stack(children: [
      Positioned.fill(child: Opacity(opacity: dim, child: content)),
      if (reveal) Positioned.fill(child: _Reveal(key: ValueKey('reveal-$last-${drawn.length}'), n: last, nick: nick)),
      // Pause : le tableau en grand, pour vérifier un carton
      if (paused) ...[
        Positioned.fill(child: ColoredBox(color: (noel ? noelGreenDark : Pb.bg).withValues(alpha: .85))),
        Center(child: _pausePanel(drawn, last, noel)),
      ],
      // Cartons papier : quelqu'un a crié, on vérifie avec les numéros sortis
      if (check) ...[
        Positioned.fill(child: ColoredBox(color: (noel ? noelGreenDark : Pb.bg).withValues(alpha: .85))),
        Center(child: _checkPanel(drawn, last, prize, noel)),
      ],
      if (win && !paused) ...[
        Center(child: _winPanel(ev!)),
        const Positioned.fill(child: IgnorePointer(child: Fireworks())),
      ],
    ]);
  }

  // Pause et vérification d'un carton (cartons papier) : le tableau des 90 en grand
  Widget _pausePanel(Set<int> drawn, int? last, bool noel) => _bigBoard(
        drawn,
        last,
        noel: noel,
        head: [
          const Icon(Icons.pause_circle_filled_rounded, size: 130, color: Pb.yellow),
          Text('Pause', style: Pb.t(96, weight: 700)),
          Text('On vérifie !', style: Pb.t(40, weight: 600, color: Pb.yellow)),
        ],
        foot: 'L’hôte reprendra la partie',
      );

  Widget _checkPanel(Set<int> drawn, int? last, Map? prize, bool noel) => live['checked'] is Map ? _checkedCarton(live['checked'] as Map, drawn, prize, noel) : _bigBoard(
        drawn,
        last,
        noel: noel,
        head: [
          Text('📢', style: Pb.t(110)),
          if (prize != null) Text('« ${prize['title']} ! »', textAlign: TextAlign.center, style: Pb.t(60, weight: 700, color: Pb.yellow)),
          Text('On vérifie…', style: Pb.t(44, weight: 600)),
        ],
        foot: 'Compare le carton avec le tableau',
      );

  // Carton imprimé dont l'hôte a tapé le numéro : le carton en grand et le résultat
  Widget _checkedCarton(Map c, Set<int> drawn, Map? prize, bool noel) {
    final ok = c['ok'] == true;
    final miss = [for (final n in (c['missing'] as List? ?? const [])) (n as num).toInt()];
    final ago = (c['ago'] as num?)?.toInt() ?? 0;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(ok ? '✔ C’est gagné !' : '✘ Pas encore !', style: Pb.t(104, weight: 700, color: ok ? Pb.green : Pb.red, height: 1.1)),
      if (prize != null) Text('${prize['title']} · carton N° ${'${c['no']}'.padLeft(3, '0')}', style: Pb.t(42, weight: 600, color: Pb.yellow)),
      const SizedBox(height: 26),
      LotoCarton(key: ValueKey('chk${c['no']}'), grid: _grid(c['grid']), no: (c['no'] as num).toInt(), series: live.i('series'), marks: drawn, width: 1080),
      const SizedBox(height: 30),
      SizedBox(
        height: 110,
        child: ok
            ? Center(child: Text(ago == 0 ? 'Sur la dernière boule !' : 'Gagné depuis $ago boule${ago > 1 ? 's' : ''}', style: Pb.t(44, weight: 600)))
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('Il manque  ', style: Pb.t(48, weight: 600)),
                  for (final n in miss) Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: LotoBall(n: n, size: 100)),
                ]),
              ),
      ),
    ]);
  }

  Widget _bigBoard(Set<int> drawn, int? last, {required List<Widget> head, required String foot, bool noel = false}) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        width: 400,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ...head,
          const SizedBox(height: 40),
          if (last != null) ...[
            Text('Dernière boule', style: Pb.t(30, color: noel ? noelMuted : Pb.muted)),
            const SizedBox(height: 14),
            LotoBall(n: last, size: 170),
            const SizedBox(height: 26),
            // Les boules sorties juste avant (comme sur le téléphone), la plus récente à gauche
            if (drawn.length > 1) ...[
              Text('Avant', style: Pb.t(26, color: noel ? noelMuted : Pb.muted)),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final n in drawn.toList().reversed.skip(1).take(5)) Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: LotoBall(n: n, size: 66)),
              ]),
              const SizedBox(height: 30),
            ],
          ],
          Text('${drawn.length} boule${drawn.length > 1 ? 's' : ''} sortie${drawn.length > 1 ? 's' : ''}', style: Pb.t(40, weight: 700)),
          const SizedBox(height: 8),
          Text(foot, textAlign: TextAlign.center, style: Pb.t(28, color: noel ? noelMuted : Pb.muted)),
        ]),
      ),
      const SizedBox(width: 40),
      SizedBox(width: 1120, child: _board(drawn, last, gap: 12, font: 42, pad: 26, noel: noel)),
    ]);
  }

  Widget _winPanel(Map ev) {
    final pids = [for (final p in (ev['pids'] as List? ?? const [])) p as String];
    final names = [for (final n in (ev['names'] as List? ?? const [])) n as String];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(_prizeShout(ev['prize'] as String?), style: Pb.t(150, weight: 700, color: Pb.yellow)),
      const SizedBox(height: 24),
      Wrap(spacing: 40, children: [
        for (final pid in pids)
          if (room.player(pid) case final p?)
            Column(mainAxisSize: MainAxisSize.min, children: [
              PbAvatar(size: 190, emoji: p.emoji, color: p.color, photoPath: p.photo),
              const SizedBox(height: 12),
              Text(p.name, style: Pb.t(60, weight: 700)),
            ]),
        for (final n in names) Text(n, style: Pb.t(110, weight: 700)),
      ]),
    ]);
  }

  // Cartons papier : la liste des gagnants à la fin
  Widget _paperWinners() {
    final winners = [for (final w in (live['winners'] as List? ?? const [])) w as Map];
    return Stack(children: [
      Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('🏆 Les gagnants', style: Pb.t(96, weight: 700, color: Pb.yellow)),
          const SizedBox(height: 40),
          if (winners.isEmpty) Text('Personne cette fois !', style: Pb.t(54, color: Pb.muted)),
          for (final w in winners)
            Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 520, child: Text('${w['title']}', textAlign: TextAlign.right, style: Pb.t(58, weight: 600, color: Pb.muted))),
                const SizedBox(width: 40),
                Text(
                  [for (final n in (w['names'] as List? ?? const [])) n as String].isEmpty ? '?' : [for (final n in (w['names'] as List)) n as String].join(', '),
                  style: Pb.t(72, weight: 700),
                ),
              ]),
            ),
        ]),
      ),
      const Positioned.fill(child: IgnorePointer(child: Fireworks())),
    ]);
  }

  Widget _nameChip(String name, String text) => Container(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 10),
        decoration: BoxDecoration(color: Pb.card, borderRadius: BorderRadius.circular(40)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('$name ', style: Pb.t(28, weight: 700)),
          Text(text, style: Pb.t(28, weight: 600, color: Pb.yellow)),
        ]),
      );

  // Le choix des cartons : chacun coche les siens sur son téléphone, la TV montre qui est prêt
  Widget _choose() {
    final picked = {for (final p in (live['picked'] as List? ?? const [])) (p as Map)['pid'] as String: p};
    final need = live.i('perPlayer');
    final players = room.players.where((p) => picked.containsKey(p.pid)).toList();
    final ready = players.where((p) => picked[p.pid]?['ready'] == true).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(80, 70, 80, 60),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(need == 2 ? 'Choisissez vos 2 cartons !' : 'Choisissez votre carton !', textAlign: TextAlign.center, style: Pb.t(76, weight: 700)),
        const SizedBox(height: 12),
        Text('Chacun a sa liste de 20 cartons sur son téléphone · $ready / ${players.length} prêts',
            textAlign: TextAlign.center, style: Pb.t(36, color: Pb.muted)),
        const SizedBox(height: 28),
        TimeBar(endsIn: live.endsIn, duration: live.duration, height: 12),
        const Spacer(),
        Wrap(alignment: WrapAlignment.center, spacing: 40, runSpacing: 34, children: [
          for (final p in players)
            Builder(builder: (_) {
              final n = (picked[p.pid]?['n'] as num?)?.toInt() ?? 0;
              final ok = picked[p.pid]?['ready'] == true;
              return Column(mainAxisSize: MainAxisSize.min, children: [
                Stack(clipBehavior: Clip.none, children: [
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 250),
                    opacity: ok ? 1 : .55,
                    child: PbAvatar(size: 150, emoji: p.emoji, color: p.color, photoPath: p.photo),
                  ),
                  Positioned(
                    right: -10,
                    bottom: -8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(color: ok ? Pb.green : Pb.card, borderRadius: BorderRadius.circular(22)),
                      child: ok
                          ? Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.check_rounded, color: Pb.bg, size: 30),
                              Text('Prêt', style: Pb.t(28, weight: 700, color: Pb.bg)),
                            ])
                          : Text('$n/$need', style: Pb.t(28, weight: 700, color: Pb.text)),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                Text(p.name, style: Pb.t(34, weight: 600)),
              ]);
            }),
        ]),
        const Spacer(),
      ]),
    );
  }

  // Le tableau des 90 numéros, en ampoules
  Widget _board(Set<int> drawn, int? last, {double gap = 9, double font = 30, double pad = 20, bool noel = false}) {
    // Un seul dessin pour les 90 cases (avant : 90 widgets avec chacun une ombre floue ;
    // au-delà de ~60 boules la TV n'arrivait plus à suivre et l'écran clignotait)
    final grid = LotoBoardGrid(drawn: drawn, last: last, gap: gap, font: font, noel: noel);
    // Noël : panneau vert sapin, double filet doré
    if (noel) {
      return RepaintBoundary(child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: noelGreenDark,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: noelGold, width: 3),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 30, offset: Offset(0, 12))],
        ),
        child: Container(
          padding: EdgeInsets.all(pad - 5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [noelGreen, noelGreenDark]),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: noelGold.withValues(alpha: .5), width: 1.5),
          ),
          child: grid,
        ),
      ));
    }
    return RepaintBoundary(child: Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A1608), Color(0xFF170C05)]),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFF9B6A16), width: 4),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 30, offset: Offset(0, 12))],
      ),
      child: grid,
    ));
  }

  Widget _chip(PlayerView p, String text, Color c) => Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 20, 6),
        decoration: BoxDecoration(color: Pb.card, borderRadius: BorderRadius.circular(40)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          PbAvatar(size: 46, emoji: p.emoji, color: p.color, photoPath: p.photo),
          const SizedBox(width: 12),
          Text('${p.name} ', style: Pb.t(28, weight: 700)),
          Text(text, style: Pb.t(28, weight: 600, color: c)),
        ]),
      );
}

// =================================================================== téléphone

class LotoPlay extends StatefulWidget {
  const LotoPlay({super.key, required this.room, required this.live, required this.you, required this.myPid, required this.isHost, required this.send});
  final RoomView room;
  final Map<String, dynamic> live;
  final Map<String, dynamic>? you;
  final String? myPid;
  final bool isHost;
  final void Function(Map<String, dynamic>) send;

  @override
  State<LotoPlay> createState() => _LotoPlayState();
}

class _LotoPlayState extends State<LotoPlay> {
  // Blocage après un faux « Quine ! » : compté sur le téléphone
  DateTime _lockedUntil = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void didUpdateWidget(covariant LotoPlay old) {
    super.didUpdateWidget(old);
    final ms = widget.you.yi('lockedFor') ?? 0;
    if (ms > 0) _lockedUntil = DateTime.now().add(Duration(milliseconds: ms));
  }

  void _g(Map<String, dynamic> m) => widget.send({'t': 'game_msg', 'm': m});
  final _winner = TextEditingController();
  final _carton = TextEditingController();

  @override
  void dispose() {
    _winner.dispose();
    _carton.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = widget.live;
    final ph = live.phase;
    final paper = live['paper'] == true;
    final Widget body = paper
        ? _paper()
        : switch (ph) {
      'intro' => PhoneCenter(
          emoji: '🎱',
          title: 'Loto',
          sub: live['auto'] == true
              ? 'Choisis ${live.i('perPlayer') == 2 ? 'tes 2 cartons' : 'ton carton'}, les numéros se cocheront tout seuls.'
              : 'Choisis ${live.i('perPlayer') == 2 ? 'tes 2 cartons' : 'ton carton'}, touche tes numéros quand ils sortent, puis annonce « Une ligne ! »',
        ),
      'choose' => _choose(),
      'podium' => phoneRank(widget.you),
      _ => _game(),
    };
    final paused = live['paused'] == true;
    // Thème Noël : boules et cartons dorés sur le téléphone aussi
    return LotoTheme(
      noel: _isNoel(live),
      child: PhoneGameFrame(
        stepKey: ph == 'podium' || ph == 'intro' || ph == 'choose' ? ph : 'game',
        skipLabel: ph == 'choose' ? 'Lancer sans attendre' : 'Boule suivante',
        hostActions: ph == 'draw' || ph == 'win'
            ? [(label: paused ? 'Reprendre' : 'Pause', icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded, msg: const {'t': 'game_pause'})]
            : const [],
        isHost: widget.isHost, phase: ph, send: widget.send, child: body),
    );
  }

  // Cartons papier : les joueurs suivent la TV ; l'hôte arrête le tirage pour vérifier un gagnant
  Widget _paper() {
    final live = widget.live;
    final ph = live.phase;
    final last = (live['last'] as num?)?.toInt();
    final prize = live['prize'] as Map?;
    if (ph == 'intro') {
      return const PhoneCenter(emoji: '🎱', title: 'Loto', sub: 'On joue avec de vrais cartons : sortez vos jetons, la TV tire les boules.');
    }
    if (ph == 'podium') {
      final winners = [for (final w in (live['winners'] as List? ?? const [])) w as Map];
      return PhoneCenter(
        emoji: '🏆',
        title: 'Les gagnants',
        sub: winners.isEmpty
            ? 'Personne cette fois !'
            : [for (final w in winners) '${w['title']} : ${[for (final n in (w['names'] as List? ?? const [])) n as String].join(', ')}'].join('\n'),
      );
    }
    final recent = [for (final n in (live['drawn'] as List? ?? const []).reversed.skip(1).take(5)) (n as num).toInt()];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 44, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (prize != null) Padding(padding: const EdgeInsets.only(right: 44), child: Text('On joue : ${prize['title']}', style: Pb.t(22, weight: 700, color: Pb.yellow))),
        Text('Boule ${(live['drawn'] as List? ?? const []).length} / 90 · cartons papier', style: Pb.t(15, color: Pb.muted)),
        const Spacer(),
        // L'hôte qui vérifie : la place va au carton
        if (!(widget.isHost && ph == 'check')) ...[
        Center(child: last == null ? const SizedBox(height: 180) : LotoBall(n: last, size: 180)),
        if (live.s('nick') != null) ...[const SizedBox(height: 8), Text('« ${live.s('nick')} »', textAlign: TextAlign.center, style: Pb.t(20, weight: 600, color: Pb.yellow))],
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final n in recent) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: LotoBall(n: n, size: 44))]),
        ],
        if (live['paused'] == true) ...[
          const SizedBox(height: 12),
          Text('Pause', textAlign: TextAlign.center, style: Pb.t(22, weight: 700, color: Pb.yellow)),
        ],
        const Spacer(),
        if (widget.isHost && ph == 'draw' && live['paused'] != true) ...[_drawControls(), const SizedBox(height: 10)],
        if (!widget.isHost)
          Text('Marque tes numéros sur ton carton. Tu as gagné ? Crie-le, l’hôte vérifie !', textAlign: TextAlign.center, style: Pb.t(16, color: Pb.muted))
        else if (ph == 'check') ...[
          ..._cartonCheck(),
          const SizedBox(height: 14),
          // Carton vérifié et pas gagnant : rien à valider
          if ((live['checked'] as Map?)?['ok'] != false) ...[
          TextField(
            controller: _winner,
            maxLength: 24,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Prénom du gagnant (facultatif)', counterText: ''),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 62,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Pb.green, foregroundColor: Pb.bg),
              onPressed: () {
                HapticFeedback.heavyImpact();
                _g({'t': 'loto_verdict', 'ok': true, 'name': _winner.text});
                _winner.clear();
              },
              child: Text('C’est gagné : ${prize?['title'] ?? ''} !', style: Pb.t(21, weight: 700, color: Pb.bg)),
            ),
          ),
          const SizedBox(height: 8),
          ],
          SizedBox(
            height: 54,
            child: OutlinedButton(
              onPressed: () => _g({'t': 'loto_verdict', 'ok': false}),
              child: const Text('Faux, on continue'),
            ),
          ),
        ] else if (ph == 'draw' && live['paused'] != true)
          SizedBox(
            height: 60,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Pb.yellow, foregroundColor: Pb.bg),
              onPressed: () {
                HapticFeedback.heavyImpact();
                _g({'t': 'loto_check'});
              },
              child: FittedBox(fit: BoxFit.scaleDown, child: Text('📢 Quelqu’un a crié ? Vérifier', maxLines: 1, style: Pb.t(22, weight: 700, color: Pb.bg))),
            ),
          ),
        if (ph == 'draw' || ph == 'win') _pauseButton(),
      ]),
    );
  }

  // Hôte : numéro d'un carton imprimé de la série → vérifié tout seul, montré sur la TV
  List<Widget> _cartonCheck() {
    final series = widget.live.i('series');
    final c = widget.live['checked'] as Map?;
    void verify() {
      final no = int.tryParse(_carton.text.trim());
      if (no == null || no < 1 || no > series) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('Tape un numéro de carton entre 1 et $series')));
        return;
      }
      FocusScope.of(context).unfocus();
      HapticFeedback.mediumImpact();
      _g({'t': 'loto_carton', 'no': no});
      _carton.clear();
    }

    final miss = [for (final n in (c?['missing'] as List? ?? const [])) '$n'];
    final ago = (c?['ago'] as num?)?.toInt() ?? 0;
    return [
      if (c == null)
        Text('Carton imprimé de PartyBroc : tape son numéro.\nAutre carton : comparez avec la TV.', textAlign: TextAlign.center, style: Pb.t(16, color: Pb.muted))
      else ...[
        Text(
          c['ok'] == true ? '✔ C’est gagné !' : '✘ Pas encore !',
          textAlign: TextAlign.center,
          style: Pb.t(30, weight: 700, color: c['ok'] == true ? Pb.green : Pb.red),
        ),
        Text(
          c['ok'] == true ? (ago == 0 ? 'Sur la dernière boule' : 'Gagné depuis $ago boule${ago > 1 ? 's' : ''}') : 'Il manque : ${miss.join(', ')}',
          textAlign: TextAlign.center,
          style: Pb.t(17, weight: 600),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (_, box) => Center(
            child: LotoCarton(
              grid: _grid(c['grid']),
              no: (c['no'] as num).toInt(),
              series: series,
              marks: {for (final n in (widget.live['drawn'] as List? ?? const [])) (n as num).toInt()},
              width: box.maxWidth.clamp(200.0, 360.0),
            ),
          ),
        ),
      ],
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: TextField(
            controller: _carton,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
            decoration: InputDecoration(hintText: c == null ? 'N° du carton (ex. 17)' : 'Un autre carton'),
            onSubmitted: (_) => verify(),
          ),
        ),
        const SizedBox(width: 10),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52), backgroundColor: Pb.yellow, foregroundColor: Pb.bg),
          onPressed: verify,
          child: Text('Vérifier', style: Pb.t(18, weight: 700, color: Pb.bg)),
        ),
      ]),
    ];
  }

  Widget _cartons({required bool interactive}) {
    final cards = [for (final c in (widget.you?['cards'] as List? ?? const [])) (no: ((c as Map)['no'] as num).toInt(), grid: _grid(c['grid']))];
    final marks = {for (final n in (widget.you?['marks'] as List? ?? const [])) (n as num).toInt()};
    final auto = widget.live['auto'] == true;
    return LayoutBuilder(builder: (_, box) {
      final w = box.maxWidth.isFinite ? box.maxWidth.clamp(200.0, 420.0) : 358.0;
      return Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (i, g) in cards.indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          LotoCarton(
            grid: g.grid,
            no: g.no,
            series: widget.live.i('series'),
            marks: marks,
            width: w,
            tint: i == 0 ? _green : const Color(0xFF2D7FE0),
            onTap: interactive && !auto
                ? (n) {
                    HapticFeedback.selectionClick();
                    _g({'t': 'loto_mark', 'n': n});
                  }
                : null,
          ),
        ],
      ]);
    });
  }

  // Choisir son ou ses cartons : sa liste de 20 défile de haut en bas, on coche, puis « Commencer »
  Widget _choose() {
    final live = widget.live;
    final pool = [for (final c in (widget.you?['pool'] as List? ?? const [])) (no: ((c as Map)['no'] as num).toInt(), grid: _grid(c['grid']))];
    final need = live.i('perPlayer');
    final mine = [for (final c in (widget.you?['cards'] as List? ?? const [])) ((c as Map)['no'] as num).toInt()];
    final ready = widget.you.yb('ready');
    final enough = mine.length == need;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 44, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(right: 44),
          child: Text(need == 2 ? 'Coche tes 2 cartons' : 'Coche ton carton', style: Pb.t(26, weight: 700, color: Pb.yellow)),
        ),
        Text('${pool.length} cartons rien qu’à toi · ${mine.length}/$need coché${need > 1 ? 's' : ''}', style: Pb.t(15, color: Pb.muted)),
        const SizedBox(height: 8),
        TimeBar(endsIn: live.endsIn, duration: live.duration, height: 5),
        const SizedBox(height: 10),
        Expanded(
          child: Builder(
            builder: (_) => ListView.separated(
              itemCount: pool.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final c = pool[i];
                final on = mine.contains(c.no);
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _g({'t': 'loto_pick', 'no': c.no});
                  },
                  child: Row(children: [
                    // La case à cocher
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: on ? Pb.green : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: on ? Pb.green : _red, width: 3),
                      ),
                      child: on ? const Icon(Icons.check_rounded, color: Pb.bg, size: 24) : null,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (_, b) => AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: on ? Pb.green : Colors.transparent, width: 3),
                          ),
                          child: LotoCarton(grid: c.grid, no: c.no, series: live.i('series'), marks: const {}, width: b.maxWidth - 12),
                        ),
                      ),
                    ),
                  ]),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 64,
          child: ready
              ? OutlinedButton(
                  onPressed: null,
                  child: Text('Prêt ! On attend les autres…', style: Pb.t(20, weight: 700, color: Pb.green)),
                )
              : FilledButton(
                  onPressed: enough
                      ? () {
                          HapticFeedback.mediumImpact();
                          _g({'t': 'loto_ready'});
                        }
                      : null,
                  child: Text(enough ? 'Commencer' : 'Coche encore ${need - mine.length} carton${need - mine.length > 1 ? 's' : ''}', style: Pb.t(22, weight: 700)),
                ),
        ),
      ]),
    );
  }

  Widget _game() {
    final live = widget.live;
    final last = (live['last'] as num?)?.toInt();
    final prize = live['prize'] as Map?;
    final auto = live['auto'] == true;
    final ev = live['event'] as Map?;
    final win = live.phase == 'win' && ev?['k'] == 'win';
    final winners = win ? [for (final p in (ev!['pids'] as List? ?? const [])) p as String] : const <String>[];
    final iWon = winners.contains(widget.myPid);
    final recent = [for (final n in (live['drawn'] as List? ?? const []).reversed.skip(1).take(4)) (n as num).toInt()];

    final page = Padding(
      padding: const EdgeInsets.fromLTRB(14, 44, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (last != null) LotoBall(n: last, size: 84) else const SizedBox(width: 84, height: 84),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (live.s('nick') != null) Text('« ${live.s('nick')} »', style: Pb.t(16, weight: 600, color: Pb.yellow)),
              if (prize != null) Text('On joue : ${prize['title']}', style: Pb.t(20, weight: 700)),
              const SizedBox(height: 6),
              Row(children: [for (final n in recent) Padding(padding: const EdgeInsets.only(right: 6), child: LotoBall(n: n, size: 34))]),
            ]),
          ),
        ]),
        if (live['paused'] == true)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Pb.yellow, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.pause_rounded, color: Pb.bg),
              const SizedBox(width: 6),
              Text('Pause', style: Pb.t(18, weight: 700, color: Pb.bg)),
            ]),
          )
        else if (live.phase == 'draw' && live['autoDraw'] == true) ...[const SizedBox(height: 8), TimeBar(endsIn: live.endsIn, duration: live.duration, height: 5)],
        const SizedBox(height: 12),
        if (win)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Pb.yellow, borderRadius: BorderRadius.circular(16)),
            child: Text(
              iWon ? '${_prizeShout(ev!['prize'] as String?)} Bravo !' : '${_prizeShout(ev!['prize'] as String?)} pour ${[for (final p in winners) widget.room.player(p)?.name ?? '?'].join(', ')}',
              textAlign: TextAlign.center,
              style: Pb.t(20, weight: 700, color: Pb.bg),
            ),
          ),
        Expanded(child: SingleChildScrollView(child: _cartons(interactive: true))),
        const SizedBox(height: 10),
        if (!auto && prize != null) _claimButton(prize['id'] as String?),
        if (auto) Text('Marquage automatique', textAlign: TextAlign.center, style: Pb.t(15, color: Pb.muted)),
        _drawControls(compact: true),
        _pauseButton(),
      ]),
    );
    if (!iWon) return page;
    return Stack(children: [page, const Positioned.fill(child: IgnorePointer(child: Fireworks(seconds: 4)))]);
  }

  // Hôte : « Tirer une boule » à la main, ou tirage automatique avec le temps entre deux boules
  Widget _drawControls({bool compact = false}) {
    final live = widget.live;
    if (!widget.isHost || live.phase != 'draw' || live['paused'] == true) return const SizedBox.shrink();
    final auto = live['autoDraw'] == true;
    final waiting = live['waiting'] == true;
    final secs = live.i('autoS');
    final choices = [for (final c in (live['autoChoices'] as List? ?? const [4, 6, 9, 12, 15, 20])) (c as num).toInt()];
    return Padding(
      padding: EdgeInsets.only(top: compact ? 8 : 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: compact ? 52 : 68,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Pb.green, foregroundColor: Pb.bg, disabledBackgroundColor: Pb.card, disabledForegroundColor: Pb.muted),
            onPressed: !auto && waiting
                ? () {
                    HapticFeedback.heavyImpact();
                    _g({'t': 'loto_draw'});
                  }
                : null,
            child: Text(
              auto ? 'Tirage automatique toutes les $secs s' : waiting ? '🎱 Tirer une boule' : 'La boule sort…',
              style: Pb.t(compact ? 19 : 23, weight: 700, color: !auto && waiting ? Pb.bg : Pb.muted),
            ),
          ),
          ),
          const SizedBox(width: 8),
          // « Je répète » : la TV redit la dernière boule
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Pb.text,
              side: BorderSide(color: Pb.text.withValues(alpha: .35), width: 1.5),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              // Le thème donne aux boutons une largeur minimale infinie (Size.fromHeight) : dans
              // une rangée, le bouton ne s'affichait pas, et « Tirer une boule » non plus
              minimumSize: const Size(64, 0),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(compact ? 26 : 34)),
            ),
            onPressed: (live['drawn'] as List? ?? const []).isEmpty
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    _g({'t': 'loto_repeat'});
                  },
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.replay_rounded, size: compact ? 20 : 24),
              Text('Je répète', style: Pb.t(compact ? 12 : 14, weight: 700)),
            ]),
          ),
          ]),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Text('Auto', style: Pb.t(17, weight: 700)),
          Switch(
            value: auto,
            activeThumbColor: Pb.green,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              _g({'t': 'loto_auto', 'on': v, 's': secs});
            },
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final c in choices)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('$c s', style: Pb.t(15, weight: 700, color: c == secs ? Pb.bg : Pb.text)),
                      selected: c == secs,
                      showCheckmark: false,
                      backgroundColor: Pb.card,
                      selectedColor: Pb.green,
                      side: BorderSide.none,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        _g({'t': 'loto_auto', 'on': auto, 's': c});
                      },
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }

  // Bouton Pause / Reprendre de l'hôte, bien visible pendant le tirage (aussi dans le menu « ⋯ »)
  Widget _pauseButton() {
    final live = widget.live;
    if (!widget.isHost || (live.phase != 'draw' && live.phase != 'win')) return const SizedBox.shrink();
    final paused = live['paused'] == true;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        height: 48,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: paused ? Pb.bg : Pb.yellow,
            backgroundColor: paused ? Pb.yellow : null,
            side: const BorderSide(color: Pb.yellow, width: 2),
          ),
          onPressed: () {
            HapticFeedback.selectionClick();
            _g({'t': 'game_pause'});
          },
          icon: Icon(paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
          label: Text(paused ? 'Reprendre le tirage' : 'Pause', style: Pb.t(18, weight: 700, color: paused ? Pb.bg : Pb.yellow)),
        ),
      ),
    );
  }

  Widget _claimButton(String? prizeId) {
    final left = _lockedUntil.difference(DateTime.now());
    if (left > Duration.zero) {
      // Se réaffiche tout seul à la fin du blocage
      Future.delayed(left, () {
        if (mounted) setState(() {});
      });
      return SizedBox(
        height: 70,
        child: FilledButton(onPressed: null, child: Text('Faux ! Attends ${left.inSeconds + 1} s', style: Pb.t(22, weight: 700))),
      );
    }
    return SizedBox(
      height: 70,
      child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: Pb.yellow, foregroundColor: Pb.bg),
        onPressed: () {
          HapticFeedback.heavyImpact();
          _g({'t': 'loto_claim'});
        },
        child: Text(_prizeShout(prizeId), style: Pb.t(28, weight: 700, color: Pb.bg)),
      ),
    );
  }
}

/// La boule qui vient d'être dévoilée : elle part du présentoir du boulier, grossit au milieu
/// de l'écran avec son surnom, puis s'efface (avant la boule suivante, même en vitesse rapide)
class _Reveal extends StatefulWidget {
  const _Reveal({super.key, required this.n, this.nick});
  final int n;
  final String? nick;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2300))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final t = _c.value;
          if (t >= 1) return const SizedBox.shrink();
          final pop = Curves.easeOutBack.transform((t / .25).clamp(0.0, 1.0));
          final fade = t < .8 ? 1.0 : 1 - (t - .8) / .2;
          // Le présentoir est en bas à droite du boulier : la boule part de là
          const from = Offset(-330, 250);
          return Stack(children: [
            Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: .55 * fade * (t / .15).clamp(0.0, 1.0)))),
            Center(
              child: Opacity(
                opacity: fade,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Transform.translate(
                    offset: from * (1 - pop),
                    child: Transform.scale(scale: .12 + .88 * pop, child: LotoBall(n: widget.n, size: 400)),
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    height: 80,
                    child: Opacity(
                      opacity: ((t - .2) / .15).clamp(0.0, 1.0),
                      child: Text(widget.nick == null ? '' : '« ${widget.nick} »', style: Pb.t(64, weight: 700, color: Pb.yellow)),
                    ),
                  ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// Titre doré du thème Noël (Playfair Display italique, dégradé or)
class NoelTitle extends StatelessWidget {
  const NoelTitle({super.key, this.text = 'Grand Loto de Noël', this.size = 60});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF1C4), noelGold, Color(0xFF9C7426)],
          stops: [0, .6, 1],
        ).createShader(r),
        child: Text(text, style: TextStyle(fontFamily: 'Playfair', fontStyle: FontStyle.italic, fontWeight: FontWeight.w700, fontSize: size, height: 1.15, color: Colors.white)),
      );
}

/// Fond du thème Noël sur la TV : vert sapin et étoiles dorées. Dessiné une fois (pas d'animation : les petites Android TV n'aiment pas ça).
class _NoelBackdrop extends CustomPainter {
  const _NoelBackdrop();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const RadialGradient(center: Alignment(-.2, -.3), radius: 1.1, colors: [Color(0xFF14503B), Color(0xFF0A2C20), Color(0xFF04140E)], stops: [0, .6, 1])
            .createShader(r),
    );
    // Étoiles à 4 branches, toujours au même endroit
    final rnd = math.Random(19);
    final gold = Paint()..color = noelGoldLight;
    for (var i = 0; i < 46; i++) {
      final c = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      final s = 4 + rnd.nextDouble() * 8;
      gold.color = noelGoldLight.withValues(alpha: .35 + rnd.nextDouble() * .55);
      final t = s * .18;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - s)
          ..lineTo(c.dx + t, c.dy - t)
          ..lineTo(c.dx + s, c.dy)
          ..lineTo(c.dx + t, c.dy + t)
          ..lineTo(c.dx, c.dy + s)
          ..lineTo(c.dx - t, c.dy + t)
          ..lineTo(c.dx - s, c.dy)
          ..lineTo(c.dx - t, c.dy - t)
          ..close(),
        gold,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NoelBackdrop old) => false;
}

/// Tableau des 90 numéros dessiné d'un coup : trous (numéro en creux) et boules sorties.
/// Les boules viennent d'une image préparée une fois (ombre comprise), posées par un seul
/// `drawAtlas` ; la dernière sortie grossit en arrivant et brille.
class LotoBoardGrid extends StatefulWidget {
  const LotoBoardGrid({super.key, required this.drawn, required this.last, this.gap = 9, this.font = 30, this.noel = false});
  final Set<int> drawn;
  final int? last;
  final double gap, font;
  final bool noel;

  @override
  State<LotoBoardGrid> createState() => _LotoBoardGridState();
}

class _LotoBoardGridState extends State<LotoBoardGrid> with SingleTickerProviderStateMixin {
  // Une image de 90 boules par thème, partagée par tous les tableaux
  static final _atlases = <bool, Future<ui.Image>>{};
  static const _cell = 160.0, _ball = 128.0;

  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 450), value: 1);
  ui.Image? _atlas;
  List<TextPainter> _labels = const [];
  (double, bool)? _labelsFor;

  @override
  void initState() {
    super.initState();
    _loadAtlas();
  }

  @override
  void didUpdateWidget(LotoBoardGrid old) {
    super.didUpdateWidget(old);
    if (old.noel != widget.noel) _loadAtlas();
    if (widget.last != null && widget.last != old.last && widget.drawn.contains(widget.last)) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    for (final t in _labels) {
      t.dispose();
    }
    super.dispose();
  }

  void _loadAtlas() {
    final noel = widget.noel;
    _atlases.putIfAbsent(noel, () => _makeAtlas(noel)).then((img) {
      if (mounted && widget.noel == noel) setState(() => _atlas = img);
    });
  }

  static Future<ui.Image> _makeAtlas(bool noel) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    const r = _ball / 2;
    for (var n = 1; n <= 90; n++) {
      final o = Offset((n - 1) % 10 * _cell + _cell / 2, (n - 1) ~/ 10 * _cell + _cell / 2);
      final col = lotoBallColor(n, noel: noel);
      // ombre floue dessinée une seule fois ici
      c.drawCircle(o + const Offset(0, r * .12), r, Paint()
        ..color = Colors.black.withValues(alpha: .45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, r * .12));
      c.drawCircle(o, r, Paint()..shader = lotoBallGradient(col, noel: noel).createShader(Rect.fromCircle(center: o, radius: r)));
      c.drawCircle(o, r * .58, Paint()..color = noel ? const Color(0xFFFFFAF0) : Colors.white);
      final t = TextPainter(
        text: TextSpan(text: '$n', style: Pb.t(_ball * .3, weight: 700, color: noel ? const Color(0xFF1D2A22) : _ink, height: 1)),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(c, o - Offset(t.width / 2, t.height / 2));
      t.dispose();
    }
    return rec.endRecording().toImage((_cell * 10).toInt(), (_cell * 9).toInt());
  }

  // Numéros en creux des cases vides (mis en page une fois par taille)
  List<TextPainter> _labelsOf(double font) {
    if (_labelsFor == (font, widget.noel)) return _labels;
    for (final t in _labels) {
      t.dispose();
    }
    final noel = widget.noel;
    _labelsFor = (font, noel);
    return _labels = [
      for (var n = 1; n <= 90; n++)
        TextPainter(
          text: TextSpan(text: '$n', style: Pb.t(font * (noel ? .92 : 1), weight: noel ? 600 : 700, color: noel ? const Color(0xFF9FB8A8) : const Color(0xFF6E5A43))),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final d = (box.maxWidth - widget.gap * 9) / 10;
        final h = d * 9 + widget.gap * 8;
        return SizedBox(
          width: box.maxWidth,
          height: h,
          child: CustomPaint(
            painter: _BoardPainter(
              drawn: widget.drawn,
              last: widget.last,
              d: d,
              gap: widget.gap,
              noel: widget.noel,
              atlas: _atlas,
              labels: _labelsOf(widget.font),
              pop: _pop,
            ),
          ),
        );
      });
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({required this.drawn, required this.last, required this.d, required this.gap, required this.noel, required this.atlas, required this.labels, required this.pop})
      : super(repaint: pop);
  final Set<int> drawn;
  final int? last;
  final double d, gap;
  final bool noel;
  final ui.Image? atlas;
  final List<TextPainter> labels;
  final Animation<double> pop;

  Offset _center(int n) => Offset((n - 1) % 10 * (d + gap) + d / 2, (n - 1) ~/ 10 * (d + gap) + d / 2);

  @override
  void paint(Canvas canvas, Size size) {
    final r = d / 2;
    // Trous des numéros pas encore sortis
    final hole = Paint();
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = noel ? noelGold.withValues(alpha: .45) : const Color(0xFF3A2814);
    for (var n = 1; n <= 90; n++) {
      if (drawn.contains(n)) continue;
      final o = _center(n);
      if (!noel) {
        hole.shader = const RadialGradient(center: Alignment(.2, .35), colors: [Color(0xFF2A1C10), Color(0xFF120A04)]).createShader(Rect.fromCircle(center: o, radius: r));
        canvas.drawCircle(o, r, hole);
      }
      canvas.drawCircle(o, r - .75, rim);
      final t = labels[n - 1];
      t.paint(canvas, o - Offset(t.width / 2, t.height / 2));
    }
    // Lueur derrière la dernière boule (dégradé, pas de flou)
    final l = last;
    final popV = Curves.easeOutBack.transform(pop.value.clamp(0.0, 1.0));
    if (l != null && drawn.contains(l)) {
      final o = _center(l);
      final glow = noel ? noelGoldLight : Colors.white;
      canvas.drawCircle(o, r * 1.45 * popV, Paint()..shader = RadialGradient(colors: [glow.withValues(alpha: .85), glow.withValues(alpha: .35), glow.withValues(alpha: 0)], stops: const [.55, .75, 1]).createShader(Rect.fromCircle(center: o, radius: r * 1.45)));
    }
    // Boules sorties
    final img = atlas;
    if (img == null) {
      for (final n in drawn) {
        final o = _center(n);
        final s = n == l ? popV : 1.0;
        canvas.drawCircle(o, r * s, Paint()..shader = lotoBallGradient(lotoBallColor(n, noel: noel), noel: noel).createShader(Rect.fromCircle(center: o, radius: r)));
      }
      return;
    }
    const cell = _LotoBoardGridState._cell, ball = _LotoBoardGridState._ball;
    final xf = <RSTransform>[], src = <Rect>[];
    for (final n in drawn) {
      if (n < 1 || n > 90) continue;
      final o = _center(n);
      final sc = d / ball * (n == l ? popV : 1.0);
      if (sc <= 0) continue;
      src.add(Rect.fromLTWH((n - 1) % 10 * cell, (n - 1) ~/ 10 * cell, cell, cell));
      xf.add(RSTransform.fromComponents(rotation: 0, scale: sc, anchorX: cell / 2, anchorY: cell / 2, translateX: o.dx, translateY: o.dy));
    }
    canvas.drawAtlas(img, xf, src, null, null, null, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_BoardPainter old) =>
      old.atlas != atlas || old.last != last || old.d != d || old.noel != noel || old.labels != labels || old.drawn.length != drawn.length || !old.drawn.containsAll(drawn);
}
