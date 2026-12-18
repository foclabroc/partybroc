import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../theme.dart';
import 'loto_machine.dart';
import 'loto_ui.dart' show lotoBallColor;

/// Le boulier du Loto sur la TV, en vraie 3D calculée à l'avance (tools/boulier3d), une seule
/// vidéo `assets/loto/boulier.mp4` (beaucoup de TV n'ont qu'un décodeur matériel : deux vidéos
/// à la fois faisaient planter MediaCodec) :
/// - de 0 à 8 s, la boucle de repos, rejouée en revenant à 0 ;
/// - de 8 à 12 s, le tirage (`rolling`) : mélange 1,1 s, une boule disparaît, les autres
///   retombent ; l'image de 8 s est celle de 0 s, donc on passe de l'un à l'autre sans saut ;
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
const _drawLen = 4.0; // durée du tirage dans la vidéo

class _Geo {
  _Geo(Map j)
      : loopEnd = Duration(milliseconds: (((j['loopEnd'] as num?) ?? 8) * 1000).round()),
        start = _pt(j['start']),
        tube = [for (final p in j['tube'] as List) _pt(p)],
        tray = _pt(j['tray']),
        ballR = (j['ballR'] as num).toDouble(),
        holeR = (j['holeR'] as num).toDouble();
  final Duration loopEnd;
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
  VideoPlayerController? _v;
  _Geo? _geo;
  bool _ready = false, _failed = false;
  bool _drawing = false; // la partie « tirage » de la vidéo est en train de passer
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
    VideoPlayerController? v;
    try {
      final geo = _Geo(jsonDecode(await rootBundle.loadString('assets/loto/boulier.json')) as Map);
      // Sur Android : vraie SurfaceView (vue native). Le décodeur Realtek de la TV de l'utilisateur
      // n'a que 6 tampons de sortie et refuse d'en donner 17 à une texture Flutter
      // (« Failed to allocate buffers », MediaCodecVideoRenderer error).
      v = VideoPlayerController.asset(
        'assets/loto/boulier.mp4',
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
        viewType: !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? VideoViewType.platformView : VideoViewType.textureView,
      );
      await v.initialize().timeout(const Duration(seconds: 25));
      await v.setVolume(0);
      await v.setLooping(false);
      await v.play();
      if (!mounted) {
        v.dispose();
        return;
      }
      v.addListener(_watch);
      setState(() {
        _v = v;
        _geo = geo;
        _ready = true;
      });
      if (widget.rolling case final r?) _start(r);
    } catch (e) {
      v?.dispose();
      debugPrint('Boulier 3D : vidéo indisponible ($e)');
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

  // La boucle de repos revient à 0 à 8 s ; après un tirage, retour à la boucle. Si la vidéo
  // plante en cours de route, boulier 2D.
  void _watch() {
    final v = _v;
    final g = _geo;
    if (v == null || g == null) return;
    final val = v.value;
    if (val.hasError) {
      v.removeListener(_watch);
      setState(() {
        _failed = true;
        _error = val.errorDescription ?? 'erreur de lecture';
      });
      return;
    }
    final drawDone = _drawing && _clock.elapsedMicroseconds / 1e6 >= _drawLen;
    if (drawDone) _drawing = false;
    if (drawDone || (!_drawing && (val.position >= g.loopEnd || val.isCompleted))) {
      v.seekTo(Duration.zero);
      if (!val.isPlaying) v.play();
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
    _drawing = true;
    final v = _v!;
    v.seekTo(_geo!.loopEnd).then((_) => v.play());
    if (!_ticker.isActive) _ticker.start();
  }

  void _frame(Duration _) {
    final t = _clock.elapsedMicroseconds / 1e6;
    if (_out != null && t >= _mixS + _downS + _tubeS) {
      _shown = _out;
      _out = null;
    }
    if (_out == null && t >= _drawLen) _ticker.stop();
    _tick.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    _v?.removeListener(_watch);
    _v?.dispose();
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
    final video = VideoPlayer(_v!);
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
