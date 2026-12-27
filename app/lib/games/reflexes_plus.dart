import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../music.dart';
import '../theme.dart';
import '../widgets/eager_pan.dart';
import 'common_ui.dart';

/// Épreuves de la Course de réflexes ajoutées en 0.51. Tout le déroulé (couleurs, chutes, ordres…)
/// arrive du serveur au départ ; chaque écran le joue avec sa propre horloge.
const rfxPlus = {'soleil', 'feinte', 'son', 'meche', 'attrape', 'mouche', 'coffre', 'tranche', 'fil', 'jacques'};

const _lights = <int, Color>{
  0: Color(0xFFFF3B3B), 1: Color(0xFFFF9A2E), 2: Color(0xFF3B82FF), 3: Color(0xFFFF7AC6), 4: Color(0xFF9B5CFF), 5: Color(0xFFFFE14D), //
  9: Color(0xFF2FD36B),
};
const _green = Color(0xFF2FD36B), _red = Color(0xFFFF3B3B);
const _drops = ['🎁', '🍎', '⚽', '🧸', '🍩', '🎈'];
const _fruits = ['🍉', '🍎', '🍌', '🍓', '🍊', '🥝'];
const _orders = {
  'tape': ('👆', 'TAPE !'),
  'gauche': ('⬅️', 'GLISSE À GAUCHE !'),
  'droite': ('➡️', 'GLISSE À DROITE !'),
  'haut': ('⬆️', 'GLISSE EN HAUT !'),
  'bas': ('⬇️', 'GLISSE EN BAS !'),
  'rien': ('✋', 'NE TOUCHE PAS !'),
};

double _d(Object? v) => (v as num).toDouble();
int _i(Object? v) => (v as num).toInt();
List<List> _rows(Map<String, dynamic> live, String k) => [for (final e in (live[k] as List?) ?? const []) e as List];

/// Où on en est dans l'épreuve (ms) quand cet état arrive : 0, sauf page rechargée en cours de route
int _elapsed(Map<String, dynamic> live) {
  final v = live.duration - live.endsIn;
  return v > 400 ? v : 0;
}

bool _inStop(List<List> stops, int ms) => stops.any((s) => ms >= _i(s[0]) && ms < _i(s[1]));

int _lightAt(List<List> l, int ms) {
  var c = 0;
  for (final x in l) {
    if (ms >= _i(x[0])) c = _i(x[1]);
  }
  return c;
}

// La mèche : visible au début, puis cachée par la fumée (à chacun de sentir le moment)
const _smoke = .55;

class _BombPainter extends CustomPainter {
  _BombPainter(this.p);
  final double p; // 0 à 1 : mèche brûlée

  @override
  void paint(Canvas canvas, Size s) {
    final k = s.shortestSide / 100;
    canvas.translate((s.width - 100 * k) / 2, (s.height - 100 * k) / 2);
    canvas.scale(k);
    final fuse = Path()
      ..moveTo(58, 38)
      ..cubicTo(62, 12, 92, 10, 84, 30)
      ..cubicTo(78, 46, 96, 50, 95, 66);
    final m = fuse.computeMetrics().first;
    final burn = math.min(p, _smoke);
    canvas.drawPath(m.extractPath(0, m.length * (1 - burn)), Paint()
      ..color = const Color(0xFFE0C3A0)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6);
    canvas.drawCircle(const Offset(42, 64), 28, Paint()..color = const Color(0xFF0B0817));
    canvas.drawCircle(const Offset(42, 64), 28, Paint()
      ..color = const Color(0xFF5B4A96)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6);
    canvas.drawCircle(const Offset(32, 54), 5, Paint()..color = Colors.white24);
    if (p < _smoke) {
      final o = m.getTangentForOffset(m.length * (1 - burn))!.position;
      canvas.drawCircle(o, 5 + math.sin(p * 220) * 1.2, Paint()..color = const Color(0xFFFF8A3D));
      canvas.drawCircle(o, 2.6, Paint()..color = const Color(0xFFFFF0A0));
    } else {
      // Nuage de fumée qui bouillonne sur toute la mèche
      const puffs = [(64, 34, 11), (70, 20, 12), (82, 16, 13), (92, 26, 12), (86, 40, 13), (95, 52, 11), (90, 62, 10), (76, 32, 14)];
      for (final (i, (x, y, r)) in puffs.indexed) {
        final o = Offset(x + math.sin(p * 40 + i * 2) * 1.6, y + math.cos(p * 34 + i * 3) * 1.6);
        canvas.drawCircle(o, r.toDouble(), Paint()..color = i.isEven ? const Color(0xFF8D86A8) : const Color(0xFFA39CBE));
      }
    }
  }

