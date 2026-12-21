import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Couleurs du dessin (même nombre que côté serveur : 12)
const drawColors = <Color>[
  Color(0xFF1A1A1A), Color(0xFFFFFFFF), Color(0xFF9E9E9E), Color(0xFFE53935),
  Color(0xFFFB8C00), Color(0xFFFDD835), Color(0xFF43A047), Color(0xFF29B6F6),
  Color(0xFF1E40AF), Color(0xFF8E24AA), Color(0xFFF06292), Color(0xFF795548),
];

/// Épaisseurs proposées (en millièmes de la largeur du dessin)
const drawWidths = <int>[6, 14, 30];

class Stroke {
  Stroke(this.id, this.color, this.width, [List<int>? pts]) : pts = pts ?? [];
  final int id;
  final int color;
  final int width;
  final List<int> pts; // x0, y0, x1, y1… entre 0 et 1000
}

/// Le dessin en cours, partagé par l'écran (TV ou téléphone) et alimenté par
/// les messages « draw » du serveur. Un seul dessin à la fois.
class DrawBoard extends ChangeNotifier {
  static final instance = DrawBoard();

  /// Duel de dessin : les deux dessins côte à côte (messages « draw » avec `b` = 0 ou 1)
  static final duel = [DrawBoard(), DrawBoard()];

  /// Message « draw » du serveur, envoyé au bon tableau
  static void route(Map<String, dynamic> m) {
    final b = (m['b'] as num?)?.toInt();
    (b != null && (b == 0 || b == 1) ? duel[b] : instance).apply(m);
  }

  /// Même demande de resynchro pour tous les tableaux
  static set syncAll(void Function() f) {
    instance.requestSync = f;
    for (final d in duel) {
      d.requestSync = f;
    }
  }

  int turn = -1;
  final List<Stroke> strokes = [];
  // Change à chaque modification qui n'est pas « des points en plus au dernier trait »
  // (le dessin des traits terminés, mis en cache, doit alors être refait)
  int version = 0;
  void Function()? requestSync;
  DateTime _lastAsk = DateTime(2000);

  void _ask() {
    if (DateTime.now().difference(_lastAsk) < const Duration(seconds: 2)) return;
    _lastAsk = DateTime.now();
    requestSync?.call();
  }

  /// Message « draw » reçu du serveur
  void apply(Map<String, dynamic> m) {
    final t = (m['turn'] as num?)?.toInt() ?? -1;
    switch (m['op']) {
      case 'clear':
        turn = t;
        strokes.clear();
        version++;
      case 'full':
        turn = t;
        strokes
          ..clear()
          ..addAll([
            for (final s in (m['strokes'] as List?) ?? const [])
              Stroke((s['s'] as num).toInt(), (s['c'] as num).toInt(), (s['w'] as num).toInt(),
                  [for (final v in s['p'] as List) (v as num).toInt()]),
          ]);
        version++;
      case 'pts':
        if (t != turn) return _ask(); // on a raté le début de ce tour
        final id = (m['s'] as num).toInt();
        var st = strokes.where((x) => x.id == id).firstOrNull;
        if (st == null) {
          st = Stroke(id, (m['c'] as num).toInt(), (m['w'] as num).toInt());
          strokes.add(st);
        } else if (st != strokes.last) {
          version++; // points ajoutés à un ancien trait (rare) : on refait le cache
        }
        st.pts.addAll([for (final v in m['p'] as List) (v as num).toInt()]);
      case 'undo':
        if (t != turn) return _ask();
        final id = (m['s'] as num).toInt();
        strokes.removeWhere((x) => x.id == id);
        version++;
      default:
        return;
    }
    notifyListeners();
  }

  /// Vérifie qu'on a bien tout le dessin (après un rechargement, une coupure…)
  void ensure(int serverTurn, int serverStrokes) {
    if (serverTurn != turn || strokes.length < serverStrokes) {
      scheduleMicrotask(_ask);
    }
  }

  // ---- côté dessinateur (traits locaux, envoyés en parallèle) ----
  void localStart(Stroke s) {
    strokes.add(s);
    notifyListeners();
  }

  void localAdd(Stroke s, int x, int y) {
    s.pts..add(x)..add(y);
    notifyListeners();
  }

  void localUndo() {
    if (strokes.isNotEmpty) strokes.removeLast();
    version++;
    notifyListeners();
  }

  void localClear() {
    strokes.clear();
    version++;
    notifyListeners();
  }
}

/// Dessine le tableau. Les traits terminés sont gardés dans une image (cache) : à chaque
/// paquet de points reçu, seul le dernier trait est redessiné (avant : tout le dessin,
/// 20 fois par seconde, ce qui faisait ramer la TV).
class DrawPainter extends CustomPainter {
  DrawPainter(this.board) : super(repaint: board);
  final DrawBoard board;

  ui.Picture? _cache;
  int _cacheVersion = -1, _cacheCount = -1;
  Size _cacheSize = Size.zero;

