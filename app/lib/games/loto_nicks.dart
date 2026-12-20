import 'package:flutter/material.dart';

import '../theme.dart';
import 'loto_ui.dart';

/// Expressions des 90 numéros du Loto d'un salon permanent, reçues du serveur
/// (`loto_nicks {list: [{n, text, def, custom}]}`, rangées par `play_screen.dart`).
class LotoNicks {
  static final list = ValueNotifier<List<Map<String, dynamic>>?>(null);
}

/// Page de l'hôte d'un salon permanent : modifier l'expression annoncée après chaque numéro.
/// Enregistré dès qu'on quitte la case (ou « OK » du clavier).
class LotoNicksPage extends StatefulWidget {
  const LotoNicksPage({super.key, required this.send});
  final void Function(Map<String, dynamic>) send;

  @override
  State<LotoNicksPage> createState() => _LotoNicksPageState();
}

class _LotoNicksPageState extends State<LotoNicksPage> {
  final _ctl = <int, TextEditingController>{};
  final _focus = <int, FocusNode>{};

  @override
  void initState() {
    super.initState();
    LotoNicks.list.value = null;
    widget.send({'t': 'loto_nicks'});
    LotoNicks.list.addListener(_sync);
  }

  @override
  void dispose() {
    LotoNicks.list.removeListener(_sync);
    for (final c in _ctl.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  // Liste reçue : on met à jour les cases, sauf celle qu'on est en train d'écrire
  void _sync() {
    for (final r in LotoNicks.list.value ?? const <Map<String, dynamic>>[]) {
      final n = (r['n'] as num).toInt();
      final c = _ctl[n];
      if (c != null && !(_focus[n]?.hasFocus ?? false) && c.text != r['text']) c.text = r['text'] as String? ?? '';
    }
    if (mounted) setState(() {});
  }

  void _save(Map<String, dynamic> r) {
    final n = (r['n'] as num).toInt();
    final text = _ctl[n]!.text.trim();
    if (text == (r['text'] as String? ?? '')) return;
    // Retour au texte par défaut = annonce enregistrée complète
    widget.send(text == (r['def'] as String? ?? '') ? {'t': 'loto_nick_set', 'n': n, 'reset': true} : {'t': 'loto_nick_set', 'n': n, 'text': text});
  }

  @override
  Widget build(BuildContext context) {
    final list = LotoNicks.list.value;
    final changed = list?.where((r) => r['custom'] == true).length ?? 0;
    return Scaffold(
      backgroundColor: Pb.bg,
      appBar: AppBar(
        backgroundColor: Pb.bg2,
        foregroundColor: Pb.text,
        title: Text('Expressions du Loto', style: Pb.t(20, weight: 700)),
      ),
      body: list == null
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
              itemCount: list.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Ce qui est dit après chaque numéro (« Le 25 ! Noël ! »). Laisse vide pour aucune expression. '
                      'Les expressions modifiées sont lues par la voix de la TV, juste après le numéro.'
                      '${changed > 0 ? '\n$changed modifiée${changed > 1 ? 's' : ''}.' : ''}',
                      style: Pb.t(14, color: Pb.muted),
                    ),
                  );
                }
                final r = list[i - 1];
                final n = (r['n'] as num).toInt();
                final def = r['def'] as String? ?? '';
                final custom = r['custom'] == true;
                final c = _ctl.putIfAbsent(n, () => TextEditingController(text: r['text'] as String? ?? ''));
                final f = _focus.putIfAbsent(n, () => FocusNode()..addListener(() {
                      if (!(_focus[n]?.hasFocus ?? true)) {
                        final row = LotoNicks.list.value?.firstWhere((x) => x['n'] == n, orElse: () => r);
                        if (row != null) _save(row);
                      }
                    }));
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    LotoBall(n: n, size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: c,
                        focusNode: f,
                        maxLength: 60,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _save(r),
                        style: Pb.t(16),
                        decoration: InputDecoration(
                          counterText: '',
                          isDense: true,
                          hintText: 'Aucune expression',
                          hintStyle: Pb.t(15, color: Pb.muted.withValues(alpha: .6)),
                          filled: true,
                          fillColor: custom ? Pb.cardHi : Pb.card,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: custom ? const BorderSide(color: Pb.yellow, width: 1.5) : BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    if (custom)
                      IconButton(
                        tooltip: def.isEmpty ? 'Remettre sans expression' : 'Remettre « $def »',
                        icon: const Icon(Icons.undo_rounded, color: Pb.yellow),
                        onPressed: () {
                          c.text = def;
                          widget.send({'t': 'loto_nick_set', 'n': n, 'reset': true});
                        },
                      )
                    else
                      const SizedBox(width: 48),
                  ]),
                );
              },
            ),
    );
  }
}
