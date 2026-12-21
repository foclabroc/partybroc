import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/countdown.dart';
import 'common_ui.dart';
import 'dessin_ui.dart' show wordMask;

/// Mime express : un joueur mime le mot de son téléphone, les autres devinent.
/// Les propositions s'affichent sur la TV (le mimeur les voit en mimant).

// =================================================================== TV

class MimeTv extends StatelessWidget {
  const MimeTv({super.key, required this.room, required this.live});
  final RoomView room;
  final Map<String, dynamic> live;

  PlayerView? get mimer => room.player(live.s('mimer') ?? '');

  @override
  Widget build(BuildContext context) {
    final ph = live.phase;
    final Widget body = switch (ph) {
      'intro' => TvIntro(
          emoji: '🎭',
          title: 'Mime express',
          sub: '${live.i('turns')} mimes',
          rules: const [
            'Chacun son tour, un joueur mime le mot affiché sur son téléphone : sans parler ni montrer du doigt !',
            'Les autres tapent leurs réponses sur leur téléphone : plus tu trouves vite, plus tu marques.',
            'Le mimeur gagne des points pour chaque joueur qui trouve (le double avec un mot difficile).',
          ],
          live: live),
      'choose' => _choose(),
      'mime' || 'reveal' => _mime(),
      'podium' => TvPodium(room: room, live: live),
      _ => const SizedBox.shrink(),
    };
    return TvSwitcher(stepKey: ph == 'reveal' ? 'mime-${live.i('turn')}' : '$ph-${live.i('turn')}', child: body);
  }

  Widget _choose() {
    final m = mimer;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Mime ${live.i('turn') + 1} / ${live.i('turns')}', style: Pb.t(44, weight: 600, color: Pb.muted)),
        const SizedBox(height: 30),
        if (m != null) PbAvatar(size: 260, emoji: m.emoji, color: m.color, photoPath: m.photo),
        const SizedBox(height: 26),
        Text('À ${m?.name ?? '?'} de mimer !', style: Pb.t(84, weight: 700)),
        const SizedBox(height: 10),
        Text('Mets-toi devant tout le monde et choisis ton mot…', style: Pb.t(36, color: Pb.muted)),
        const SizedBox(height: 40),
        TimeCircle(endsIn: live.endsIn, duration: live.duration, size: 110),
      ]),
    );
  }

  Widget _mime() {
    final reveal = live.phase == 'reveal';
    final m = mimer;
    final found = live.pids('found').toSet();
    final guessers = [for (final pid in live.pids('guessers')) room.player(pid)].whereType<PlayerView>().toList();
    final hard = live['hard'] == true;
    return Padding(
      padding: const EdgeInsets.fromLTRB(70, 50, 70, 50),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // ---- le mimeur ----
        SizedBox(
          width: 900,
          child: Column(children: [
            const SizedBox(height: 20),
            if (m != null) PbAvatar(size: 300, emoji: m.emoji, color: m.color, photoPath: m.photo),
            const SizedBox(height: 24),
            Text(reveal ? '${m?.name ?? '?'} mimait…' : '${m?.name ?? '?'} mime !', maxLines: 1, overflow: TextOverflow.ellipsis, style: Pb.t(64, weight: 700)),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (live.s('category') != null) _chip('🏷️ ${live.s('category')}', Pb.cyan),
              if (hard) ...[const SizedBox(width: 14), _chip('🔥 Mot difficile ×2', Pb.pink)],
              if (live['teamOnly'] == true) ...[const SizedBox(width: 14), _chip('👥 Son équipe devine', Pb.yellow)],
            ]),
            const SizedBox(height: 40),
            wordMask(live.s('mask'), reveal ? 76 : 56, color: reveal ? Pb.yellow : Pb.text),
            if (!reveal && live.s('mask') != null) ...[
              const SizedBox(height: 14),
              Text(_letters(live.s('mask')!), style: Pb.t(30, color: Pb.muted)),
            ],
            const Spacer(),
            if (!reveal) TimeCircle(endsIn: live.endsIn, duration: live.duration, size: 150),
          ]),
        ),
        const SizedBox(width: 60),
        // ---- les devineurs ----
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(reveal ? 'Résultat' : 'Qui a trouvé ?', style: Pb.t(40, weight: 700)),
            const SizedBox(height: 20),
            Wrap(spacing: 14, runSpacing: 14, children: [
              for (final p in guessers)
                Stack(clipBehavior: Clip.none, children: [
                  PbAvatar(size: 76, emoji: p.emoji, color: p.color, photoPath: p.photo, dimmed: !found.contains(p.pid)),
                  if (found.contains(p.pid)) const Positioned(right: -6, bottom: -6, child: Text('✅', style: TextStyle(fontSize: 30))),
                ]),
            ]),
            const SizedBox(height: 30),
            Expanded(child: reveal ? _gains() : _feed()),
          ]),
        ),
      ]),
    );
  }

  static String _letters(String mask) {
    final words = mask.split(RegExp(r'[\s’\x27-]+')).where((w) => w.isNotEmpty).toList();
    final n = RegExp(r'_').allMatches(mask).length;
    return words.length > 1 ? '${words.length} mots · $n lettres' : '$n lettres';
  }

  Widget _chip(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        decoration: BoxDecoration(color: c.withValues(alpha: .16), borderRadius: BorderRadius.circular(30), border: Border.all(color: c.withValues(alpha: .6), width: 2)),
        child: Text(t, style: Pb.t(28, weight: 700, color: c)),
      );

  Widget _feed() {
    final feed = live.maps('feed');
    if (feed.isEmpty) return Text('Tapez vos réponses sur votre téléphone !', style: Pb.t(34, color: Pb.muted));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
      for (final f in feed)
        if (room.player(f['pid'] as String) case final p?)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              PbAvatar(size: 48, emoji: p.emoji, color: p.color, photoPath: p.photo),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  f['found'] == true ? '${p.name} a trouvé ! 🎉' : '${p.name} : ${f['text']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Pb.t(36, weight: f['found'] == true ? 700 : 500, color: f['found'] == true ? Pb.green : Pb.text),
                ),
              ),
            ]),
          ),
    ]);
  }

  Widget _gains() {
    final winners = live.ranking.where((r) => r.gain > 0).toList()..sort((a, b) => b.gain - a.gain);
    if (winners.isEmpty) return Text('Personne n’a trouvé 😅', style: Pb.t(40, color: Pb.muted));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final r in winners.take(7))
        if (room.player(r.pid) case final p?)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              PbAvatar(size: 56, emoji: p.emoji, color: p.color, photoPath: p.photo),
              const SizedBox(width: 14),
              Expanded(child: Text(r.pid == live.s('mimer') ? '${p.name} (mimeur)' : p.name, style: Pb.t(36, weight: 600))),
              Text('+${Pb.pts(r.gain)}', style: Pb.t(40, weight: 700, color: Pb.green)),
            ]),
          ),
    ]);
  }
}

