import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../theme.dart';
import 'loto_machine.dart';
import 'loto_ui.dart' show lotoBallColor;

/// Le boulier du Loto sur la TV, en vraie 3D calculée à l'avance (tools/boulier3d) :
/// - `assets/loto/boulier_repos.mp4` en boucle (boules au repos) ;
/// - `assets/loto/boulier_tirage.mp4` au début de chaque tirage (`rolling`), en fondu par-dessus :
///   mélange 1,1 s, une boule disparaît, les autres retombent (4 s) ;
/// - la boule tirée, avec son numéro, est dessinée par-dessus la vidéo : elle descend au trou,
///   suit le tube et reste sur le présentoir (positions dans `assets/loto/boulier.json`).
/// La puce vidéo de la TV fait le travail : fluide même sur une petite Android TV.
/// Si les vidéos ne se lancent pas (navigateur, erreur), on garde le boulier 2D.
class LotoMachine extends StatefulWidget {
  const LotoMachine({super.key, required this.drawn, required this.rolling, required this.last, this.width = 720, this.height = 760});
  final Set<int> drawn;
  final int? rolling;
  final int? last;
  final double width, height;

  @override
  State<LotoMachine> createState() => _LotoMachineState();
}

const _mixS = 1.133; // la boule disparaît de la vidéo (image 34)
const _downS = .4; // elle descend jusqu'au trou
const _tubeS = .85; // puis roule dans le tube
const _drawLen = 4.0; // durée de la vidéo du tirage
const _fadeOut = .45;

class _Geo {
  _Geo(Map j)
      : start = _pt(j['start']),
        tube = [for (final p in j['tube'] as List) _pt(p)],
        tray = _pt(j['tray']),
        ballR = (j['ballR'] as num).toDouble(),
        holeR = (j['holeR'] as num).toDouble();
  final Offset start, tray;
  final List<Offset> tube;
  final double ballR, holeR;
  static Offset _pt(Object? p) => Offset(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble());

  // Point à la fraction k du tube (0 = trou, 1 = présentoir), à vitesse régulière
  Offset along(double k) {
    final lens = <double>[0];
    for (var i = 1; i < tube.length; i++) {
      lens.add(lens.last + (tube[i] - tube[i - 1]).distance);
    }
    final want = lens.last * k.clamp(0.0, 1.0);
    for (var i = 1; i < tube.length; i++) {
      if (lens[i] >= want) {
        final seg = lens[i] - lens[i - 1];
        return Offset.lerp(tube[i - 1], tube[i], seg == 0 ? 0 : (want - lens[i - 1]) / seg)!;
      }
    }
    return tube.last;
  }
}

