import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/countdown.dart';
import 'common_ui.dart';

const _lead = 'Selon vous…';

/// « Selon vous, qui… ? » sur la TV
class QdnTv extends StatelessWidget {
  const QdnTv({super.key, required this.room, required this.live});
  final RoomView room;
  final Map<String, dynamic> live;

  @override
  Widget build(BuildContext context) {
    final ph = live.phase;
    final Widget body = switch (ph) {
      'intro' => TvIntro(
          emoji: '👀',
          title: 'Selon vous, qui… ?',
          sub: '${live.i('count')} questions',
          rules: const [
            'Vote en secret sur ton téléphone. +100 si tu votes comme la majorité !',
            'Tu penses être le plus désigné ? Parie « Ce sera moi ! » : +150 si oui, −50 sinon.',
          ],
          live: live),
      'write' => _write(),
      'vote' || 'count' => _round(),
      'reveal' => _reveal(),
      'titres' => _titles(),
      'podium' => TvPodium(room: room, live: live),
      _ => const SizedBox.shrink(),
    };
    return TvSwitcher(stepKey: '${ph == 'count' ? 'vote' : ph}-${live.i('index')}', child: body);
  }

  Widget _write() => Padding(
        padding: const EdgeInsets.fromLTRB(80, 60, 80, 50),
        child: Column(children: [
          const Spacer(),
          const Text('✍️', style: TextStyle(fontSize: 150)),
          Text('Inventez une question !', style: Pb.t(90, weight: 700)),
          const SizedBox(height: 16),
          Text('Sur votre téléphone, finissez la phrase « Selon vous, qui… ? »', textAlign: TextAlign.center, style: Pb.t(44, color: Pb.muted)),
          const SizedBox(height: 8),
          Text('Personne ne saura qui l’a écrite 🤫', style: Pb.t(44, weight: 600, color: Pb.yellow)),
          const Spacer(),
          TimeBar(endsIn: live.endsIn, duration: live.duration, height: 16),
          const SizedBox(height: 26),
          SizedBox(height: 90, child: TvWhoDone(room: room, done: live.pids('done').toSet(), label: 'ont écrit')),
        ]),
      );

