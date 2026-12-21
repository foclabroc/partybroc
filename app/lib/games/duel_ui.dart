import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/countdown.dart';
import 'common_ui.dart';
import 'draw_board.dart';

/// Duel de dessin : deux dessinateurs secrets (Joueur 1 / Joueur 2), deux mots différents,
/// côte à côte sur la TV ; les autres devinent sur leur téléphone. Les noms ne sont
/// envoyés par le serveur qu'à la révélation (`drawers`). Maquette « Duel de dessin PartyBroc ».

/// Réponses directes du serveur (duel_found / duel_miss), pour le téléphone du devineur
class DuelLive {
  static final event = ValueNotifier<Map<String, dynamic>?>(null);
}

// Couleurs des deux côtés : Joueur 1 jaune, Joueur 2 bleu
const _sideColor = [Lt.yellow, Lt.blue];
const _sideSoft = [Color(0xFFFFF1C9), Lt.blueSoft];
const _sideInk = [Color(0xFF8A5F00), Lt.blue];

void _ensureBoards(Map<String, dynamic> live) {
  final st = (live['strokes'] as List?) ?? const [];
  for (final b in [0, 1]) {
    DrawBoard.duel[b].ensure(live.i('index', -1), b < st.length ? (st[b] as num).toInt() : 0);
  }
}

/// Avatar « ? » d'un dessinateur encore secret
Widget _mystery(int side, double size) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: _sideSoft[side], border: Border.all(color: _sideColor[side], width: size * .07)),
      child: Text('?', style: Lt.t(size * .55, weight: 700, color: _sideInk[side], height: 1)),
    );

// =================================================================== TV

class DuelTv extends StatelessWidget {
  const DuelTv({super.key, required this.room, required this.live});
  final RoomView room;
  final Map<String, dynamic> live;

  @override
  Widget build(BuildContext context) {
    final ph = live.phase;
    if (ph == 'draw' || ph == 'reveal') _ensureBoards(live);
    final Widget body = switch (ph) {
      'intro' => TvIntro(
          emoji: '✏️',
          title: 'Duel de dessin',
          sub: '${live.i('duels')} duels',
          rules: const [
            'À chaque duel, deux dessinateurs secrets dessinent chacun un mot différent.',
            'Devinez sur votre téléphone, à gauche ou à droite : le dessin trouvé par le plus de monde gagne !',
            'Tout le monde dessine une fois. Les noms sont dévoilés à la fin de chaque duel.',
          ],
          live: live),
      'ready' => _light(_ready()),
      'draw' || 'reveal' => _light(_duel()),
      'podium' => TvPodium(room: room, live: live),
      _ => const SizedBox.shrink(),
    };
    return TvSwitcher(stepKey: ph == 'reveal' ? 'draw-${live.i('index')}' : '$ph-${live.i('index')}', child: body);
  }

  Widget _light(Widget child) => ColoredBox(color: Lt.bg, child: SizedBox.expand(child: child));