// =================================================================== téléphone

class MimePlay extends StatefulWidget {
  const MimePlay({super.key, required this.room, required this.live, required this.you, required this.isHost, required this.send});
  final RoomView room;
  final Map<String, dynamic> live;
  final Map<String, dynamic>? you;
  final bool isHost;
  final void Function(Map<String, dynamic>) send;

  @override
  State<MimePlay> createState() => _MimePlayState();
}

class _MimePlayState extends State<MimePlay> {
  final _guess = TextEditingController();
  final _focus = FocusNode();
  final List<String> _mine = [];
  int _turn = -1;

  Map<String, dynamic> get live => widget.live;
  Map<String, dynamic>? get you => widget.you;

  void _g(Map<String, dynamic> m) => widget.send({'t': 'game_msg', 'm': m});

  @override
  void didUpdateWidget(MimePlay old) {
    super.didUpdateWidget(old);
    if (live.i('turn') != _turn) {
      _turn = live.i('turn');
      _mine.clear();
      _guess.clear();
    }
  }

  @override
  void dispose() {
    _guess.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _sendGuess() {
    final t = _guess.text.trim();
    if (t.isEmpty) return;
    _g({'t': 'mim_guess', 'text': t});
    setState(() {
      _mine.insert(0, t);
      if (_mine.length > 4) _mine.removeLast();
    });
    _guess.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final ph = live.phase;
    final mimer = you.yb('mimer');
    final mName = widget.room.player(live.s('mimer') ?? '')?.name ?? '?';
    final Widget body = switch (ph) {
      'intro' => const PhoneCenter(emoji: '🎭', title: 'Mime express', sub: 'Sans parler ni montrer du doigt !'),
      'choose' => mimer ? _choose() : PhoneCenter(emoji: '🎭', title: 'À $mName de mimer !', sub: 'Il choisit son mot…'),
      'mime' => mimer ? _mimeView() : _guessView(mName),
      'reveal' => PhoneCenter(
          emoji: (you.yi('gain') ?? 0) > 0 ? '🎉' : '🎭',
          title: 'C’était « ${live.s('word') ?? ''} »',
          color: Pb.yellow,
          extra: (you.yi('gain') ?? 0) > 0 ? Text('+${Pb.pts(you.yi('gain')!)}', style: Pb.t(46, weight: 700, color: Pb.green)) : null,
          sub: '${Pb.pts(you.yi('score') ?? 0)} points au total'),
      'podium' => phoneRank(you),
      _ => const SizedBox.shrink(),
    };
    return PhoneGameFrame(stepKey: '$ph-${live.i('turn')}-$mimer', isHost: widget.isHost, phase: ph, send: widget.send, child: body);
  }

  Widget _choose() {
    final choices = [for (final c in (you?['choices'] as List?) ?? const []) c as Map];
    return ListView(padding: const EdgeInsets.fromLTRB(20, 50, 20, 20), children: [
      Text('À toi de mimer ! 🎭', textAlign: TextAlign.center, style: Pb.t(28, weight: 700)),
      const SizedBox(height: 6),
      Text('Choisis ton mot, sans le montrer !', textAlign: TextAlign.center, style: Pb.t(18, color: Pb.muted)),
      const SizedBox(height: 10),
      TimeBar(endsIn: live.endsIn, duration: live.duration, height: 8),
      const SizedBox(height: 20),
      for (var i = 0; i < choices.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: choices[i]['hard'] == true ? Pb.pink : Pb.green,
              minimumSize: const Size.fromHeight(96),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () {
              HapticFeedback.mediumImpact();
              _g({'t': 'mim_choose', 'i': i});
            },
            child: Column(children: [
              Text(choices[i]['hard'] == true ? '🔥 Difficile · points ×2' : '🙂 Facile',
                  style: Pb.t(15, weight: 600, color: choices[i]['hard'] == true ? Colors.white : Pb.bg)),
              const SizedBox(height: 2),
              Text('${choices[i]['word']}',
                  textAlign: TextAlign.center, style: Pb.t(26, weight: 700, color: choices[i]['hard'] == true ? Colors.white : Pb.bg)),
              Text('${choices[i]['category']}', style: Pb.t(14, color: choices[i]['hard'] == true ? Colors.white70 : Pb.bg.withValues(alpha: .7))),
            ]),
          ),
        ),
    ]);
  }