  Widget _question(double size) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_lead, textAlign: TextAlign.center, style: Pb.t(44, weight: 500, color: Pb.muted)),
        const SizedBox(height: 6),
        SizedBox(
          height: size * 1.25,
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(live.s('prompt') ?? '', style: Pb.t(size, weight: 700, height: 1.1))),
        ),
      ]);

  Widget _round() {
    final counting = live.phase == 'count';
    return Padding(
      padding: const EdgeInsets.fromLTRB(80, 50, 80, 50),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TvHeader(label: 'Question', index: live.i('index'), count: live.i('count'), live: counting ? null : live),
        const SizedBox(height: 20),
        _question(88),
        const SizedBox(height: 24),
        Expanded(child: counting ? _Count(key: ValueKey('count-${live.i('index')}'), room: room, live: live) : _candidates()),
        if (counting)
          SizedBox(height: 136, child: Center(child: Text('Les votes tombent… 🥁', style: Pb.t(48, weight: 600, color: Pb.yellow))))
        else ...[
          TimeBar(endsIn: live.endsIn, duration: live.duration, height: 16),
          const SizedBox(height: 30),
          SizedBox(height: 90, child: TvWhoDone(room: room, done: live.pids('voted').toSet(), label: 'ont voté')),
        ],
      ]),
    );
  }

  // Pendant le vote : tous les joueurs, sans indiquer qui a reçu des voix
  Widget _candidates() {
    final players = room.players.where((p) => p.connected).toList();
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 1760,
          child: Wrap(spacing: 44, runSpacing: 28, alignment: WrapAlignment.center, children: [
            for (final p in players)
              Column(mainAxisSize: MainAxisSize.min, children: [
                PbAvatar(size: players.length > 6 ? 130 : 170, emoji: p.emoji, color: p.color, photoPath: p.photo),
                const SizedBox(height: 10),
                Text(p.name, style: Pb.t(34, weight: 600)),
              ]),
          ]),
        ),
      ),
    );
  }

  Widget _reveal() {
    final tally = live.maps('tally');
    final winners = [for (final w in live.pids('winners')) ?room.player(w)];
    final others = [for (final t in tally) if (!live.pids('winners').contains(t['pid'])) t];
    final bets = live.maps('bets');
    int votes(String pid) => (tally.where((t) => t['pid'] == pid).firstOrNull?['count'] as num?)?.toInt() ?? 0;
    String nv(int n) => '$n vote${n > 1 ? 's' : ''}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(80, 50, 80, 50),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TvHeader(label: 'Question', index: live.i('index'), count: live.i('count')),
        _question(66),
        const SizedBox(height: 16),
        Expanded(
          child: winners.isEmpty
              ? Center(child: Text('Personne n’a voté… 🦗', style: Pb.t(54, weight: 600, color: Pb.muted)))
              : Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: .4, end: 1),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.elasticOut,
                      builder: (_, v, child) => Transform.scale(scale: v, child: child),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final p in winners)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 36),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              const Text('👑', style: TextStyle(fontSize: 90, height: 1)),
                              PbAvatar(size: winners.length > 2 ? 230 : 300, emoji: p.emoji, color: p.color, photoPath: p.photo),
                              const SizedBox(height: 10),
                              Text(p.name, style: Pb.t(68, weight: 700)),
                              Text(nv(votes(p.pid)), style: Pb.t(42, weight: 600, color: Pb.yellow)),
                            ]),
                          ),
                      ]),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 14),
        if (others.isNotEmpty)
          SizedBox(
            height: 76,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                for (final t in others)
                  if (room.player(t['pid'] as String) case final p?)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(children: [
                        PbAvatar(size: 64, emoji: p.emoji, color: p.color, photoPath: p.photo),
                        const SizedBox(width: 12),
                        Text('${p.name} · ${nv((t['count'] as num).toInt())}', style: Pb.t(34, weight: 600, color: Pb.muted)),
                      ]),
                    ),
              ]),
            ),
          ),
        if (bets.isNotEmpty)
          SizedBox(
            height: 60,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                for (final b in bets)
                  if (room.player(b['pid'] as String) case final p?)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Text(b['ok'] == true ? '😎 ${p.name} l’avait parié !' : '😅 ${p.name} a perdu son pari',
                          style: Pb.t(34, weight: 600, color: b['ok'] == true ? Pb.green : Pb.pink)),
                    ),
              ]),
            ),
          ),
        const SizedBox(height: 10),
        SizedBox(height: 90, child: TvGains(room: room, ranking: live.ranking)),
      ]),
    );
  }

  // Bilan : qui a eu quel titre
  Widget _titles() {
    final titles = live.maps('titles');
    final cols = titles.length <= 4 ? 2 : (titles.length <= 9 ? 3 : 4);
    const gap = 22.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(80, 46, 80, 46),
      child: Column(children: [
        Text('🏅 Vos titres de la partie', style: Pb.t(76, weight: 700)),
        const SizedBox(height: 26),
        Expanded(
          child: LayoutBuilder(builder: (_, box) {
            final w = (box.maxWidth - gap * (cols - 1)) / cols;
            final rows = (titles.length / cols).ceil();
            final h = ((box.maxHeight - gap * (rows - 1)) / rows).clamp(120.0, 230.0);
            return Center(
              child: Wrap(spacing: gap, runSpacing: gap, alignment: WrapAlignment.center, children: [
                for (final (i, t) in titles.indexed)
                  _TitleCard(width: w, height: h, delay: i * 350, label: t['label'] as String? ?? '', players: [for (final p in t.pids('pids')) ?room.player(p)]),
              ]),
            );
          }),
        ),
      ]),
    );
  }
}

class _TitleCard extends StatelessWidget {
  const _TitleCard({required this.width, required this.height, required this.delay, required this.label, required this.players});
  final double width, height;
  final int delay;
  final String label;
  final List<PlayerView> players;