  @override
  bool shouldRepaint(_BombPainter o) => o.p != p;
}

// =================================================================== TV

/// Ce que la TV montre au milieu (en haut quand la course des joueurs est en dessous)
class RfxPlusTv extends StatefulWidget {
  const RfxPlusTv({super.key, required this.live});
  final Map<String, dynamic> live;

  /// Épreuves où la TV montre quelque chose en direct ; les autres se jouent sur le téléphone
  static bool shows(String type) => const {'soleil', 'feinte', 'son', 'meche', 'jacques'}.contains(type);

  @override
  State<RfxPlusTv> createState() => _RfxPlusTvState();
}

class _RfxPlusTvState extends State<RfxPlusTv> with SingleTickerProviderStateMixin {
  late final _base = _elapsed(widget.live);
  final _watch = Stopwatch()..start();
  late final Ticker _ticker;
  final _look = ValueNotifier<int>(-1);

  String get _type => widget.live.s('type') ?? '';

  // On ne redessine que si ce qu'on voit change (sauf la mèche, qui brûle en continu)
  int _value() {
    final ms = _base + _watch.elapsedMilliseconds, live = widget.live;
    return switch (_type) {
      'soleil' => _inStop(_rows(live, 'stops'), ms) ? 1 : 0,
      'feinte' => _lightAt(_rows(live, 'lights'), ms),
      'son' => _rows(live, 'sounds').isNotEmpty && ms > _i(_rows(live, 'sounds').last[0]) + 1500 ? 1 : 0,
      'jacques' => ms ~/ live.i('step', 1900),
      _ => ms,
    };
  }

  @override
  void initState() {
    super.initState();
    _look.value = _value();
    if (_type == 'son') Music.instance.duck(true); // on doit entendre la clochette
    _ticker = createTicker((_) => _look.value = _value())..start();
  }

  @override
  void dispose() {
    if (_type == 'son') Music.instance.duck(false);
    _ticker.dispose();
    _look.dispose();
    super.dispose();
  }

  Widget _circle(Color c, String text) => Container(
        width: 620,
        height: 620,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: c),
        child: Text(text, style: Pb.t(100, weight: 700, color: Colors.white)),
      );

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: ValueListenableBuilder<int>(
          valueListenable: _look,
          builder: (_, v, _) {
            switch (_type) {
              case 'soleil':
                return Container(
                  height: 170,
                  margin: const EdgeInsets.only(top: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: v == 1 ? _red : _green, borderRadius: BorderRadius.circular(48)),
                  child: Text(v == 1 ? '☀️  SOLEIL ! On lâche tout !' : '1, 2, 3…  Avancez !', style: Pb.t(90, weight: 700, color: Colors.white)),
                );
              case 'feinte':
                return _circle(_lights[v] ?? _red, v == 9 ? 'TAPEZ !' : 'Attendez…');
              case 'son':
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(v == 1 ? '🔔' : '👂', style: const TextStyle(fontSize: 260)),
                  Text(v == 1 ? 'C’était la clochette ! TAPEZ !' : 'Attendez la clochette…', style: Pb.t(90, weight: 700, color: v == 1 ? Pb.green : Pb.text)),
                ]);
              case 'meche':
                final at = widget.live.i('at', 1);
                return SizedBox(
                  width: 1100,
                  height: 640,
                  child: v >= at
                      ? const FittedBox(child: Text('💥'))
                      : CustomPaint(painter: _BombPainter(v / at)),
                );
              default:
                final orders = _rows(widget.live, 'orders');
                if (v >= orders.length) return Text('Fini !', style: Pb.t(100, weight: 700));
                final (emoji, text) = _orders[orders[v][1]] ?? ('', '');
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(orders[v][0] == 1 ? 'Jacques a dit…' : ' ', style: Pb.t(70, weight: 600, color: Pb.yellow)),
                  Text('$emoji  $text', style: Pb.t(120, weight: 700)),
                  Text('${v + 1} / ${orders.length}', style: Pb.t(44, color: Pb.muted)),
                ]);
            }
          },
        ),
      );
}