  static void _stroke(Canvas canvas, Stroke s, double k) {
    if (s.pts.length < 2) return;
    final paint = Paint()
      ..color = drawColors[s.color % drawColors.length]
      ..strokeWidth = math.max(1.5, s.width * k)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    if (s.pts.length == 2) {
      canvas.drawCircle(Offset(s.pts[0] * k, s.pts[1] * k), paint.strokeWidth / 2, paint..style = PaintingStyle.fill);
      return;
    }
    final path = Path()..moveTo(s.pts[0] * k, s.pts[1] * k);
    for (var i = 2; i + 1 < s.pts.length; i += 2) {
      path.lineTo(s.pts[i] * k, s.pts[i + 1] * k);
    }
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 1000;
    final strokes = board.strokes;
    final done = strokes.isEmpty ? 0 : strokes.length - 1; // tous sauf le dernier
    if (_cache == null || _cacheVersion != board.version || _cacheCount != done || _cacheSize != size) {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(Offset.zero & size, Paint()..color = Colors.white);
      for (var i = 0; i < done; i++) {
        _stroke(c, strokes[i], k);
      }
      _cache?.dispose();
      _cache = rec.endRecording();
      _cacheVersion = board.version;
      _cacheCount = done;
      _cacheSize = size;
    }
    canvas.drawPicture(_cache!);
    if (strokes.isNotEmpty) _stroke(canvas, strokes.last, k);
  }

  @override
  bool shouldRepaint(DrawPainter old) => old.board != board;
}

/// Le dessin affiché (TV ou téléphone des devineurs)
class DrawView extends StatelessWidget {
  const DrawView({super.key, this.radius = 24, this.board});
  final double radius;
  final DrawBoard? board; // par défaut : le dessin unique (Dessin à deviner)

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: RepaintBoundary(child: CustomPaint(painter: DrawPainter(board ?? DrawBoard.instance), size: Size.infinite)),
        ),
      );
}

/// La zone de dessin du dessinateur : trace localement et envoie les points
/// au serveur par petits paquets (toutes les 50 ms).
class DrawPad extends StatefulWidget {
  const DrawPad({super.key, required this.color, required this.width, required this.send, this.board});
  final DrawBoard? board;
  final int color;
  final int width;
  final void Function(Map<String, dynamic> m) send;

  @override
  State<DrawPad> createState() => _DrawPadState();
}

class _DrawPadState extends State<DrawPad> {
  late final _board = widget.board ?? DrawBoard.instance;
  int _nextId = DateTime.now().millisecondsSinceEpoch % 1000000;
  Stroke? _cur;
  final List<int> _pending = [];
  Timer? _flush;

  @override
  void initState() {
    super.initState();
    _flush = Timer.periodic(const Duration(milliseconds: 50), (_) => _send());
  }

  @override
  void dispose() {
    _send();
    _flush?.cancel();
    super.dispose();
  }

  void _send() {
    final s = _cur;
    if (s == null || _pending.isEmpty) return;
    widget.send({'t': 'drw_stroke', 's': s.id, 'c': s.color, 'w': s.width, 'p': List<int>.of(_pending)});
    _pending.clear();
  }

  (int, int) _pt(Offset local, double side) =>
      ((local.dx / side * 1000).round().clamp(0, 1000), (local.dy / side * 1000).round().clamp(0, 1000));

  double _side = 1;

  void _onStart(DragStartDetails d) {
    _send();
    final (x, y) = _pt(d.localPosition, _side);
    _cur = Stroke(_nextId++, widget.color, widget.width);
    _board.localStart(_cur!);
    _board.localAdd(_cur!, x, y);
    _pending..add(x)..add(y);
  }

  void _onUpdate(DragUpdateDetails d) {
    final s = _cur;
    if (s == null) return;
    final (x, y) = _pt(d.localPosition, _side);
    // On saute les points trop proches (moins de données à envoyer)
    final n = s.pts.length;
    if (n >= 2 && (s.pts[n - 2] - x).abs() + (s.pts[n - 1] - y).abs() < 4) return;
    _board.localAdd(s, x, y);
    _pending..add(x)..add(y);
  }

  void _onEnd(DragEndDetails _) {
    _send();
    _cur = null;
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, c) {
        _side = c.maxWidth;
        return ClipRRect(
          borderRadius: BorderRadius.circular(18),
          // Glisser « gourmand » : le trait est à nous dès que le doigt touche le carré. Avec un
          // GestureDetector normal, la page qui défile (écran trop court, salon permanent) gagnait
          // les gestes verticaux avant le dessin : impossible de dessiner sur certains téléphones.
          child: RawGestureDetector(
            gestures: {
              _EagerPan: GestureRecognizerFactoryWithHandlers<_EagerPan>(
                () => _EagerPan(),
                (r) => r
                  ..dragStartBehavior = DragStartBehavior.down
                  ..onStart = _onStart
                  ..onUpdate = _onUpdate
                  ..onEnd = _onEnd,
              ),
            },
            child: RepaintBoundary(child: CustomPaint(painter: DrawPainter(_board), size: Size.infinite)),
          ),
        );
      }),
    );
  }
}

// Glisser qui gagne tout de suite (dès l'appui) contre le défilement de la page.
class _EagerPan extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolvePointer(event.pointer, GestureDisposition.accepted);
  }
}