  @override
  Widget build(BuildContext context) {
    final total = 450 + delay;
    final names = players.length > 3 ? '${players.length} ex æquo' : players.map((p) => p.name).join(' et ');
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutBack),
      builder: (_, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: .7 + .3 * v, child: child)),
      child: Container(
        width: width,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(color: Pb.card, borderRadius: BorderRadius.circular(30)),
        child: Row(children: [
          if (players.isNotEmpty) PbAvatar(size: (height - 50).clamp(70.0, 130.0), emoji: players.first.emoji, color: players.first.color, photoPath: players.first.photo),
          const SizedBox(width: 20),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(names, maxLines: 1, overflow: TextOverflow.ellipsis, style: Pb.t(38, weight: 700, color: Pb.yellow)),
              Flexible(child: Text(label, maxLines: height > 170 ? 3 : 2, overflow: TextOverflow.ellipsis, style: Pb.t(30, weight: 600, height: 1.15))),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Dépouillement : les voix s'empilent une par une au-dessus des joueurs
class _Count extends StatefulWidget {
  const _Count({super.key, required this.room, required this.live});
  final RoomView room;
  final Map<String, dynamic> live;

  @override
  State<_Count> createState() => _CountState();
}

class _CountState extends State<_Count> {
  late final _drops = widget.live.pids('drops');
  int _n = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    // Écran arrivé en cours de route : on rattrape les voix déjà tombées
    final start = widget.live.i('startMs'), step = widget.live.i('stepMs', 500);
    final late = widget.live.duration - widget.live.endsIn;
    _n = late < start ? 0 : ((late - start) ~/ step + 1).clamp(0, _drops.length);
    _wait(start + _n * step - late, step);
  }

  void _wait(int ms, int step) {
    if (_n >= _drops.length) return;
    _t = Timer(Duration(milliseconds: ms < 0 ? 0 : ms), () {
      if (!mounted) return;
      setState(() => _n++);
      _wait(step, step);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final players = widget.room.players.where((p) => p.connected || _drops.contains(p.pid)).toList();
    final counts = <String, int>{};
    for (final d in _drops.take(_n)) {
      counts[d] = (counts[d] ?? 0) + 1;
    }
    final last = _n > 0 ? _drops[_n - 1] : null;
    return LayoutBuilder(builder: (_, box) {
      final n = players.isEmpty ? 1 : players.length;
      final w = (box.maxWidth / n).clamp(80.0, 230.0);
      final av = (w - 24).clamp(60.0, 140.0);
      final unit = ((box.maxHeight - av - 120) / (_drops.length.clamp(3, 15))).clamp(8.0, 60.0);
      return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final p in players)
          SizedBox(
            width: w,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if ((counts[p.pid] ?? 0) > 0) Text('${counts[p.pid]}', style: Pb.t(44, weight: 700, color: p.pid == last ? Pb.yellow : Pb.text)),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                width: av * .7,
                height: unit * (counts[p.pid] ?? 0),
                decoration: BoxDecoration(color: Pb.playerColor(p.color), borderRadius: const BorderRadius.vertical(top: Radius.circular(14))),
              ),
              const SizedBox(height: 8),
              PbAvatar(size: av, emoji: p.emoji, color: p.color, photoPath: p.photo),
              const SizedBox(height: 6),
              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Pb.t(n > 9 ? 24 : 32, weight: 600)),
            ]),
          ),
      ]);
    });
  }
}

/// « Selon vous, qui… ? » sur le téléphone
class QdnPlay extends StatefulWidget {
  const QdnPlay({super.key, required this.room, required this.live, required this.you, required this.myPid, required this.isHost, required this.send});
  final RoomView room;
  final Map<String, dynamic> live;
  final Map<String, dynamic>? you;
  final String? myPid;
  final bool isHost;
  final void Function(Map<String, dynamic>) send;

  @override
  State<QdnPlay> createState() => _QdnPlayState();
}

class _QdnPlayState extends State<QdnPlay> {
  RoomView get room => widget.room;
  Map<String, dynamic> get live => widget.live;
  Map<String, dynamic>? get you => widget.you;
  String? get myPid => widget.myPid;