class _LotoMachineState extends State<LotoMachine> with SingleTickerProviderStateMixin {
  VideoPlayerController? _idle, _draw;
  _Geo? _geo;
  bool _ready = false, _failed = false, _drawOn = false;
  String? _error; // pourquoi les vidéos ne se lancent pas (affiché en petit sous le boulier 2D)
  late final Ticker _ticker;
  final _tick = ValueNotifier<int>(0);
  int? _out; // boule tirée en train de sortir
  final _clock = Stopwatch();
  int? _shown; // boule sur le présentoir

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_frame);
    _shown = widget.rolling == null ? widget.last : null;
    _load();
  }

  Future<void> _load({bool retry = true}) async {
    VideoPlayerController? idle, draw;
    try {
      final geo = _Geo(jsonDecode(await rootBundle.loadString('assets/loto/boulier.json')) as Map);
      final opts = VideoPlayerOptions(mixWithOthers: true); // ne coupe pas la musique
      idle = VideoPlayerController.asset('assets/loto/boulier_repos.mp4', videoPlayerOptions: opts);
      draw = VideoPlayerController.asset('assets/loto/boulier_tirage.mp4', videoPlayerOptions: opts);
      await Future.wait([idle.initialize(), draw.initialize()]).timeout(const Duration(seconds: 25));
      await idle.setVolume(0);
      await draw.setVolume(0);
      await idle.setLooping(true);
      await idle.play();
      if (!mounted) {
        idle.dispose();
        draw.dispose();
        return;
      }
      setState(() {
        _idle = idle;
        _draw = draw;
        _geo = geo;
        _ready = true;
      });
      if (widget.rolling case final r?) _start(r);
    } catch (e) {
      idle?.dispose();
      draw?.dispose();
      debugPrint('Boulier 3D : vidéos indisponibles ($e)');
      if (!mounted) return;
      // Un second essai (la TV est parfois occupée au lancement du jeu), sinon boulier 2D
      if (retry) {
        await Future<void>.delayed(const Duration(seconds: 3));
        if (mounted) return _load(retry: false);
        return;
      }
      setState(() {
        _failed = true;
        _error = '$e';
      });
    }
  }

  @override
  void didUpdateWidget(covariant LotoMachine old) {
    super.didUpdateWidget(old);
    final w = widget;
    if (w.rolling case final r? when r != _out) _start(r);
    if (w.rolling == null && _out == null) _shown = w.last;
    if (w.drawn.isEmpty && w.rolling == null) {
      _out = null;
      _shown = null;
    }
    _tick.value++;
  }

  void _start(int n) {
    _out = n;
    _shown = null;
    _clock
      ..reset()
      ..start();
    if (!_ready) return;
    final d = _draw!;
    d.seekTo(Duration.zero).then((_) => d.play());
    setState(() => _drawOn = true);
    if (!_ticker.isActive) _ticker.start();
  }

  void _frame(Duration _) {
    final t = _clock.elapsedMicroseconds / 1e6;
    if (_out != null && t >= _mixS + _downS + _tubeS) {
      _shown = _out;
      _out = null;
    }
    if (_drawOn && t >= _drawLen - _fadeOut) setState(() => _drawOn = false);
    if (!_drawOn && _out == null && t >= _drawLen) {
      _draw?.pause();
      _ticker.stop();
    }
    _tick.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    _idle?.dispose();
    _draw?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    if (_failed || !_ready) {
      final m2 = LotoMachine2D(drawn: w.drawn, rolling: w.rolling, last: w.last, width: w.width, height: w.height);
      if (_error == null) return m2;
      final err = _error!.length > 90 ? '${_error!.substring(0, 90)}…' : _error!;
      return Stack(children: [
        m2,
        Positioned(left: 8, right: 8, bottom: 4, child: Text('Boulier 3D indisponible : $err', style: Pb.t(14, color: Pb.muted.withValues(alpha: .6)))),
      ]);
    }
    final video = Stack(fit: StackFit.expand, children: [
      VideoPlayer(_idle!),
      AnimatedOpacity(
        opacity: _drawOn ? 1 : 0,
        duration: Duration(milliseconds: _drawOn ? 200 : (_fadeOut * 1000).round()),
        child: VideoPlayer(_draw!),
      ),
    ]);
    // La vidéo dans une vitrine aux coins arrondis (son fond est uni : le cadre l'intègre à l'écran)
    return SizedBox(
      width: w.width,
      height: w.height,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: const Color(0xFF9B6A16), width: 4),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: Stack(fit: StackFit.expand, children: [
            video,
            RepaintBoundary(child: CustomPaint(painter: _BallPainter(this))),
          ]),
        ),
      ),
    );
  }
}

/// La boule tirée par-dessus la vidéo : du tas jusqu'au trou, le tube, puis le présentoir
class _BallPainter extends CustomPainter {
  _BallPainter(this.s) : super(repaint: s._tick);
  final _LotoMachineState s;

  @override
  void paint(Canvas canvas, Size size) {
    final g = s._geo;
    if (g == null) return;
    Offset px(Offset f) => Offset(f.dx * size.width, f.dy * size.height);
    final out = s._out;
    if (out != null) {
      final t = s._clock.elapsedMicroseconds / 1e6;
      if (t < _mixS) return;
      if (t < _mixS + _downS) {
        final k = Curves.easeInOut.transform(((t - _mixS) / _downS).clamp(0.0, 1.0));
        _ball(canvas, out, px(Offset.lerp(g.start, g.tube.first, k)!), g.holeR * size.width, 0);
      } else {
        final k = Curves.easeIn.transform(((t - _mixS - _downS) / _tubeS).clamp(0.0, 1.0));
        final r = (g.holeR + (g.ballR - g.holeR) * k) * size.width;
        _ball(canvas, out, px(g.along(k)), r, k * 10);
      }
      return;
    }
    // Posée sur le présentoir, un peu plus grosse pour qu'on lise le numéro
    if (s._shown case final n?) _ball(canvas, n, px(g.tray) - Offset(0, g.ballR * size.width * .25), g.ballR * size.width * 1.35, 0);
  }

  static void _ball(Canvas c, int n, Offset o, double r, double spin) {
    final col = lotoBallColor(n);
    final rect = Rect.fromCircle(center: o, radius: r);
    c.drawCircle(o.translate(0, r * .18), r * 1.02, Paint()..color = Colors.black.withValues(alpha: .35));
    c.drawCircle(
      o,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.35, -.4),
          colors: [Color.lerp(col, Colors.white, .5)!, col, Color.lerp(col, Colors.black, .45)!],
          stops: const [0, .55, 1],
        ).createShader(rect),
    );
    // Le rond blanc et le numéro tournent un peu quand la boule roule
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(math.sin(spin) * .5);
    c.drawCircle(Offset.zero, r * .58, Paint()..color = Colors.white);
    final tp = TextPainter(
      text: TextSpan(text: '$n', style: Pb.t(r * (n > 9 ? .62 : .72), weight: 700, color: const Color(0xFF111111), height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _BallPainter old) => old.s != s;
}
