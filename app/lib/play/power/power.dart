/// Batterie du téléphone : écran gardé allumé seulement quand on est dans un salon,
/// luminosité au plus bas pendant la veille (écran noir du salon, `PlayScreen`).
library;

export 'power_io.dart' if (dart.library.js_interop) 'power_web.dart';