  Widget _header({String? right}) => Row(children: [
        const PbLogo(size: 44, light: true),
        const SizedBox(width: 24),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
          decoration: BoxDecoration(color: Lt.beige, borderRadius: BorderRadius.circular(40)),
          child: Text('✏️ Duel de dessin · duel ${live.i('index') + 1} sur ${live.i('duels')}', style: Lt.t(28, weight: 600)),
        ),
        const Spacer(),
        if (right != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
            decoration: BoxDecoration(color: Lt.card, borderRadius: BorderRadius.circular(40), boxShadow: Lt.shadow),
            child: Text(right, style: Lt.t(26, weight: 600)),
          ),
      ]);

  Widget _ready() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(72, 40, 72, 44),
      child: Column(children: [
        _header(),
        const Spacer(),
        Text('Duel ${live.i('index') + 1}', style: Lt.t(110, weight: 700)),
        const SizedBox(height: 10),
        Text('Deux dessinateurs secrets… regardez vos téléphones !', style: Lt.t(40, color: Lt.muted)),
        const SizedBox(height: 60),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _mystery(0, 200),
          const SizedBox(width: 60),
          Text('VS', style: Lt.t(96, weight: 700, color: Lt.pink)),
          const SizedBox(width: 60),
          _mystery(1, 200),
        ]),
        const Spacer(),
      ]),
    );
  }

  Widget _duel() {
    final reveal = live.phase == 'reveal';
    final drawers = live.pids('drawers');
    final winner = reveal ? (live['winner'] as num?)?.toInt() : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(72, 40, 72, 40),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _header(right: reveal ? null : '🤫 Qui dessine ? Les noms à la fin du duel'),
        const SizedBox(height: 22),
        if (reveal) ...[
          Text(
            winner == null ? 'Égalité !' : '${room.player(drawers.elementAtOrNull(winner) ?? '')?.name ?? 'Joueur ${winner + 1}'} gagne le duel !',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Lt.t(64, weight: 700, height: 1.1),
          ),
          const SizedBox(height: 16),
        ],
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _side(0, reveal, drawers, winner)),
            SizedBox(width: 190, child: _middle(reveal)),
            Expanded(child: _side(1, reveal, drawers, winner)),
          ]),
        ),
        const SizedBox(height: 16),
        reveal ? _gains(drawers) : Text('Devinez sur votre téléphone ! Le dessin trouvé par le plus de monde gagne le duel.', textAlign: TextAlign.center, style: Lt.t(26, color: Lt.muted)),
      ]),
    );
  }

  Widget _middle(bool reveal) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (!reveal) ...[
          // Le chrono commun est fait pour un fond sombre : on le pose sur un rond foncé
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(color: Lt.ink, shape: BoxShape.circle),
            child: TimeCircle(endsIn: live.endsIn, duration: live.duration, size: 140),
          ),
          const SizedBox(height: 24),
        ],
        Text('VS', style: Lt.t(76, weight: 700, color: Lt.pink)),
        const SizedBox(height: 6),
        Text('deux mots\ndifférents', textAlign: TextAlign.center, style: Lt.t(22, color: Lt.muted)),
      ]);

  Widget _side(int b, bool reveal, List<String> drawers, int? winner) {
    final found = (live['found'] as List?)?.elementAtOrNull(b) as List? ?? const [];
    final finders = [for (final pid in found) room.player(pid as String)].whereType<PlayerView>().toList();
    final total = live.i('guessers');
    final p = reveal ? room.player(drawers.elementAtOrNull(b) ?? '') : null;
    final words = live.optStrs('words');
    final won = winner == b;
    final align = b == 0 ? CrossAxisAlignment.start : CrossAxisAlignment.end;

    final who = Row(mainAxisAlignment: b == 0 ? MainAxisAlignment.start : MainAxisAlignment.end, children: [
      if (b == 1) _name(b, p),
      if (b == 1) const SizedBox(width: 16),
      p == null ? _mystery(b, 80) : PbAvatar(size: 80, emoji: p.emoji, color: p.color, photoPath: p.photo, light: true),
      if (b == 0) const SizedBox(width: 16),
      if (b == 0) _name(b, p),
    ]);

    return Column(crossAxisAlignment: align, children: [
      who,
      const SizedBox(height: 14),
      Expanded(
        child: Center(
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: _sideColor[b], width: won ? 10 : 5),
                boxShadow: Lt.shadow,
              ),
              child: Stack(children: [
                Positioned.fill(child: Padding(padding: const EdgeInsets.all(4), child: DrawView(radius: 30, board: DrawBoard.duel[b]))),
                if (reveal && words != null && b < words.length)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 18,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
                        decoration: BoxDecoration(color: _sideColor[b], borderRadius: BorderRadius.circular(30)),
                        child: Text(words[b] ?? '', style: Lt.t(46, weight: 700, color: b == 0 ? Lt.ink : Colors.white)),
                      ),
                    ),
                  ),
                if (won) const Positioned(top: 12, right: 18, child: Text('🏆', style: TextStyle(fontSize: 60))),
              ]),
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
        decoration: BoxDecoration(color: Lt.card, borderRadius: BorderRadius.circular(28), boxShadow: Lt.shadow),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(finders.length <= 1 ? '${finders.length} a trouvé' : '${finders.length} ont trouvé', style: Lt.t(30, weight: 700)),
            const SizedBox(width: 12),
            Text('sur $total devineur${total > 1 ? 's' : ''}', style: Lt.t(24, color: Lt.muted)),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : finders.length / total,
              minHeight: 20,
              color: _sideColor[b],
              backgroundColor: Lt.beige,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 52,
            child: Wrap(spacing: 8, clipBehavior: Clip.hardEdge, children: [
              for (final f in finders) PbAvatar(size: 50, emoji: f.emoji, color: f.color, photoPath: f.photo, light: true),
            ]),
          ),
        ]),
      ),
    ]);
  }

  Widget _name(int b, PlayerView? p) => Column(crossAxisAlignment: b == 0 ? CrossAxisAlignment.start : CrossAxisAlignment.end, children: [
        if (p != null) Text('Joueur ${b + 1}, c’était…', style: Lt.t(24, weight: 600, color: _sideInk[b])),
        Text(p?.name ?? 'Joueur ${b + 1}', style: Lt.t(42, weight: 700, height: 1.1)),
        if (p == null) Text(b == 0 ? 'dessin jaune' : 'dessin bleu', style: Lt.t(24, weight: 600, color: _sideInk[b])),
      ]);

  Widget _gains(List<String> drawers) {
    final winners = live.ranking.where((r) => r.gain > 0 && !drawers.contains(r.pid)).toList()..sort((a, b) => b.gain - a.gain);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      decoration: BoxDecoration(color: Lt.card, borderRadius: BorderRadius.circular(28), boxShadow: Lt.shadow),
      child: Row(children: [
        Text('Devineurs', style: Lt.t(28, weight: 700)),
        const SizedBox(width: 24),
        if (winners.isEmpty) Text('Personne n’a trouvé 😅', style: Lt.t(26, color: Lt.muted)),
        Expanded(
          child: Wrap(spacing: 26, runSpacing: 6, children: [
            for (final r in winners.take(8))
              if (room.player(r.pid) case final p?)
                Text.rich(TextSpan(children: [
                  TextSpan(text: '${p.emoji} ${p.name} ', style: Lt.t(26)),
                  TextSpan(text: '+${Pb.pts(r.gain)}', style: Lt.t(26, weight: 700, color: Lt.green)),
                ])),
          ]),
        ),
        if (live.i('index') + 1 < live.i('duels'))
          Text('Prochain duel : 2 nouveaux dessinateurs', style: Lt.t(24, weight: 600, color: Lt.blue)),
      ]),
    );
  }
}