// =================================================================== téléphone

/// Une épreuve sur le téléphone. [answer] : temps final (ms) ; [count] : compteur et temps cumulé.
class RfxPlusPlay extends StatefulWidget {
  const RfxPlusPlay({super.key, required this.live, required this.answer, required this.count});
  final Map<String, dynamic> live;
  final void Function(int rt) answer;
  final void Function(int n, int rt) count;

  @override
  State<RfxPlusPlay> createState() => _RfxPlusPlayState();
}

class _RfxPlusPlayState extends State<RfxPlusPlay> with SingleTickerProviderStateMixin {
  late final _base = _elapsed(widget.live);
  final _watch = Stopwatch()..start();
  late final Ticker _ticker;
  bool _over = false;
  int _last = 0;

  Offset? _finger; // doigt posé
  Offset _from = Offset.zero;
  double _prog = 0; // soleil : ms avancées ; fil : pixels parcourus
  bool _held = false; // soleil : doigt posé et pas pris en faute
  int _step = 0, _n = 0, _sum = 0;
  int _oops = -9999; // dernier raté, montré un court instant
  final _hit = <int>{};
  final _acted = <int, bool>{}; // Jacques : ordre → réussi ?
  double _angle0 = 0; // coffre : angle de départ de l'aiguille, en tours
  int _angleMs = 0, _dir = 1;
  final _trail = <(Offset, int)>[];
  Size _size = const Size(351, 500);

  Map<String, dynamic> get live => widget.live;
  String get type => live.s('type') ?? '';
  int get ms => _base + _watch.elapsedMilliseconds;
  bool get _failed => ms - _oops < 500;

  @override
  void initState() {
    super.initState();
    _last = _base;
    _ticker = createTicker((_) => _tick());
    // Le fil et le son n'ont rien à animer : ils ne redessinent que quand il se passe quelque chose
    if (type == 'son') {
      final s = _rows(live, 'sounds');
      if (s.isNotEmpty) {
        _late = Timer(Duration(milliseconds: math.max(0, _i(s.last[0]) + 1500 - _base)), () {
          if (mounted) setState(() {});
        });
      }
    } else if (type != 'fil') {
      _ticker.start();
    }
  }

  Timer? _late;