  int _betFor = -1; // question pour laquelle « Ce sera moi ! » est coché

  @override
  Widget build(BuildContext context) {
    final ph = live.phase;
    final Widget body = switch (ph) {
      'intro' => const PhoneCenter(emoji: '👀', title: 'Selon vous, qui… ?', sub: 'Regarde la question sur la TV et vote ici pour un joueur. Personne ne saura pour qui tu as voté.'),
      'write' => _QdnWrite(you: you, live: live, send: widget.send),
      'vote' => _vote(),
      'count' => const PhoneCenter(emoji: '🥁', title: 'Les votes tombent…', sub: 'Regarde la TV !'),
      'reveal' => _reveal(),
      'titres' => _titles(),
      'podium' => phoneRank(you),
      _ => const SizedBox.shrink(),
    };
    return PhoneGameFrame(
      stepKey: '$ph-${live.i('index')}',
      isHost: widget.isHost,
      phase: ph,
      send: widget.send,
      hostActions: ph == 'vote' ? const [(label: 'Écarter cette question', icon: Icons.block_rounded, msg: {'t': 'qdn_drop'})] : const [],
      child: body,
    );
  }

  Widget _vote() {
    final voted = you.ys('vote');
    final bet = voted != null ? you.yb('bet') : _betFor == live.i('index');
    final others = room.players.where((p) => p.pid != myPid).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 44, 16, 16), children: [
      TimeBar(endsIn: live.endsIn, duration: live.duration, height: 8),
      const SizedBox(height: 12),
      Text(_lead, textAlign: TextAlign.center, style: Pb.t(16, color: Pb.muted)),
      Text(live.s('prompt') ?? '', textAlign: TextAlign.center, style: Pb.t(23, weight: 700, height: 1.15)),
      const SizedBox(height: 12),
      if (voted != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(bet ? 'Vote et pari envoyés ! Regarde la TV 📺' : 'Vote envoyé ! Regarde la TV 📺', textAlign: TextAlign.center, style: Pb.t(17, weight: 600, color: Pb.green)),
        )
      else ...[
        Material(
          color: bet ? Pb.yellow : Pb.card,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _betFor = bet ? -1 : live.i('index'));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(children: [
                Icon(bet ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: bet ? Pb.bg : Pb.muted),
                const SizedBox(width: 10),
                Expanded(child: Text('Je parie : ce sera moi !', style: Pb.t(17, weight: 700, color: bet ? Pb.bg : Pb.text))),
                Text('+150 / −50', style: Pb.t(15, weight: 600, color: bet ? Pb.bg : Pb.muted)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text('Puis vote pour quelqu’un :', textAlign: TextAlign.center, style: Pb.t(15, color: Pb.muted)),
        const SizedBox(height: 8),
      ],
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.15,
        children: [
          for (final p in others)
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: voted != null && voted != p.pid ? .3 : 1,
              child: Material(
                color: voted == p.pid ? Pb.cardHi : Pb.card,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: voted != null
                      ? null
                      : () {
                          HapticFeedback.heavyImpact();
                          widget.send({'t': 'game_msg', 'm': {'t': 'qdn_vote', 'r': live.i('index'), 'pid': p.pid, if (bet) 'me': true}});
                        },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: voted == p.pid ? Pb.pink : Colors.transparent, width: 3),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      PbAvatar(size: 70, emoji: p.emoji, color: p.color, photoPath: p.photo),
                      const SizedBox(height: 8),
                      Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Pb.t(18, weight: 600)),
                    ]),
                  ),
                ),
              ),
            ),
        ],
      ),
    ]);
  }

  Widget _reveal() {
    final winners = live.pids('winners');
    final names = [for (final w in winners) room.player(w)?.name ?? '?'];
    final me = winners.contains(myPid);
    final g = you.yi('gain') ?? 0;
    final lost = you.yb('bet') && !me;
    return PhoneCenter(
      emoji: me ? '🙈' : (g > 0 ? '🎯' : '🤷'),
      title: winners.isEmpty ? 'Personne n’a voté' : (me ? 'C’est toi !' : 'Le groupe a choisi ${names.join(' et ')}'),
      color: me ? Pb.yellow : Pb.text,
      extra: g != 0 ? Text(g > 0 ? '+${Pb.pts(g)}' : '−${Pb.pts(-g)}', style: Pb.t(46, weight: 700, color: g > 0 ? Pb.green : Pb.pink)) : null,
      sub: '${me && you.yb('bet') ? 'Pari gagné ! 😎\n' : (lost ? 'Pari perdu 😅\n' : '')}${Pb.pts(you.yi('score') ?? 0)} points au total',
    );
  }

  Widget _titles() {
    final mine = [for (final t in live.maps('titles')) if (t.pids('pids').contains(myPid)) t['label'] as String? ?? ''];
    if (mine.isEmpty) return const PhoneCenter(emoji: '😇', title: 'Aucun titre pour toi', sub: 'Tu as su rester discret !');
    return PhoneCenter(
      emoji: '🏅',
      title: mine.length == 1 ? 'Ton titre' : 'Tes ${mine.length} titres',
      extra: Column(children: [for (final t in mine) Padding(padding: const EdgeInsets.only(top: 6), child: Text(t, textAlign: TextAlign.center, style: Pb.t(21, weight: 700, color: Pb.yellow)))]),
      sub: 'Selon les autres joueurs…',
    );
  }
}

