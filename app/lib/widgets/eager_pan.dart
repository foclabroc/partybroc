import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Glisser qui gagne dès l'appui contre le défilement de la page (jeux au doigt)
class EagerPan extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolvePointer(event.pointer, GestureDisposition.accepted);
  }
}

/// Zone où l'on joue au doigt : appui, glissé et lâcher bruts, sans faire défiler la page
class TouchZone extends StatelessWidget {
  const TouchZone({super.key, this.onDown, this.onMove, this.onUp, required this.child});
  final void Function(Offset)? onDown, onMove, onUp;
  final Widget child;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
        gestures: {EagerPan: GestureRecognizerFactoryWithHandlers<EagerPan>(EagerPan.new, (r) => r.onUpdate = (_) {})},
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => onDown?.call(e.localPosition),
          onPointerMove: (e) => onMove?.call(e.localPosition),
          onPointerUp: (e) => onUp?.call(e.localPosition),
          onPointerCancel: (e) => onUp?.call(e.localPosition),
          child: child,
        ),
      );
}
