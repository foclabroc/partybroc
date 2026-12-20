import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme.dart';
import 'loto_ui.dart' show LotoTheme, lotoBallColor;

/// Le boulier du Loto en faux 3D : une sphère de verre cerclée de laiton, les
/// boules qui roulent au fond, la soufflerie qui les fait voler quand une boule est tirée,
/// puis la boule qui descend par le tube et se pose sur le présentoir.
///
/// Léger pour les petites Android TV : les 90 boules sont dessinées une seule fois dans une
/// image (atlas), puis affichées toutes ensemble en un seul `drawAtlas` par image ; le reste
/// (verre, laiton, socle) n'est que quelques formes. Pas de `setState` à chaque image : le
/// peintre se redessine sur un `ValueNotifier`.
class LotoMachine extends StatefulWidget {
  const LotoMachine({super.key, required this.drawn, required this.rolling, required this.last, this.width = 720, this.height = 760});

  /// Boules déjà sorties (plus dans la sphère)
  final Set<int> drawn;

  /// Boule en train de sortir (phase `rolling` du serveur, 2,6 s)
  final int? rolling;

  /// Dernière boule dévoilée (posée sur le présentoir)
  final int? last;
  final double width, height;

  @override
  State<LotoMachine> createState() => _LotoMachineState();
}

// Une boule dans la sphère : position et vitesse en rayons de sphère (centre = 0)
class _Ball {
  _Ball(this.n);
  final int n;
  double x = 0, y = 0, z = 0, vx = 0, vy = 0, vz = 0, sway = 0, spin = 0;
}

const _rb = .085; // rayon d'une boule (en rayons de sphère)
const _cell = 128.0; // case d'une boule dans l'atlas
const _sprite = 60.0; // rayon de la boule dans sa case
const _mixS = 1.1; // durée du mélange avant que la boule tombe
const _downS = .4; // la boule descend jusqu'au trou
const _tubeS = .85; // la boule roule dans le tube

