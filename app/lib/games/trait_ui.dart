import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/countdown.dart';
import 'common_ui.dart';

/// Une figure : points dans un carré 0-100, traits = paires de points
class TrtFigure {
  TrtFigure(Map<String, dynamic> live)
      : pts = [for (final p in live['p'] as List? ?? const []) Offset((p[0] as num).toDouble(), (p[1] as num).toDouble())],
        edges = [for (final e in live['e'] as List? ?? const []) ((e[0] as num).toInt(), (e[1] as num).toInt())];
  final List<Offset> pts;
  final List<(int, int)> edges;

  static int key(int a, int b) => a < b ? a * 100 + b : b * 100 + a;
  static Set<int> used(List<int> path) => {for (var i = 1; i < path.length; i++) key(path[i - 1], path[i])};
  late final Set<int> all = {for (final (a, b) in edges) key(a, b)};
}

/// Style néon : traits éteints en violet, tracé en rose, bout du tracé en jaune.
/// [shown] : nombre de traits dessinés (à virgule : le dernier est en cours, pour la solution animée).
class TrtPainter extends CustomPainter {
  TrtPainter(this.fig, this.path, {this.finger, this.shown, this.tip = true});
  final TrtFigure fig;
  final List<int> path;
  final Offset? finger;
  final double? shown;
  final bool tip;

  static const _off = Color(0xFF4A3C80), _dot = Color(0xFF8F7FC9);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 100;
    Offset at(int i) => fig.pts[i] * k;
    Paint pen(Color c, double w) => Paint()
      ..color = c
      ..strokeWidth = w * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final off = pen(_off, 2.2);
    for (final (a, b) in fig.edges) {
      canvas.drawLine(at(a), at(b), off);
    }
    final n = (shown ?? path.length - 1.0).clamp(0.0, math.max(0, path.length - 1)).toDouble();
    final done = <int>{if (path.isNotEmpty) path.first};
    var end = path.isEmpty ? null : at(path.first);
    if (n > 0) {
      final line = Path()..moveTo(end!.dx, end.dy);
      for (var i = 1; i < path.length && i - 1 < n; i++) {
        final t = math.min(1.0, n - (i - 1));
        end = Offset.lerp(at(path[i - 1]), at(path[i]), t)!;
        line.lineTo(end.dx, end.dy);
        if (t >= 1) done.add(path[i]);
      }
      // Lueur : un trait large transparent (pas de flou, trop lourd pour la TV)
      canvas.drawPath(line, pen(Pb.pink.withValues(alpha: .22), 8));
      canvas.drawPath(line, pen(Pb.pink, 3.6));
    }
    if (finger != null && end != null) canvas.drawLine(end, finger! * k, pen(Pb.yellow.withValues(alpha: .55), 1.8));
    for (var i = 0; i < fig.pts.length; i++) {
      canvas.drawCircle(at(i), 3.4 * k, Paint()..color = done.contains(i) ? Pb.pink : _dot);
    }
    if (tip && end != null) canvas.drawCircle(end, 4.6 * k, Paint()..color = Pb.yellow);
  }

  @override
  bool shouldRepaint(TrtPainter old) => true;
}

class _Board extends StatelessWidget {
  const _Board({required this.child, this.radius = 24});
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: const Color(0xFF0F0A1F), borderRadius: BorderRadius.circular(radius)),
        child: RepaintBoundary(child: child),
      );
}

String _sec(num ms) => '${(ms / 1000).toStringAsFixed(1).replaceAll('.', ',')} s';

// =================================================================== TV

class TrtTv extends StatelessWidget {
  const TrtTv({super.key, required this.room, required this.live});
  final RoomView room;
  final Map<String, dynamic> live;