  @override
  void dispose() {
    _late?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  void _done([int? rt]) {
    if (_over) return;
    _over = true;
    _ticker.stop();
    widget.answer(rt ?? ms);
  }

  void _add(int n, int dt) {
    _n = math.max(0, _n + n);
    _sum += math.max(0, dt);
    widget.count(_n, _sum);
  }

  void _tick() {
    if (!mounted || _over) return;
    final now = ms;
    final dt = now - _last;
    _last = now;
    switch (type) {
      case 'soleil':
        if (_held) {
          final stop = _rows(live, 'stops').where((s) => now >= _i(s[0]) && now < _i(s[1]));
          if (stop.isEmpty) {
            _prog += dt;
          } else if (now > _i(stop.first[0]) + live.i('grace', 400)) {
            // Encore appuyé après « Soleil ! » : retour au départ, il faut rappuyer
            HapticFeedback.heavyImpact();
            _held = false;
            _prog = 0;
            _oops = now;
          }
          final n = (_prog / live.i('need', 5000) * 100).floor().clamp(0, 100);
          if (n != _n) {
            _n = n;
            widget.count(n, now);
          }
          if (n >= 100) {
            _over = true;
            _ticker.stop();
          }
        }
      case 'meche':
        if (_finger != null && now >= live.i('at')) {
          HapticFeedback.heavyImpact();
          _done(now);
        }
      case 'jacques':
        // Ordre passé sans rien toucher : c'était bien s'il ne fallait rien faire
        final orders = _rows(live, 'orders');
        for (var i = 0; i < orders.length && (i + 1) * live.i('step', 1900) <= now; i++) {
          if (_acted.containsKey(i)) continue;
          final good = orders[i][0] != 1 || orders[i][1] == 'rien';
          _acted[i] = good;
          if (good) _add(1, 0);
        }
      case 'tranche':
        _trail.removeWhere((t) => now - t.$2 > 160);
    }
    setState(() {});
  }

  // Aiguille du coffre, en tours (0 = en haut)
  double get _needle => (_angle0 + _dir * (ms - _angleMs) / live.i('period', 1900)) % 1;

  void _down(Offset p) {
    if (_over) return;
    _finger = p;
    _from = p;
    switch (type) {
      case 'soleil':
        _held = true;
      case 'feinte' || 'son':
        _done();
      case 'attrape':
        final fall = live.i('fall', 950), drops = _rows(live, 'drops');
        for (var i = 0; i < drops.length; i++) {
          final o = _dropAt(drops[i], fall);
          if (o == null || _hit.contains(i) || (o - p).distance > 62) continue;
          HapticFeedback.mediumImpact();
          _hit.add(i);
          _add(1, ms - _i(drops[i][0]));
          break;
        }
      case 'mouche':
        if ((_fly() - p).distance < 54) {
          HapticFeedback.mediumImpact();
          _oops = -9999;
          if (++_step >= 3) _done();
        }
      case 'coffre':
        final notches = [for (final n in (live['notches'] as List?) ?? const []) _d(n)];
        if (_step >= notches.length) return;
        final d = (_needle - notches[_step] + .5) % 1 - .5;
        if (d.abs() <= .05) {
          HapticFeedback.mediumImpact();
          _angle0 = _needle;
          _angleMs = ms;
          _dir = -_dir;
          if (++_step >= notches.length) _done();
        } else {
          HapticFeedback.heavyImpact();
          _step = 0;
          _oops = ms;
        }
      case 'fil':
        final path = _path();
        if ((path.first - p).distance < 40) {
          _held = true;
          _prog = 0;
        }
      case 'tranche':
        _trail
          ..clear()
          ..add((p, ms));
    }
    if (mounted) setState(() {});
  }

  void _move(Offset p) {
    if (_over || _finger == null) return;
    final a = _finger!;
    _finger = p;
    if (type == 'fil' && _held) {
      final n = math.max(1, ((p - a).distance / 6).ceil());
      for (var i = 1; i <= n && _held; i++) {
        _follow(Offset.lerp(a, p, i / n)!);
      }
      setState(() {});
    }
    if (type == 'tranche') {
      _trail.add((p, ms));
      final items = _rows(live, 'items'), air = live.i('air', 1700);
      for (var i = 0; i < items.length; i++) {
        final o = _itemAt(items[i], air);
        if (o == null || _hit.contains(i) || _near(o, a, p) > 42) continue;
        _hit.add(i);
        if (_i(items[i][3]) == 0) {
          HapticFeedback.heavyImpact();
          _oops = ms;
          _add(-1, 0);
        } else {
          HapticFeedback.selectionClick();
          _add(1, ms - _i(items[i][0]));
        }
      }
    }
  }

  void _up(Offset p) {
    if (_over || _finger == null) return;
    _finger = null;
    switch (type) {
      case 'soleil':
        _held = false;
      case 'meche':
        _done();
      case 'fil':
        if (_held) _lost();
      case 'jacques':
        final step = live.i('step', 1900), i = ms ~/ step, orders = _rows(live, 'orders');
        if (i >= orders.length || _acted.containsKey(i)) return;
        final d = p - _from;
        final did = d.distance < 36
            ? 'tape'
            : d.dx.abs() > d.dy.abs()
                ? (d.dx > 0 ? 'droite' : 'gauche')
                : (d.dy > 0 ? 'bas' : 'haut');
        final good = orders[i][0] == 1 && orders[i][1] == did;
        _acted[i] = good;
        good ? HapticFeedback.selectionClick() : HapticFeedback.heavyImpact();
        if (good) _add(1, ms - i * step);
    }
    setState(() {});
  }

  // ---- positions à l'écran ----
  Offset? _dropAt(List d, int fall) {
    final p = (ms - _i(d[0])) / fall;
    if (p < 0 || p > 1) return null;
    return Offset(40 + _d(d[1]) * (_size.width - 80), -30 + p * p * (_size.height + 10));
  }

  Offset _fly() {
    final flies = _rows(live, 'flies');
    if (flies.isEmpty) return Offset.zero;
    final f = flies[math.min(_step, flies.length - 1)], t = ms / 1000;
    return Offset(_size.width * (.5 + .4 * math.sin(_d(f[0]) * t + _d(f[1]))), _size.height * (.5 + .42 * math.sin(_d(f[2]) * t + _d(f[3]))));
  }

  Offset? _itemAt(List it, int air) {
    final p = (ms - _i(it[0])) / air;
    if (p < 0 || p > 1) return null;
    return Offset(_size.width * (_d(it[1]) + _d(it[2]) * p), _size.height * (1.1 - 3.9 * p * (1 - p)));
  }

  static double _near(Offset o, Offset a, Offset b) {
    final l = (b - a).distanceSquared;
    final t = l == 0 ? 0.0 : (((o.dx - a.dx) * (b.dx - a.dx) + (o.dy - a.dy) * (b.dy - a.dy)) / l).clamp(0.0, 1.0);
    return (o - Offset.lerp(a, b, t)!).distance;
  }

  // ---- le fil ----
  static const _tol = 27.0; // demi-largeur du chemin
  List<Offset> _path() => [for (final p in _rows(live, 'pts')) Offset(_d(p[0]) * _size.width, _d(p[1]) * _size.height)];

  // Le doigt doit rester sur le chemin et ne peut pas sauter un virage
  void _follow(Offset p) {
    final pts = _path();
    var at = 0.0, best = double.infinity, where = _prog;
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i], len = (b - a).distance;
      for (var x = 0.0; x <= len; x += 4) {
        final s = at + x;
        if ((s - _prog).abs() > 50) continue;
        final d = (Offset.lerp(a, b, x / len)! - p).distance;
        if (d < best) {
          best = d;
          where = s;
        }
      }
      at += len;
    }
    if (best > _tol) return _lost();
    _prog = math.max(_prog, where);
    if (_prog >= at - 12) _done();
  }

  void _lost() {
    HapticFeedback.heavyImpact();
    _held = false;
    _prog = 0;
    _oops = ms;
    Timer(const Duration(milliseconds: 520), () {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final (String title, String sub, Color color) = switch (type) {
      'soleil' => _failed ? ('Pris ! Retour au départ', 'Lève le doigt et repars', Pb.red) : ('$_n %', 'Appuie pour avancer', Pb.yellow),
      'meche' => (_finger == null ? 'Pose ton doigt et garde-le !' : 'Lâche avant le BOUM !', '', Pb.yellow),
      'attrape' => ('$_n attrapé${_n > 1 ? 's' : ''}', 'Touche-les avant le sol !', Pb.yellow),
      'mouche' => ('${3 - _step} fois encore', 'Écrase le moustique !', Pb.yellow),
      'coffre' => _failed ? ('Raté ! On recommence', 'Tape sur le cran jaune', Pb.red) : ('Cran $_step / 3', 'Tape quand l’aiguille est sur le cran jaune', Pb.yellow),
      'tranche' => ('$_n fruit${_n > 1 ? 's' : ''}', 'Glisse le doigt pour couper !', _failed ? Pb.red : Pb.yellow),
      'fil' => _failed ? ('Sorti ! Retour au départ', 'Repars du rond vert', Pb.red) : ('Suis le chemin', _held ? 'Ne touche pas les bords !' : 'Pars du rond vert, sans lever le doigt', Pb.yellow),
      _ => ('', '', Pb.text),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 44, 12, 12),
      child: Column(children: [
        if (title.isNotEmpty) ...[
          FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: Pb.t(26, weight: 700, color: color))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(sub, style: Pb.t(17, color: Pb.muted))),
          const SizedBox(height: 8),
        ],
        Expanded(
          child: LayoutBuilder(builder: (_, c) {
            _size = c.biggest;
            return TouchZone(
              onDown: _down,
              onMove: _move,
              onUp: _up,
              child: ClipRRect(borderRadius: BorderRadius.circular(28), child: SizedBox.expand(child: _zone())),
            );
          }),
        ),
      ]),
    );
  }

  Widget _at(Offset o, double size, String emoji, {double opacity = 1}) => Positioned(
        left: o.dx - size / 2,
        top: o.dy - size / 2,
        width: size,
        height: size,
        child: Opacity(opacity: opacity, child: FittedBox(child: Text(emoji))),
      );

  Widget _big(Color c, String text) => ColoredBox(
        color: c,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(text, textAlign: TextAlign.center, style: Pb.t(46, weight: 700, color: Colors.white, height: 1.15)),
          ),
        ),
      );

  Widget _zone() {
    const ground = Color(0xFF0F0A1F);
    switch (type) {
      case 'soleil':
        final stop = _inStop(_rows(live, 'stops'), ms);
        return Stack(children: [
          Positioned.fill(child: _big(stop ? _red : _green.withValues(alpha: _held ? 1 : .65), stop ? '☀️\nSOLEIL !\nLâche !' : (_held ? '🏃\nTu avances…' : '1, 2, 3…\nAppuie !'))),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 26,
            child: ColoredBox(
              color: Colors.black38,
              child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: _n / 100, child: const ColoredBox(color: Pb.yellow)),
            ),
          ),
        ]);
      case 'feinte':
        final c = _lightAt(_rows(live, 'lights'), ms);
        return _big(_lights[c] ?? _red, c == 9 ? 'TAPE !' : 'Attends le vert…');
      case 'son':
        final s = _rows(live, 'sounds');
        // Secours : si on n'a rien entendu, l'écran passe au vert 1,5 s après la clochette
        final late = s.isNotEmpty && ms >= _i(s.last[0]) + 1500;
        return late
            ? _big(_green, '🔔\nTAPE !')
            : ColoredBox(color: Colors.black, child: Center(child: Text('👂\nÉcoute la TV…', textAlign: TextAlign.center, style: Pb.t(34, weight: 600, color: Pb.muted))));
      case 'meche':
        final at = live.i('at', 1);
        return ColoredBox(
          color: _finger != null ? const Color(0xFF3A1526) : ground,
          child: ms >= at ? const Center(child: Text('💥', style: TextStyle(fontSize: 150))) : CustomPaint(painter: _BombPainter(ms / at), size: Size.infinite),
        );
      case 'attrape':
        final drops = _rows(live, 'drops');
        return ColoredBox(
          color: ground,
          child: Stack(children: [
            const Positioned(left: 0, right: 0, bottom: 0, height: 10, child: ColoredBox(color: _red)),
            for (final (i, d) in drops.indexed)
              if (!_hit.contains(i))
                if (_dropAt(d, live.i('fall', 950)) case final o?) _at(o, 84, _drops[i % _drops.length]),
          ]),
        );
      case 'mouche':
        return ColoredBox(color: const Color(0xFFCFE8C8), child: Stack(children: [_at(_fly(), 92, '🦟')]));
      case 'coffre':
        final notches = [for (final n in (live['notches'] as List?) ?? const []) _d(n)];
        return ColoredBox(
          color: _failed ? const Color(0xFF4A1526) : ground,
          child: CustomPaint(painter: _SafePainter(_needle, _step < notches.length ? notches[_step] : 0, _step), size: Size.infinite),
        );
      case 'tranche':
        return ColoredBox(
          color: _failed ? const Color(0xFF4A1526) : ground,
          child: Stack(children: [
            for (final (i, it) in _rows(live, 'items').indexed)
              if (_itemAt(it, live.i('air', 1700)) case final o?)
                _hit.contains(i)
                    ? _at(o, 78, _i(it[3]) == 0 ? '💥' : _fruits[_i(it[3]) - 1], opacity: .3)
                    : _at(o, 78, _i(it[3]) == 0 ? '💣' : _fruits[_i(it[3]) - 1]),
            Positioned.fill(child: CustomPaint(painter: _TrailPainter([for (final t in _trail) t.$1]))),
          ]),
        );
      case 'fil':
        return ColoredBox(color: ground, child: CustomPaint(painter: _WirePainter(_path(), _prog, _held, _failed), size: Size.infinite));
      default: // jacques
        final step = live.i('step', 1900), i = ms ~/ step, orders = _rows(live, 'orders');
        if (i >= orders.length) return _big(ground, 'Fini !');
        final (emoji, text) = _orders[orders[i][1]] ?? ('', '');
        final res = _acted[i];
        return ColoredBox(
          color: res == null ? Pb.card : (res ? const Color(0xFF1E7A45) : const Color(0xFF9C2438)),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(orders[i][0] == 1 ? 'Jacques a dit…' : ' ', style: Pb.t(30, weight: 600, color: Pb.yellow)),
                  Text(emoji, style: const TextStyle(fontSize: 110)),
                  Text(text, style: Pb.t(36, weight: 700)),
                  const SizedBox(height: 14),
                  Text('${i + 1} / ${orders.length}   ✅ $_n', style: Pb.t(20, weight: 600, color: Pb.text)),
                ]),
              ),
            ),
          ),
        );
    }
  }
}