class _LotoMachineState extends State<LotoMachine> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _rand = math.Random();
  final _tick = ValueNotifier<int>(0);
  final Map<int, _Ball> _in = {}; // boules dans la sphère
  ui.Image? _atlas;
  Duration _prev = Duration.zero;

  double _mix = 0; // secondes de soufflerie restantes
  double _cage = 0; // rotation des cerceaux
  int? _out; // boule tirée en cours de sortie
  _Ball? _outBall; // la même, une fois attrapée (hors de la sphère)
  double _outT = 0; // temps depuis le début de la sortie
  double _fx = 0, _fy = 0, _fz = 0; // d'où elle part pour descendre au trou
  int? _shown; // boule posée sur le présentoir

  @override
  void initState() {
    super.initState();
    for (var n = 1; n <= 90; n++) {
      if (!widget.drawn.contains(n) && n != widget.rolling) _in[n] = _place(_Ball(n));
    }
    _shown = widget.rolling == null ? widget.last : null;
    if (widget.rolling case final r?) _startRoll(r);
    _ticker = createTicker(_frame)..start();
  }

  bool? _noel; // thème Noël : boules métallisées, socle doré, étoile en haut

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final noel = LotoTheme.of(context);
    if (noel == _noel) return;
    _noel = noel;
    _makeAtlas(noel).then((img) {
      if (!mounted || _noel != noel) {
        img.dispose();
        return;
      }
      _atlas?.dispose();
      _atlas = img;
      _tick.value++;
    });
  }

  @override
  void didUpdateWidget(covariant LotoMachine old) {
    super.didUpdateWidget(old);
    final w = widget;
    if (w.rolling case final r? when r != _out) _startRoll(r);
    // Nouvelle partie (ou boule annulée) : les boules reviennent dans la sphère par le haut
    for (var n = 1; n <= 90; n++) {
      final gone = w.drawn.contains(n) || n == w.rolling || n == _out;
      if (gone) {
        if (n != _out) _in.remove(n);
      } else if (!_in.containsKey(n)) {
        _in[n] = _Ball(n)
          ..x = (_rand.nextDouble() - .5) * .3
          ..y = .5
          ..z = (_rand.nextDouble() - .5) * .3;
        if (_shown == n) _shown = null;
      }
    }
    if (w.rolling == null && _out == null) _shown = w.last;
    if (w.drawn.isEmpty && w.rolling == null) {
      _out = null;
      _outBall = null;
      _shown = null;
    }
  }

  _Ball _place(_Ball b) {
    final a = _rand.nextDouble() * math.pi * 2, d = _rand.nextDouble() * .6;
    return b
      ..x = math.cos(a) * d
      ..y = -.45 - _rand.nextDouble() * .4
      ..z = math.sin(a) * d
      ..spin = (_rand.nextDouble() - .5) * 4;
  }

  void _startRoll(int n) {
    _out = n;
    _outBall = null;
    _outT = 0;
    _mix = _mixS;
    _shown = null;
    _in.putIfAbsent(n, () => _place(_Ball(n)));
  }

  void _frame(Duration t) {
    // Le temps réel pour la sortie de la boule (elle doit arriver avant d'être dévoilée,
    // même si la TV rame), un pas limité pour la physique
    final real = math.min(.5, (t - _prev).inMicroseconds / 1e6);
    final dt = math.min(.033, real);
    _prev = t;
    if (dt <= 0) return;
    if (_mix > 0) _mix -= real;
    _cage += dt * (_mix > 0 ? 1.6 : .25);
    _step(dt / 2);
    _step(dt / 2);
    if (_out != null) {
      _outT += real;
      // Fin du mélange : on attrape la boule tirée
      if (_outBall == null && _outT >= _mixS) {
        final b = _in.remove(_out) ?? (_Ball(_out!)..y = -.8);
        _outBall = b;
        _fx = b.x;
        _fy = b.y;
        _fz = b.z;
      }
      // Arrivée sur le présentoir
      if (_outT >= _mixS + _downS + _tubeS) {
        _shown = _out;
        _out = null;
        _outBall = null;
      }
    }
    _tick.value++;
  }

  // La physique : pesanteur, soufflerie par le bas, rebonds sur le verre et entre boules
  void _step(double dt) {
    final mixing = _mix > 0;
    final turb = mixing ? 27.0 : 4.0, damp = mixing ? .25 : 1.2, bounce = mixing ? 1.75 : 1.35;
    const lim = 1 - _rb - .005;
    final list = _in.values.toList(growable: false);
    for (final b in list) {
      b.vy -= 6 * dt;
      if (mixing && b.y < -.2) b.vy += 23 * dt * (.6 + _rand.nextDouble() * .9);
      b.vx += (_rand.nextDouble() - .5) * turb * dt;
      b.vz += (_rand.nextDouble() - .5) * turb * dt;
      if (!mixing && _rand.nextDouble() < .0015) b.vy += .8;
      final k = 1 - damp * dt;
      b.vx *= k;
      b.vy *= k;
      b.vz *= k;
      final sp = math.sqrt(b.vx * b.vx + b.vy * b.vy + b.vz * b.vz);
      if (sp > 6) {
        b.vx *= 6 / sp;
        b.vy *= 6 / sp;
        b.vz *= 6 / sp;
      }
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      b.z += b.vz * dt;
      final d = math.sqrt(b.x * b.x + b.y * b.y + b.z * b.z);
      if (d > lim) {
        final nx = b.x / d, ny = b.y / d, nz = b.z / d;
        b.x = nx * lim;
        b.y = ny * lim;
        b.z = nz * lim;
        final vn = b.vx * nx + b.vy * ny + b.vz * nz;
        if (vn > 0) {
          b.vx -= bounce * vn * nx;
          b.vy -= bounce * vn * ny;
          b.vz -= bounce * vn * nz;
        }
      }
      b.sway += b.spin * dt * math.min(1.0, sp / 1.5 + .05);
    }
    const min2 = 4 * _rb * _rb;
    for (var i = 0; i < list.length; i++) {
      final a = list[i];
      for (var j = i + 1; j < list.length; j++) {
        final c = list[j];
        final dx = c.x - a.x, dy = c.y - a.y, dz = c.z - a.z;
        final d2 = dx * dx + dy * dy + dz * dz;
        if (d2 >= min2 || d2 < 1e-10) continue;
        final d = math.sqrt(d2);
        final nx = dx / d, ny = dy / d, nz = dz / d;
        final o = (2 * _rb - d) / 2;
        a.x -= nx * o;
        a.y -= ny * o;
        a.z -= nz * o;
        c.x += nx * o;
        c.y += ny * o;
        c.z += nz * o;
        final rv = (c.vx - a.vx) * nx + (c.vy - a.vy) * ny + (c.vz - a.vz) * nz;
        if (rv < 0) {
          final k = -.9 * rv;
          a.vx -= k * nx;
          a.vy -= k * ny;
          a.vz -= k * nz;
          c.vx += k * nx;
          c.vy += k * ny;
          c.vz += k * nz;
        }
      }
    }
  }

  // Les 90 boules dessinées une fois pour toutes (10 × 9 cases de 128 px)
  static Future<ui.Image> _makeAtlas(bool noel) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    for (var n = 1; n <= 90; n++) {
      final o = Offset(((n - 1) % 10) * _cell + _cell / 2, ((n - 1) ~/ 10) * _cell + _cell / 2);
      final col = lotoBallColor(n, noel: noel);
      c.drawCircle(
        o,
        _sprite,
        Paint()
          ..shader = (noel
                  ? RadialGradient(
                      center: const Alignment(-.38, -.46),
                      colors: [Colors.white, Color.lerp(col, Colors.white, .45)!, col, Color.lerp(col, Colors.black, .6)!],
                      stops: const [0, .14, .5, 1],
                    )
                  : RadialGradient(
                      center: const Alignment(-.35, -.45),
                      colors: [Color.lerp(col, Colors.white, .6)!, col, Color.lerp(col, Colors.black, .55)!],
                      stops: const [0, .5, 1],
                    ))
              .createShader(Rect.fromCircle(center: o, radius: _sprite)),
      );
      c.drawCircle(o + const Offset(-2, -2), 30, Paint()..color = noel ? const Color(0xFFFFFAF0) : Colors.white);
      final tp = TextPainter(
        text: TextSpan(text: '$n', style: Pb.t(n > 9 ? 30 : 34, weight: 700, color: const Color(0xFF111111), height: 1)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, o + const Offset(-2, -2) - Offset(tp.width / 2, tp.height / 2));
    }
    return rec.endRecording().toImage((_cell * 10).toInt(), (_cell * 9).toInt());
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    _atlas?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(size: Size(widget.width, widget.height), painter: _MachinePainter(this)),
    );
  }
}