// =================================================================== téléphone

class DuelPlay extends StatefulWidget {
  const DuelPlay({super.key, required this.room, required this.live, required this.you, required this.isHost, required this.send});
  final RoomView room;
  final Map<String, dynamic> live;
  final Map<String, dynamic>? you;
  final bool isHost;
  final void Function(Map<String, dynamic>) send;

  @override
  State<DuelPlay> createState() => _DuelPlayState();
}

class _DuelPlayState extends State<DuelPlay> {
  int _color = 0;
  int _width = drawWidths[1];
  int _target = 0; // dessin deviné : 0 = Joueur 1, 1 = Joueur 2
  final _guess = TextEditingController();
  final _focus = FocusNode();
  final _miss = <int, String>{};
  int _index = -1;

  Map<String, dynamic> get live => widget.live;
  Map<String, dynamic>? get you => widget.you;

  void _g(Map<String, dynamic> m) => widget.send({'t': 'game_msg', 'm': m});

  @override
  void initState() {
    super.initState();
    DuelLive.event.addListener(_onEvent);
  }

  @override
  void dispose() {
    DuelLive.event.removeListener(_onEvent);
    _guess.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onEvent() {
    final m = DuelLive.event.value;
    if (m == null || !mounted) return;
    final b = (m['b'] as num?)?.toInt() ?? 0;
    setState(() {
      if (m['t'] == 'duel_miss') {
        _miss[b] = m['text'] as String? ?? '';
      } else {
        _miss.remove(b);
        HapticFeedback.mediumImpact();
        // Trouvé : on passe à l'autre dessin s'il reste à trouver
        final found = [for (final x in (you?['found'] as List?) ?? const [false, false]) x == true];
        if (b == _target && !(found.elementAtOrNull(1 - b) ?? false)) _target = 1 - b;
      }
    });
  }

  @override
  void didUpdateWidget(DuelPlay old) {
    super.didUpdateWidget(old);
    if (live.i('index') != _index) {
      _index = live.i('index');
      _miss.clear();
      _guess.clear();
      _target = 0;
    }
  }

  void _sendGuess() {
    final t = _guess.text.trim();
    if (t.isEmpty) return;
    _g({'t': 'duel_guess', 'b': _target, 'text': t});
    _guess.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final ph = live.phase;
    if (ph == 'draw' || ph == 'reveal') _ensureBoards(live);
    final side = you.yi('side');
    final Widget body = switch (ph) {
      'intro' => const PhoneCenter(emoji: '✏️', title: 'Duel de dessin', sub: 'Deux dessinateurs secrets à chaque duel'),
      'ready' => side != null
          ? PhoneCenter(
              emoji: '🤫',
              title: 'À toi de dessiner !',
              color: Pb.yellow,
              sub: 'Tu es Joueur ${side + 1}. Chut, c’est secret !\nTon mot : ${you.ys('word') ?? ''}')
          : const PhoneCenter(emoji: '👀', title: 'Qui va dessiner ?', sub: 'Regarde la TV : c’est un secret !'),
      'draw' => side != null ? _pad(side) : _guessView(),
      'reveal' => _reveal(side),
      'podium' => phoneRank(you),
      _ => const SizedBox.shrink(),
    };
    return PhoneGameFrame(stepKey: '$ph-${live.i('index')}-$side', isHost: widget.isHost, phase: ph, send: widget.send, child: body);
  }

  Widget _reveal(int? side) {
    final gain = you.yi('gain') ?? 0;
    final winner = (live['winner'] as num?)?.toInt();
    final words = live.optStrs('words') ?? const [];
    final title = side == null
        ? 'C’était « ${words.elementAtOrNull(0) ?? ''} » et « ${words.elementAtOrNull(1) ?? ''} »'
        : winner == side
            ? 'Tu gagnes le duel ! 🏆'
            : winner == null
                ? 'Égalité !'
                : 'Duel perdu, bien essayé !';
    return PhoneCenter(
      emoji: gain > 0 ? '🎉' : '🖼️',
      title: title,
      color: Pb.yellow,
      extra: gain > 0 ? Text('+${Pb.pts(gain)}', style: Pb.t(46, weight: 700, color: Pb.green)) : null,
      sub: '${Pb.pts(you.yi('score') ?? 0)} points au total',
    );
  }

  Widget _pad(int side) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 40, 12, 8),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'Joueur ${side + 1} · dessine : ', style: Pb.t(17, color: Pb.muted)),
              TextSpan(text: you.ys('word') ?? '', style: Pb.t(24, weight: 700, color: Pb.yellow)),
            ])),
          ),
          SizedBox(width: 90, child: TimeBar(endsIn: live.endsIn, duration: live.duration, height: 8)),
        ]),
        const SizedBox(height: 4),
        Align(alignment: Alignment.centerLeft, child: Text('Personne ne sait que c’est toi 🤫', style: Pb.t(14, color: Pb.muted))),
        const SizedBox(height: 8),
        DrawPad(key: ValueKey('duel-pad-$side'), board: DrawBoard.duel[side], color: _color, width: _width, send: _g),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
          for (var i = 0; i < drawColors.length; i++)
            GestureDetector(
              onTap: () => setState(() => _color = i),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: drawColors[i],
                  shape: BoxShape.circle,
                  border: Border.all(color: _color == i ? Pb.pink : Colors.white24, width: _color == i ? 4 : 1),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (final w in drawWidths)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => setState(() => _width = w),
                child: Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _width == w ? Pb.cardHi : Pb.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _width == w ? Pb.pink : Colors.transparent, width: 2),
                  ),
                  child: Container(width: 6.0 + w / 1.4, height: 6.0 + w / 1.4, decoration: BoxDecoration(color: drawColors[_color], shape: BoxShape.circle)),
                ),
              ),
            ),
          const Spacer(),
          IconButton(
            tooltip: 'Annuler',
            onPressed: () {
              DrawBoard.duel[side].localUndo();
              _g({'t': 'drw_undo'});
            },
            icon: const Icon(Icons.undo_rounded, color: Pb.text),
          ),
          IconButton(
            tooltip: 'Tout effacer',
            onPressed: () {
              DrawBoard.duel[side].localClear();
              _g({'t': 'drw_clear'});
            },
            icon: const Icon(Icons.delete_outline_rounded, color: Pb.text),
          ),
        ]),
      ]),
    );
  }

  Widget _guessView() {
    final found = [for (final x in (you?['found'] as List?) ?? const [false, false]) x == true];
    final fw = you?['foundWords'] as List? ?? const [null, null];
    final both = found.length == 2 && found[0] && found[1];
    final t = _target;
    return ListView(padding: const EdgeInsets.fromLTRB(14, 40, 14, 14), children: [
      Row(children: [
        Expanded(child: Text('Devine les dessins', style: Pb.t(20, weight: 700))),
        SizedBox(width: 90, child: TimeBar(endsIn: live.endsIn, duration: live.duration, height: 8)),
      ]),
      const SizedBox(height: 10),
      // Choix du dessin deviné
      Row(children: [
        for (final b in [0, 1]) ...[
          if (b == 1) const SizedBox(width: 8),
          Expanded(
            child: Material(
              color: t == b ? _sideColor[b] : Pb.card,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => setState(() => _target = b),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  child: Column(children: [
                    Text('Joueur ${b + 1}', style: Pb.t(17, weight: 700, color: t == b ? (b == 0 ? Lt.ink : Colors.white) : Pb.text)),
                    Text(
                      found.elementAtOrNull(b) == true ? '✓ ${fw.elementAtOrNull(b) ?? ''}' : (b == 0 ? 'à gauche' : 'à droite'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Pb.t(14, weight: 600, color: t == b ? (b == 0 ? Lt.ink : Colors.white) : (found.elementAtOrNull(b) == true ? Pb.green : Pb.muted)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ]),
      const SizedBox(height: 10),
      Center(
        child: SizedBox(
          width: 250,
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: _sideColor[t], width: 3)),
            child: DrawView(radius: 15, board: DrawBoard.duel[t]),
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (both)
        Text('Bravo, tu as trouvé les deux ! 🎉', textAlign: TextAlign.center, style: Pb.t(20, weight: 700, color: Pb.green))
      else if (found.elementAtOrNull(t) == true)
        Text('Trouvé : « ${fw.elementAtOrNull(t) ?? ''} » ✓ Choisis l’autre dessin.', textAlign: TextAlign.center, style: Pb.t(17, weight: 600, color: Pb.green))
      else ...[
        Row(children: [
          Expanded(
            child: TextField(
              controller: _guess,
              focusNode: _focus,
              maxLength: 30,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendGuess(),
              style: Pb.t(20, weight: 600),
              decoration: InputDecoration(hintText: 'Joueur ${t + 1} dessine…', counterText: ''),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: _sendGuess, icon: const Icon(Icons.send_rounded), style: IconButton.styleFrom(backgroundColor: Pb.pink)),
        ]),
        if (_miss[t] != null) ...[
          const SizedBox(height: 6),
          Text('« ${_miss[t]} » : non, essaie encore', style: Pb.t(15, color: Pb.muted)),
        ],
      ],
    ]);
  }
}