/// Coffre : cadran, cran jaune à viser, aiguille
class _SafePainter extends CustomPainter {
  _SafePainter(this.needle, this.notch, this.step);
  final double needle, notch;
  final int step;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.shortestSide * .42;
    double rad(double turn) => turn * 2 * math.pi - math.pi / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .22
      ..color = Pb.cardHi;
    canvas.drawCircle(c, r, ring);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), rad(notch - .05), .1 * 2 * math.pi, false, ring..color = Pb.yellow);
    final d = Offset(math.cos(rad(needle)), math.sin(rad(needle)));
    canvas.drawLine(c, c + d * r * 1.14, Paint()
      ..color = Colors.white
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round);
    canvas.drawCircle(c, r * .2, Paint()..color = Pb.pink);
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(c + Offset((i - 1) * 26.0, r * .5), 9, Paint()..color = i < step ? Pb.green : Pb.cardHi);
    }
  }

  @override
  bool shouldRepaint(_SafePainter o) => true;
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(this.pts);
  final List<Offset> pts;

  @override
  void paint(Canvas canvas, Size s) {
    for (var i = 1; i < pts.length; i++) {
      canvas.drawLine(pts[i - 1], pts[i], Paint()
        ..color = Colors.white
        ..strokeWidth = 7.0 * i / pts.length
        ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_TrailPainter o) => true;
}

/// Le fil : chemin, partie déjà suivie, départ vert et arrivée
class _WirePainter extends CustomPainter {
  _WirePainter(this.pts, this.prog, this.held, this.failed);
  final List<Offset> pts;
  final double prog;
  final bool held, failed;

  @override
  void paint(Canvas canvas, Size s) {
    if (pts.length < 2) return;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    Paint pen(Color c, double w) => Paint()
      ..color = c
      ..strokeWidth = w
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, pen(failed ? Pb.red : Pb.cyan, _RfxPlusPlayState._tol * 2 + 6));
    canvas.drawPath(path, pen(const Color(0xFF1D1438), _RfxPlusPlayState._tol * 2));
    if (prog > 0) canvas.drawPath(path.computeMetrics().first.extractPath(0, prog), pen(Pb.yellow, 10));
    canvas.drawCircle(pts.first, 24, Paint()..color = held ? Pb.yellow : Pb.green);
    final tp = TextPainter(text: const TextSpan(text: '🏁', style: TextStyle(fontSize: 38)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, pts.last - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_WirePainter o) => true;
}