/// « Selon vous, qui… » : chacun peut écrire une question
class _QdnWrite extends StatefulWidget {
  const _QdnWrite({required this.you, required this.live, required this.send});
  final Map<String, dynamic>? you;
  final Map<String, dynamic> live;
  final void Function(Map<String, dynamic>) send;

  @override
  State<_QdnWrite> createState() => _QdnWriteState();
}

class _QdnWriteState extends State<_QdnWrite> {
  late final _c = TextEditingController(text: widget.you.ys('text') ?? '');
  String? _last; // texte tapé au dernier envoi

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _send() {
    final t = _c.text.trim();
    if (t.characters.length < 5) return;
    HapticFeedback.mediumImpact();
    widget.send({'t': 'game_msg', 'm': {'t': 'qdn_write', 'text': t}});
    setState(() => _last = t);
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final sent = widget.you.ys('text');
    final same = sent != null && (_c.text.trim() == _last || _c.text.trim() == sent);
    final ok = _c.text.trim().characters.length >= 5;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 46, 16, 16), children: [
      TimeBar(endsIn: widget.live.endsIn, duration: widget.live.duration, height: 8),
      const SizedBox(height: 16),
      Text('Invente une question', textAlign: TextAlign.center, style: Pb.t(26, weight: 700)),
      Text('Personne ne saura que c’est toi 🤫', textAlign: TextAlign.center, style: Pb.t(16, color: Pb.muted)),
      const SizedBox(height: 18),
      Text('Selon vous, qui…', style: Pb.t(20, weight: 700, color: Pb.yellow)),
      const SizedBox(height: 8),
      TextField(
        controller: _c,
        maxLength: 80,
        minLines: 2,
        maxLines: 3,
        onChanged: (_) => setState(() {}),
        style: Pb.t(18),
        decoration: const InputDecoration(hintText: 'Ex. : triche le plus à la belote'),
      ),
      const SizedBox(height: 6),
      SizedBox(
        height: 54,
        child: FilledButton(
          onPressed: ok && !same ? _send : null,
          style: FilledButton.styleFrom(backgroundColor: Pb.yellow, foregroundColor: Pb.bg),
          child: Text(same ? 'Envoyé ✓' : (sent != null ? 'Envoyer la nouvelle version' : 'Envoyer 📨'), style: Pb.t(19, weight: 700, color: same || !ok ? Pb.muted : Pb.bg)),
        ),
      ),
      const SizedBox(height: 10),
      Text(sent != null ? 'C’est envoyé ! On attend les autres.' : 'Pas d’idée ? Laisse passer, le jeu a ses questions.', textAlign: TextAlign.center, style: Pb.t(15, color: sent != null ? Pb.green : Pb.muted)),
    ]);
  }
}