class _MachinePainter extends CustomPainter {
  _MachinePainter(this.s) : super(repaint: s._tick);
  final _LotoMachineState s;

  static const _brassColors = [Color(0xFFFFF1B8), Color(0xFFE9B949), Color(0xFF9B6A16)];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rp = w * .38; // rayon de la sphère à l'écran
    final cx = w * .44, cy = h * .40;
    final tilt = rp * .18; // on voit le boulier un peu d'en haut
    Offset proj(double x, double y, double z) => Offset(cx + x * rp * (1 + z * .08), cy - y * rp + z * tilt);
    final ballR = _rb * rp;

    final baseC = Offset(cx + w * .02, h * .925);
    final baseW = w * .46, baseH = h * .055;
    final pres = Offset(cx + w * .36, baseC.dy - baseH * .35); // le présentoir
    final brass = Paint()
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _brassColors)
          .createShader(Rect.fromLTWH(0, 0, w, h));
    final brassStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..shader = brass.shader;

    // Le socle en bois (épaisseur, dessus, filet de laiton)
    final top = Rect.fromCenter(center: baseC, width: baseW * 2, height: baseH * 2);
    final noel = s._noel == true;
    final side = noel ? const Color(0xFF7A5716) : const Color(0xFF3A1C0C);
    canvas.drawRRect(
      RRect.fromRectAndCorners(Rect.fromLTRB(top.left, baseC.dy, top.right, baseC.dy + 26), bottomLeft: const Radius.circular(30), bottomRight: const Radius.circular(30)),
      Paint()..color = side,
    );
    canvas.drawOval(top.shift(const Offset(0, 26)), Paint()..color = side);
    canvas.drawOval(
      top,
      Paint()
        ..shader = (noel
                ? const RadialGradient(center: Alignment(-.2, -.4), radius: .9, colors: [Color(0xFFF6DD94), Color(0xFFA77C2A)])
                : const RadialGradient(center: Alignment(-.2, -.4), radius: .9, colors: [Color(0xFF8A4A22), Color(0xFF5A2E14)]))
            .createShader(top),
    );
    canvas.drawOval(top, brassStroke..strokeWidth = 4);

    // Les pieds : celui du fond passe derrière la sphère
    const legs = [.35, 2.8, 4.71]; // angles autour de l'axe (le 3e est au fond)
    void leg(double a) {
      final t = proj(math.cos(a) * 1.04, 0, math.sin(a) * 1.04);
      final b = Offset(baseC.dx + math.cos(a) * baseW * .86, baseC.dy + math.sin(a) * baseH * .8);
      canvas.drawLine(t, b, brassStroke..strokeWidth = 11);
    }

    leg(legs[2]);

    // La sphère de verre (fond)
    final sphere = Rect.fromCircle(center: Offset(cx, cy), radius: rp * 1.02);
    canvas.drawCircle(
      sphere.center,
      sphere.width / 2,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.3, -.45),
          colors: [Colors.white.withValues(alpha: .16), Colors.white.withValues(alpha: .05), const Color(0xFF9FC4FF).withValues(alpha: .10)],
          stops: const [0, .6, 1],
        ).createShader(sphere),
    );
    // Moitié arrière du cerclage
    final ring = Rect.fromCenter(center: Offset(cx, cy), width: rp * 2.08, height: tilt * 2.08);
    canvas.drawArc(ring, math.pi, math.pi, false, brassStroke..strokeWidth = 9);

    // Le tube de sortie (dessiné après la boule qui y roule, pour qu'elle soit dedans)
    final tube = Path()
      ..moveTo(cx, cy + rp * .96)
      ..cubicTo(cx, cy + rp + h * .10, pres.dx - w * .22, pres.dy - 2, pres.dx - ballR * 1.2, pres.dy);
    final metric = tube.computeMetrics().first;

    // Petit halo sous le présentoir
    canvas.drawCircle(
      pres,
      ballR * 3.2,
      Paint()..shader = RadialGradient(colors: [const Color(0xFFFFE08A).withValues(alpha: .35), const Color(0xFFFFE08A).withValues(alpha: 0)]).createShader(Rect.fromCircle(center: pres, radius: ballR * 3.2)),
    );
    // Socle du présentoir
    canvas.drawOval(Rect.fromCenter(center: pres + Offset(0, ballR * .75), width: ballR * 3, height: ballR * 1.1), brass);

    // Les boules : de la plus lointaine à la plus proche, en un seul dessin
    final atlas = s._atlas;
    if (atlas != null) {
      final balls = s._in.values.toList()..sort((a, b) => a.z.compareTo(b.z));
      final tr = <RSTransform>[], rc = <Rect>[], co = <Color>[];
      void add(int n, Offset p, double r, double rot, double shade) {
        tr.add(RSTransform.fromComponents(rotation: rot, scale: r / _sprite, anchorX: _cell / 2, anchorY: _cell / 2, translateX: p.dx, translateY: p.dy));
        rc.add(Rect.fromLTWH(((n - 1) % 10) * _cell, ((n - 1) ~/ 10) * _cell, _cell, _cell));
        final v = (255 * shade).round().clamp(0, 255);
        co.add(Color.fromARGB(255, v, v, v));
      }

      for (final b in balls) {
        add(b.n, proj(b.x, b.y, b.z), ballR * (1 + b.z * .1), math.sin(b.sway) * .5, .62 + .38 * ((b.z + 1) / 2));
      }
      // La boule tirée : elle descend au trou, puis roule dans le tube jusqu'au présentoir
      if (s._outBall case final b?) {
        final t = s._outT - _mixS;
        if (t < _downS) {
          final k = Curves.easeInOut.transform((t / _downS).clamp(0.0, 1.0));
          final p = proj(s._fx * (1 - k), s._fy + (-1 + _rb - s._fy) * k, s._fz * (1 - k));
          add(b.n, p, ballR, 0, 1);
        } else {
          final k = Curves.easeIn.transform(((t - _downS) / _tubeS).clamp(0.0, 1.0));
          final pt = metric.getTangentForOffset(metric.length * k)?.position ?? pres;
          add(b.n, pt, ballR, k * 9, 1);
        }
      }
      final paint = Paint()..filterQuality = FilterQuality.medium;
      if (tr.isNotEmpty) canvas.drawAtlas(atlas, tr, rc, co, BlendMode.modulate, null, paint);
      // Tube de verre par-dessus
      canvas.drawPath(tube, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ballR * 2 + 10
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFCFE4FF).withValues(alpha: .14));
      canvas.drawPath(tube, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: .25));
      // La boule posée sur le présentoir
      if (s._shown case final n?) {
        canvas.drawAtlas(
          atlas,
          [RSTransform.fromComponents(rotation: 0, scale: ballR * 1.25 / _sprite, anchorX: _cell / 2, anchorY: _cell / 2, translateX: pres.dx, translateY: pres.dy - ballR * .2)],
          [Rect.fromLTWH(((n - 1) % 10) * _cell, ((n - 1) ~/ 10) * _cell, _cell, _cell)],
          null,
          null,
          null,
          paint,
        );
      }
    }
    // Bague du présentoir, devant la boule
    canvas.drawArc(Rect.fromCenter(center: pres + Offset(0, ballR * .55), width: ballR * 2.9, height: ballR * 1.0), 0, math.pi, false, brassStroke..strokeWidth = 6);

    // Les cerceaux de la cage, qui tournent
    final hoop = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..shader = brass.shader;
    for (var k = 0; k < 2; k++) {
      final hw = (math.cos(s._cage + k * math.pi / 2)).abs() * rp * 1.02;
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: hw * 2, height: rp * 2.04), hoop);
    }
    // Moitié avant du cerclage, pieds avant
    canvas.drawArc(ring, 0, math.pi, false, brassStroke..strokeWidth = 13);
    leg(legs[0]);
    leg(legs[1]);
    // Reflet et bord du verre
    final glint = Rect.fromCenter(center: Offset(cx - rp * .42, cy - rp * .5), width: rp * .7, height: rp * .45);
    canvas.drawOval(glint, Paint()..shader = RadialGradient(colors: [Colors.white.withValues(alpha: .28), Colors.white.withValues(alpha: 0)]).createShader(glint));
    canvas.drawCircle(Offset(cx, cy), rp * 1.02, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: .22));
    // Chapeau en haut, bague du trou en bas
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - rp * 1.02), width: rp * .26, height: rp * .1), const Radius.circular(6)), brass);
    // Noël : une étoile dorée au sommet
    if (noel) {
      final c = Offset(cx, cy - rp * 1.02);
      final star = Path();
      for (var i = 0; i < 10; i++) {
        final a = -math.pi / 2 + i * math.pi / 5;
        final r = (i.isEven ? 1 : .42) * rp * .14;
        final p = c + Offset(math.cos(a) * r, math.sin(a) * r);
        i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
      }
      star.close();
      canvas.drawCircle(c, rp * .24, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFE9A8).withValues(alpha: .4), const Color(0xFFFFE9A8).withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: rp * .24)));
      canvas.drawPath(star, Paint()..color = const Color(0xFFF3D58A));
      canvas.drawPath(star, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF9C7426));
    }
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy + rp * .97), width: ballR * 3, height: ballR * .9), brassStroke..strokeWidth = 5);
  }

  @override
  bool shouldRepaint(covariant _MachinePainter old) => old.s != s;
}