  @override
  Widget build(BuildContext context) {
    final ph = live.phase;
    final Widget body = switch (ph) {
      'intro' => TvIntro(
          emoji: '✍️',
          title: 'D’un seul trait',
          sub: '${live.i('count')} figures · 60 secondes chacune',
          rules: const ['Retrace la figure avec ton doigt, sans jamais repasser sur un trait.', 'Le plus rapide marque le plus de points !'],
          live: live),
      'ask' || 'reveal' => _round(),
      'podium' => TvPodium(room: room, live: live),
      _ => const SizedBox.shrink(),
    };
    return TvSwitcher(stepKey: '${ph == 'reveal' ? 'ask' : ph}-${live.i('index')}', child: body);
  }

  Widget _round() {
    final reveal = live.phase == 'reveal';
    final fig = TrtFigure(live);
    final sol = [for (final x in live['solution'] as List? ?? const []) (x as num).toInt()];
    return TvPictureLayout(
      sideWidth: 760,
      picture: (size) => SizedBox.fromSize(
        size: size,
        child: _Board(
          radius: 44,
          child: reveal && sol.length > 1
              // La solution se dessine trait par trait, puis reste affichée
              ? TweenAnimationBuilder<double>(
                  key: ValueKey('sol-${live.i('index')}'),
                  tween: Tween(begin: 0, end: sol.length - 1.0),
                  duration: Duration(milliseconds: 350 * (sol.length - 1)),
                  builder: (_, v, _) => CustomPaint(painter: TrtPainter(fig, sol, shown: v, tip: v < sol.length - 1)),
                )
              : CustomPaint(painter: TrtPainter(fig, const [])),
        ),
      ),
      side: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: 104, child: TvHeader(label: 'Figure', index: live.i('index'), count: live.i('count'), live: reveal ? null : live)),
        const SizedBox(height: 16),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(reveal ? 'La solution' : live.s('name') ?? '', style: Pb.t(68, weight: 700, color: Pb.yellow, height: 1.1)),
        ),
        Text('${fig.edges.length} traits, une seule fois chacun', style: Pb.t(32, color: Pb.muted)),
        const SizedBox(height: 28),
        Expanded(child: _players(fig, reveal)),
      ]),
    );
  }

  Widget _players(TrtFigure fig, bool reveal) {
    final prog = live['prog'] as Map? ?? const {};
    final done = {for (final d in live.maps('done')) d['pid'] as String: d['ms'] as num};
    final gains = {for (final r in live.ranking) r.pid: r.gain};
    double part(PlayerView p) => fig.edges.isEmpty ? 0 : ((prog[p.pid] as num?) ?? 0) / fig.edges.length;
    final players = room.players.where((p) => p.connected || done.containsKey(p.pid)).toList();
    // Pendant la figure : chacun garde sa ligne. À la révélation : du plus de points au moins.
    if (reveal) players.sort((a, b) => (gains[b.pid] ?? 0) - (gains[a.pid] ?? 0));
    // Toute la largeur, jusqu'à 15 joueurs : c'est la hauteur des lignes qui s'adapte
    return LayoutBuilder(builder: (_, box) {
      final h = math.min(84.0, box.maxHeight / math.max(1, players.length)), t = h * .46;
      return Column(children: [
        for (final p in players)
          SizedBox(
            key: ValueKey(p.pid),
            height: h,
            child: Row(children: [
              PbAvatar(size: h * .82, emoji: p.emoji, color: p.color, photoPath: p.photo),
              const SizedBox(width: 16),
              SizedBox(width: 230, child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Pb.t(t, weight: 600, height: 1.1))),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  height: h * .32,
                  alignment: Alignment.centerLeft,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(color: Pb.card, borderRadius: BorderRadius.circular(20)),
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 250),
                    widthFactor: part(p).clamp(0, 1).toDouble(),
                    heightFactor: 1,
                    child: DecoratedBox(decoration: BoxDecoration(color: done.containsKey(p.pid) ? Pb.green : Pb.playerColor(p.color), borderRadius: BorderRadius.circular(20))),
                  ),
                ),
              ),
              SizedBox(
                width: 150,
                child: Text(
                  reveal ? '+${Pb.pts(gains[p.pid] ?? 0)}' : done[p.pid] != null ? _sec(done[p.pid]!) : '${(part(p) * 100).round()} %',
                  textAlign: TextAlign.right,
                  style: Pb.t(t, weight: 700, height: 1.1, color: done.containsKey(p.pid) ? Pb.green : Pb.text),
                ),
              ),
            ]),
          ),
      ]);
    });
  }
}

