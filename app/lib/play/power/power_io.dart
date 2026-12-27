import 'package:flutter/services.dart';

const _channel = MethodChannel('partybroc/share');

Future<void> _set(String method, bool on) async {
  try {
    await _channel.invokeMethod<bool>(method, {'on': on});
  } catch (_) {}
}

/// Écran qui ne s'éteint pas (true) ou réglage normal du téléphone (false)
void keepAwake(bool on) => _set('awake', on);

/// Luminosité de l'appli au minimum (true) ou celle du téléphone (false)
void dimScreen(bool on) => _set('dim', on);
