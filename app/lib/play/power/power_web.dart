import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Écran qui ne s'éteint pas (`pbAwake` dans web/flutter_bootstrap.js)
void keepAwake(bool on) {
  try {
    globalContext.callMethod('pbAwake'.toJS, on.toJS);
  } catch (_) {}
}

/// Un site ne peut pas régler la luminosité : la veille est seulement un écran noir
void dimScreen(bool on) {}