// =================================================================== téléphone

class TrtPlay extends StatelessWidget {
  const TrtPlay({super.key, required this.room, required this.live, required this.you, required this.isHost, required this.send});
  final RoomView room;
  final Map<String, dynamic> live;
  final Map<String, dynamic>? you;
  final bool isHost;
  final void Function(Map<String, dynamic>) send;

  @override
  Widget build(BuildContext context) {
    final ph = live.phase;
    final Widget body = switch (ph) {
      'intro' => const PhoneCenter(emoji: '✍️', title: 'D’un seul trait', sub: 'Pose ton doigt sur un point et retrace toute la figure, sans repasser deux fois sur le même trait.'),
      'ask' => _TrtPad(key: ValueKey('trt-${live.i('index')}'), live: live, you: you, send: send),
      'reveal' => _reveal(),
      'podium' => phoneRank(you),
      _ => const SizedBox.shrink(),
    };
    return PhoneGameFrame(stepKey: '$ph-${live.i('index')}', isHost: isHost, phase: ph, send: send, child: body);
  }

  Widget _reveal() {
    final g = you.yi('gain') ?? 0;
    final done = you?['answer'] != null;
    return PhoneCenter(
      emoji: done ? '🎉' : '⏰',
      title: done ? 'Bien joué !' : 'Temps écoulé',
      color: done ? Pb.green : Pb.text,
      extra: g > 0 ? Text('+${Pb.pts(g)}', style: Pb.t(50, weight: 700, color: done ? Pb.green : Pb.yellow)) : null,
      sub: '${done ? '' : 'La solution est sur la TV.\n'}${Pb.pts(you.yi('score') ?? 0)} points au total',
    );
  }
}

class _TrtPad extends StatefulWidget {
  const _TrtPad({super.key, required this.live, required this.you, required this.send});
  final Map<String, dynamic> live;
  final Map<String, dynamic>? you;
  final void Function(Map<String, dynamic>) send;
  @override
  State<_TrtPad> createState() => _TrtPadState();
}

class _TrtPadState extends State<_TrtPad> {
  late final TrtFigure _fig = TrtFigure(widget.live);
  // Page rechargée en cours de figure : on retrouve son tracé
  late List<int> _path = [for (final x in widget.you?['path'] as List? ?? const []) (x as num).toInt()];
  Offset? _finger;
  double _side = 1;
  DateTime _sent = DateTime(2000);

  bool get _done => _path.length == _fig.edges.length + 1;
  bool get _stuck {
    if (_path.isEmpty || _done) return false;
    final u = TrtFigure.used(_path), c = _path.last;
    return !_fig.edges.any((e) => (e.$1 == c || e.$2 == c) && !u.contains(TrtFigure.key(e.$1, e.$2)));
  }

  @override
  void didUpdateWidget(_TrtPad old) {
    super.didUpdateWidget(old);
    // Figure finie mais pas reçue (coupure du réseau) : on la renvoie
    if (_done && widget.you?['answer'] == null && DateTime.now().difference(_sent).inMilliseconds > 1500) _push();
  }

  void _push() {
    _sent = DateTime.now();
    widget.send({'t': 'game_msg', 'm': {'t': 'trt_path', 'r': widget.live.i('index'), 'path': _path}});
  }

  void _set(List<int> p) {
    setState(() => _path = p);
    _push();
  }

  // Le doigt passe en [q] (0-100) : s'il touche un point relié par un trait libre, on avance ;
  // s'il revient sur le point d'avant, on efface le dernier trait.
  bool _step(Offset q) {
    if (_done) return false;
    var k = -1;
    var best = 9.5;
    for (final (i, p) in _fig.pts.indexed) {
      final d = (p - q).distance;
      if (d < best) { best = d; k = i; }
    }
    if (k < 0) return false;
    if (_path.isEmpty) { _path = [k]; return true; }
    if (k == _path.last) return false;
    if (_path.length > 1 && _path[_path.length - 2] == k) { _path = _path.sublist(0, _path.length - 1); return true; }
    final e = TrtFigure.key(_path.last, k);
    if (!_fig.all.contains(e) || TrtFigure.used(_path).contains(e)) return false;
    _path = [..._path, k];
    return true;
  }