  Widget _mimeView() {
    final found = live.pids('found').length;
    final total = live.pids('guessers').length;
    final feed = live.maps('feed').reversed.take(5).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 44, 16, 16), children: [
      TimeBar(endsIn: live.endsIn, duration: live.duration, height: 10),
      const SizedBox(height: 18),
      Text('Mime :', textAlign: TextAlign.center, style: Pb.t(18, color: Pb.muted)),
      Text(you.ys('word') ?? '', textAlign: TextAlign.center, style: Pb.t(40, weight: 700, color: Pb.yellow, height: 1.15)),
      const SizedBox(height: 6),
      Text('${live.s('category') ?? ''}${live['hard'] == true ? ' · difficile ×2' : ''}', textAlign: TextAlign.center, style: Pb.t(16, color: Pb.muted)),
      const SizedBox(height: 10),
      Text('Sans parler ni montrer du doigt 🤫', textAlign: TextAlign.center, style: Pb.t(16, weight: 600)),
      const SizedBox(height: 20),
      Text('$found / $total ont trouvé', textAlign: TextAlign.center, style: Pb.t(24, weight: 700, color: found > 0 ? Pb.green : Pb.text)),
      const SizedBox(height: 14),
      for (final f in feed)
        if (widget.room.player(f['pid'] as String) case final p?)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              f['found'] == true ? '✅ ${p.name} a trouvé !' : '${p.name} : ${f['text']}',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Pb.t(18, weight: f['found'] == true ? 700 : 500, color: f['found'] == true ? Pb.green : Pb.muted),
            ),
          ),
      const SizedBox(height: 16),
      if (you.yb('canPass'))
        SizedBox(
          height: 54,
          child: OutlinedButton.icon(
            onPressed: () {
              HapticFeedback.selectionClick();
              _g({'t': 'mim_pass'});
            },
            icon: const Icon(Icons.skip_next_rounded),
            label: const Text('Trop dur : un autre mot (une fois)'),
          ),
        ),
    ]);
  }

  Widget _guessView(String mName) {
    final found = you.yb('found');
    if (!you.yb('guesser') && !found) {
      return PhoneCenter(emoji: '👀', title: '$mName mime', sub: 'Cette fois, c’est son équipe qui devine. Regarde bien !');
    }
    return ListView(padding: const EdgeInsets.fromLTRB(14, 44, 14, 14), children: [
      Row(children: [
        Expanded(child: Text('$mName mime… regarde-le !', style: Pb.t(18, weight: 600))),
        SizedBox(width: 90, child: TimeBar(endsIn: live.endsIn, duration: live.duration, height: 8)),
      ]),
      const SizedBox(height: 10),
      if (live.s('category') != null) Text('🏷️ ${live.s('category')}${live['hard'] == true ? ' · mot difficile' : ''}', style: Pb.t(17, color: Pb.cyan)),
      const SizedBox(height: 16),
      wordMask(found ? you.ys('word') : live.s('mask'), 24, color: found ? Pb.green : Pb.text),
      const SizedBox(height: 20),
      if (found)
        Text('Bravo, tu as trouvé ! 🎉', textAlign: TextAlign.center, style: Pb.t(22, weight: 700, color: Pb.green))
      else ...[
        Row(children: [
          Expanded(
            child: TextField(
              controller: _guess,
              focusNode: _focus,
              maxLength: 40,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendGuess(),
              style: Pb.t(20, weight: 600),
              decoration: const InputDecoration(hintText: 'Ta réponse…', counterText: ''),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: _sendGuess, icon: const Icon(Icons.send_rounded), style: IconButton.styleFrom(backgroundColor: Pb.pink)),
        ]),
        const SizedBox(height: 8),
        Text('Pas besoin des petits mots : « ski » suffit pour « faire du ski ».', style: Pb.t(14, color: Pb.muted)),
        const SizedBox(height: 8),
        for (final m in _mine) Text('✗ $m', style: Pb.t(16, color: Pb.muted)),
      ],
    ]);
  }
}