  void _start(Offset local) {
    if (_done) return;
    final q = local * (100 / _side);
    // Un seul point choisi et rien de tracé : on peut encore partir d'ailleurs
    if (_path.length == 1 && (_fig.pts[_path.first] - q).distance > 12) _path = [];
    final moved = _step(q);
    setState(() => _finger = q);
    if (moved) _after();
  }

  void _move(Offset local) {
    final a = _finger;
    if (a == null) return;
    final q = local * (100 / _side);
    // Doigt rapide : on regarde aussi les endroits entre deux positions
    final n = math.max(1, ((q - a).distance / 4).ceil());
    var moved = false;
    for (var i = 1; i <= n; i++) {
      moved = _step(Offset.lerp(a, q, i / n)!) || moved;
    }
    setState(() => _finger = _done ? null : q);
    if (moved) _after();
  }

  void _after() {
    _push();
    if (_done) Feedback.forTap(context);
  }

  void _end() => setState(() => _finger = null);

  @override
  Widget build(BuildContext context) {
    final n = math.max(0, _path.length - 1);
    final can = _path.isNotEmpty && !_done;
    final (String text, Color color) = _done
        ? ('🎉 Bravo ! Regarde la TV', Pb.green)
        : _stuck
            ? ('Bloqué ! Reviens en arrière ou recommence', Pb.red)
            : _path.isEmpty
                ? ('Pose ton doigt sur un point et trace', Pb.text)
                : ('Continue sans repasser sur un trait', Pb.muted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 46, 16, 14),
      child: Column(children: [
        TimeBar(endsIn: widget.live.endsIn, duration: widget.live.duration, height: 8),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(widget.live.s('name') ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: Pb.t(24, weight: 700))),
          Text('$n / ${_fig.edges.length} traits', style: Pb.t(18, color: Pb.muted)),
        ]),
        const SizedBox(height: 10),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(builder: (_, c) {
                _side = c.maxWidth;
                return RawGestureDetector(
                  gestures: {
                    _EagerPan: GestureRecognizerFactoryWithHandlers<_EagerPan>(
                      () => _EagerPan(),
                      (r) => r
                        ..dragStartBehavior = DragStartBehavior.down
                        ..onStart = ((d) => _start(d.localPosition))
                        ..onUpdate = ((d) => _move(d.localPosition))
                        ..onEnd = ((_) => _end())
                        ..onCancel = _end,
                    ),
                  },
                  child: _Board(child: CustomPaint(painter: TrtPainter(_fig, _path, finger: _finger), size: Size.infinite)),
                );
              }),
            ),
          ),
        ),
        SizedBox(height: 56, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: Pb.t(19, weight: 600, color: color))))),
        Row(children: [
          Expanded(child: _button(Icons.undo_rounded, 'Annuler', can ? () => _set(_path.length <= 2 ? [] : _path.sublist(0, _path.length - 1)) : null)),
          const SizedBox(width: 10),
          Expanded(child: _button(Icons.replay_rounded, 'Recommencer', can ? () => _set([]) : null)),
        ]),
      ]),
    );
  }

  Widget _button(IconData icon, String text, VoidCallback? onTap) => FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 54),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          backgroundColor: Pb.cardHi,
          foregroundColor: Pb.text,
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 22),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: Pb.t(18, weight: 600, color: onTap == null ? Pb.muted.withValues(alpha: .5) : Pb.text))),
      );
}

// Glisser qui gagne dès l'appui contre le défilement de la page (comme au Dessin)
class _EagerPan extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolvePointer(event.pointer, GestureDisposition.accepted);
  }
}
