import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import 'common_ui.dart';
import 'kit_ui.dart';

/// « 41 », puis « 9,3 » sous 10 secondes
String fatTime(num ms) {
  if (ms <= 0) return '0,0';
  return ms < 10000 ? (ms / 1000).toStringAsFixed(1).replaceAll('.', ',') : '${(ms / 1000).ceil()}';
}

int _ms(Map<String, dynamic> live, int side) => ((live['t'] as List?)?[side] as num?)?.toInt() ?? 0;
bool _running(Map<String, dynamic> live, int side) => live['run'] == true && live.i('hand') == side;

/// « Passe » : ni vert (Bon) ni rouge (Faux)
const _passColor = Color(0xFFFFA24C);

/// Chrono d'un duelliste : recalé à chaque message du serveur, redessiné 10 fois par seconde
class FatClock extends StatefulWidget {
  const FatClock({super.key, required this.live, required this.side, required this.builder});
  final Map<String, dynamic> live;
  final int side;
  final Widget Function(int ms) builder;

  @override
  State<FatClock> createState() => _FatClockState();
}

class _FatClockState extends State<FatClock> {
  final _w = Stopwatch();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(FatClock old) {
    super.didUpdateWidget(old);
    if (!identical(old.live, widget.live) || old.side != widget.side) _sync();
  }

  void _sync() {
    _t?.cancel();
    _w
      ..stop()
      ..reset();
    if (!_running(widget.live, widget.side)) return;
    _w.start();
    _t = Timer.periodic(const Duration(milliseconds: 100), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = _ms(widget.live, widget.side) - _w.elapsedMilliseconds;
    return RepaintBoundary(child: widget.builder(ms < 0 ? 0 : ms));
  }
}

/// Duel fatal sur la TV
class FatTv extends StatelessWidget {
  const FatTv({super.key, required this.room, required this.live});
  final RoomView room;
  final Map<String, dynamic> live;

  PlayerView? _p(int side) => switch ((live['pair'] as List?)?[side]) {
    final String pid => room.player(pid),
    _ => null,
  };
  String _name(int side) => _p(side)?.name ?? '?';
  Color _color(int side) {
    final c = _p(side)?.color ?? side * 6;
    // Deux joueurs de la même couleur : le second prend le bleu (ou le rose)
    if (side == 1 && _p(0) != null && Pb.playerColor(_p(0)!.color) == Pb.playerColor(c)) {
      return Pb.playerColor(c) == Pb.playerColor(6) ? Pb.pink : Pb.playerColor(6);
    }
    return Pb.playerColor(c);
  }

  String get _anim => room.player(live.s('anim') ?? '')?.name ?? '?';

  @override
  Widget build(BuildContext context) {
    final ph = live.phase;
    final Widget body = switch (ph) {
      'intro' => TvIntro(
        emoji: '⏱️',
        title: 'Duel fatal',
        sub: '${live.i('sec')} secondes chacun, à voix haute',
        rules: const [
          'Bonne réponse : ton chrono s’arrête et la main passe à l’adversaire.',
          'Mauvaise réponse : question suivante… et ton chrono continue !',
          'Le premier à zéro est éliminé. L’hôte lit les questions et juge.',
        ],
        live: live,
      ),
      'draw' => _draw(),
      'bet' => _bet(),
      'duel' => _duel(),
      'out' => _out(),
      'podium' => TvPodium(room: room, live: live),
      _ => const SizedBox.shrink(),
    };
    return TvSwitcher(stepKey: '$ph-${live.i('index')}', child: body);
  }

  // ---- tableau du tournoi : le tour en cours et les précédents
  Widget _draw() {
    final rounds = live.maps('rounds');
    final r = live.i('r'), d = live.i('d');
    final from = rounds.length > 3 ? rounds.length - 3 : 0;
    final bonus = live.pids('bonus').toSet();
    final ages = (live['ages'] as Map?) ?? const {};

    Widget who(String? pid, {bool lost = false}) {
      final p = pid == null ? null : room.player(pid);
      return Opacity(
        opacity: lost ? .35 : 1,
        child: Row(
          children: [
            PbAvatar(size: 62, emoji: p?.emoji ?? '👋', color: p?.color ?? 0, photoPath: p?.photo),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                p?.name ?? 'Parti',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Pb.t(38, weight: 600).copyWith(decoration: lost ? TextDecoration.lineThrough : null, decorationColor: Pb.text),
              ),
            ),
            if (pid != null && ages[pid] is num && ages[pid] != 0)
              Padding(
                padding: const EdgeInsets.only(left: 10, right: 6),
                child: Text(ages[pid] == 1 ? '7-10 ans' : '11-16 ans', style: Pb.t(26, weight: 600, color: Pb.green)),
              ),
            if (pid != null && bonus.contains(pid)) Text('+${live.i('bonusSec')} s', style: Pb.t(28, weight: 600, color: Pb.yellow)),
          ],
        ),
      );
    }

    Widget round(int i) {
      final rd = rounds[i];
      final duels = rd.maps('duels');
      return SizedBox(
        width: 500,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              rd.s('name') ?? '',
              textAlign: TextAlign.center,
              style: Pb.t(42, weight: 700, color: i == r ? Pb.yellow : Pb.muted),
            ),
            const SizedBox(height: 16),
            for (final (j, q) in duels.indexed)
              Container(
                margin: const EdgeInsets.only(bottom: 18),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: i == r && j == d ? Pb.cardHi : Pb.card,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: i == r && j == d ? Pb.yellow : Colors.transparent, width: 6),
                ),
                child: Column(
                  children: [
                    who(q.s('a'), lost: q.s('w') != null && q.s('w') != q.s('a')),
                    const SizedBox(height: 10),
                    who(q.s('b'), lost: q.s('w') != null && q.s('w') != q.s('b')),
                  ],
                ),
              ),
            if (rd.s('bye') != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Pb.bg2, borderRadius: BorderRadius.circular(28)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Qualifié d’office', style: Pb.t(26, color: Pb.muted)),
                    const SizedBox(height: 6),
                    who(rd.s('bye')),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(80, 44, 80, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Prochain duel : ${_name(0)} contre ${_name(1)}', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Pb.t(66, weight: 700)),
          const SizedBox(height: 24),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [for (var i = from; i < rounds.length; i++) Padding(padding: const EdgeInsets.symmetric(horizontal: 26), child: round(i))],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '🎤 $_anim anime ce duel',
            textAlign: TextAlign.center,
            style: Pb.t(40, weight: 600, color: Pb.cyan),
          ),
        ],
      ),
    );
  }

  Widget _bet() {
    final bets = live.pids('bets');
    Widget who(int i) => SizedBox(
      width: 600,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PbAvatar(size: 330, emoji: _p(i)?.emoji ?? '👋', color: _p(i)?.color ?? 0, photoPath: _p(i)?.photo),
          const SizedBox(height: 18),
          Text(_name(i), maxLines: 1, overflow: TextOverflow.ellipsis, style: Pb.t(74, weight: 700)),
          Text('${(_ms(live, i) / 1000).round()} s', style: Pb.t(46, weight: 600, color: Pb.muted)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(60),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(live.s('round') ?? '', textAlign: TextAlign.center, style: Pb.t(90, weight: 700)),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                who(0),
                Text('VS', style: Pb.t(150, weight: 700, color: Pb.yellow)),
                who(1),
              ],
            ),
          ),
          Text(
            'Qui va gagner ? Pariez sur votre téléphone : +100',
            textAlign: TextAlign.center,
            style: Pb.t(46, weight: 600, color: Pb.yellow),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 80,
            child: bets.isEmpty
                ? null
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: TvAvatarRow(room: room, pids: bets, size: 76),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _duel() {
    final hand = live.i('hand');
    final run = live['run'] == true;
    final last = live['last'] as Map?;
    final question = live.s('question')?.replaceAll(' ?', '\u00A0?');
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _SidesPainter(_color(0), _color(1), hand))),
        ),
        // Moins de 10 secondes : le côté de celui qui joue clignote en rouge
        Positioned.fill(
          child: FatClock(
            key: ValueKey('blink$hand'),
            live: live,
            side: hand,
            builder: (ms) => run && ms < 10000 && (ms ~/ 350).isEven ? CustomPaint(size: Size.infinite, painter: _SidesPainter.red(hand)) : const SizedBox.expand(),
          ),
        ),
        for (final i in const [0, 1])
          Positioned(
            left: i == 0 ? 40 : null,
            right: i == 1 ? 40 : null,
            top: 86,
            width: 780,
            child: Opacity(
              opacity: hand == i ? 1 : .5,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: PbAvatar(size: 216, emoji: _p(i)?.emoji ?? '👋', color: _p(i)?.color ?? 0, photoPath: _p(i)?.photo),
                  ),
                  const SizedBox(height: 6),
                  Text(_name(i), maxLines: 1, overflow: TextOverflow.ellipsis, style: _shadow(Pb.t(66, weight: 700))),
                  FatClock(
                    live: live,
                    side: i,
                    builder: (ms) => Text(fatTime(ms), style: _shadow(Pb.t(250, weight: 700, height: 1))),
                  ),
                ],
              ),
            ),
          ),
        Positioned(top: 26, left: 0, right: 0, child: Center(child: _pill(run ? '${_name(hand)}, à toi !' : (live['shown'] == true ? '⏸ Pause' : 'La main est à ${_name(hand)}'), Pb.bg, Pb.text, 42))),
        // Bon : jusqu'au Top suivant. Faux ou Passe : 3 secondes, la question suivante est déjà lancée
        if (last != null && !(last['ok'] == true && run))
          Positioned(
            bottom: 322,
            left: 0,
            right: 0,
            child: Center(
              child: TweenAnimationBuilder<double>(
                key: ValueKey('last${live.i('seq')}'),
                tween: Tween(begin: .6, end: 1),
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutBack,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: _Fade(on: run, child: _pill(
                  '${last['ok'] == true ? '✔ Bon !' : last['pass'] == true ? '⏭ Passe ! C’était :' : '✘ Faux ! C’était :'} ${last['text']}',
                  last['ok'] == true ? Pb.green : last['pass'] == true ? _passColor : Pb.red,
                  Pb.bg,
                  46,
                )),
              ),
            ),
          ),
        Positioned(
          left: 80,
          right: 80,
          bottom: 46,
          height: 256,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 20),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: question == null ? Pb.bg : Colors.white, borderRadius: BorderRadius.circular(46)),
            child: question == null
                ? Text(
                    live['shown'] == true ? 'Pause… la question revient au TOP !' : '${_name(hand)}, prépare-toi… on attend le TOP !',
                    textAlign: TextAlign.center,
                    style: Pb.t(64, weight: 700, color: Pb.yellow),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('${Pb.categoryEmoji(live.s('category'))} ${live.s('category') ?? ''}${_age(live.i('level'))}', style: Pb.t(32, weight: 600, color: const Color(0xFF6B5AA5))),
                      const SizedBox(height: 4),
                      Flexible(
                        child: Text(
                          question,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Pb.t(question.length > 80 ? 48 : 62, weight: 700, color: Pb.bg, height: 1.1),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  static String _age(int level) => const ['', ' · 7-10 ans', ' · 11-16 ans'][level.clamp(0, 2)];

  static TextStyle _shadow(TextStyle s) => s.copyWith(
    color: Colors.white,
    shadows: const [Shadow(color: Color(0x88000000), offset: Offset(0, 6))],
  );

  static Widget _pill(String t, Color bg, Color fg, double size) => Container(
    constraints: const BoxConstraints(maxWidth: 1500),
    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 10),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(60)),
    child: Text(
      t,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Pb.t(size, weight: 700, color: fg),
    ),
  );

  Widget _out() {
    final lost = live.i('hand');
    final p = _p(lost);
    final left = _ms(live, 1 - lost);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1500),
                curve: const Interval(.4, 1, curve: Curves.bounceOut),
                builder: (_, v, child) => Transform.translate(
                  offset: Offset(0, 40 * v),
                  child: Transform.rotate(
                    angle: .22 * v,
                    child: Opacity(opacity: 1 - .25 * v, child: child),
                  ),
                ),
                child: PbAvatar(size: 380, emoji: p?.emoji ?? '👋', color: p?.color ?? 0, photoPath: p?.photo),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 3, end: 1),
                duration: const Duration(milliseconds: 550),
                curve: Curves.easeInCubic,
                builder: (_, v, child) => Opacity(
                  opacity: (3 - v).clamp(0.0, 1.0),
                  child: Transform.scale(scale: v, child: child),
                ),
                child: Transform.translate(
                  offset: const Offset(0, 170),
                  child: Transform.rotate(
                    angle: -.08,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xE617102B),
                        border: Border.all(color: Pb.red, width: 14),
                        borderRadius: BorderRadius.circular(36),
                      ),
                      child: Text('ÉLIMINÉ !', style: Pb.t(130, weight: 700, color: Pb.red)),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 110),
          Text('Le chrono de ${_name(lost)} est à zéro', style: Pb.t(50, color: Pb.muted)),
          const SizedBox(height: 8),
          Text(
            '${_name(1 - lost)} ${live['final'] == true ? 'remporte le tournoi !' : 'gagne le duel'}${left > 0 ? ' (il restait ${fatTime(left)} s)' : ''}',
            textAlign: TextAlign.center,
            style: Pb.t(66, weight: 700, color: Pb.yellow),
          ),
        ],
      ),
    );
  }
}

/// S'efface au bout de 3 secondes (si [on])
class _Fade extends StatelessWidget {
  const _Fade({required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) => !on
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 1, end: 0),
          duration: const Duration(milliseconds: 3300),
          curve: const Interval(.9, 1),
          builder: (_, v, child) => Opacity(opacity: v, child: child),
          child: child,
        );
}

/// Les deux moitiés en biais : pleine couleur pour celui qui a la main, sombre pour l'autre
class _SidesPainter extends CustomPainter {
  _SidesPainter(this.a, this.b, this.hand) : red = false;
  _SidesPainter.red(this.hand) : a = const Color(0xFFE0142E), b = const Color(0xFFE0142E), red = true;
  final Color a, b;
  final int hand;
  final bool red;

  @override
  void paint(Canvas c, Size s) {
    final left = Path()..addPolygon([Offset.zero, Offset(s.width * .58, 0), Offset(s.width * .42, s.height), Offset(0, s.height)], true);
    final right = Path()..addPolygon([Offset(s.width * .58, 0), Offset(s.width, 0), Offset(s.width, s.height), Offset(s.width * .42, s.height)], true);
    Color dark(Color x) => Color.lerp(x, const Color(0xFF0B0616), .8)!;
    if (!red || hand == 0) c.drawPath(left, Paint()..color = hand == 0 ? a : dark(a));
    if (!red || hand == 1) c.drawPath(right, Paint()..color = hand == 1 ? b : dark(b));
  }

  @override
  bool shouldRepaint(_SidesPainter o) => o.a != a || o.b != b || o.hand != hand || o.red != red;
}

/// Duel fatal sur le téléphone (animateur, duellistes, parieurs)
class FatPlay extends StatelessWidget {
  const FatPlay({super.key, required this.room, required this.live, required this.you, required this.myPid, required this.isHost, required this.send});
  final RoomView room;
  final Map<String, dynamic> live;
  final Map<String, dynamic>? you;
  final String? myPid;
  final bool isHost;
  final void Function(Map<String, dynamic>) send;

  void _g(String t, [Map<String, dynamic> m = const {}]) {
    HapticFeedback.mediumImpact();
    send({
      't': 'game_msg',
      'm': {'t': t, ...m},
    });
  }

  List<String?> get _pair => live.optStrs('pair') ?? const [null, null];
  PlayerView? _p(int i) => _pair[i] == null ? null : room.player(_pair[i]!);
  String _name(int i) => _p(i)?.name ?? '?';
  bool get _isAnim => you.yb('anim');
  int get _side => _pair.indexOf(myPid);

  @override
  Widget build(BuildContext context) {
    final ph = live.phase;
    final Widget body = switch (ph) {
      'intro' => const PhoneCenter(emoji: '⏱️', title: 'Duel fatal', sub: 'On répond à voix haute ! Ton téléphone sert à parier… ou à animer.'),
      'draw' => _draw(context),
      'bet' => _bet(context),
      'duel' => _isAnim ? _judge(context) : _watch(),
      'out' => _out(),
      'podium' => phoneRank(you),
      _ => const SizedBox.shrink(),
    };
    return PhoneGameFrame(stepKey: '$ph-${live.i('index')}-$_isAnim', isHost: isHost, phase: ph, send: send, child: body);
  }

  Widget _big(String label, VoidCallback onTap, {Color color = Pb.pink}) => SizedBox(
    width: double.infinity,
    height: 62,
    child: FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Pb.bg),
      child: FittedBox(
        child: Text(label, style: Pb.t(21, weight: 700, color: Pb.bg)),
      ),
    ),
  );

  // L'hôte joue ce duel : il peut choisir qui le remplace
  Widget _relay() {
    final list = room.players.where((p) => p.connected && p.bot == null && !_pair.contains(p.pid)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Tu joues ce duel. Qui anime à ta place ?',
          textAlign: TextAlign.center,
          style: Pb.t(16, weight: 600, color: Pb.cyan),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            for (final p in list)
              ChoiceChip(
                label: Text('${p.emoji} ${p.name}', style: Pb.t(15, weight: 600, color: live.s('anim') == p.pid ? Pb.bg : Pb.text)),
                selected: live.s('anim') == p.pid,
                selectedColor: Pb.cyan,
                backgroundColor: Pb.card,
                showCheckmark: false,
                onSelected: (_) => _g('fat_anim', {'pid': p.pid}),
              ),
          ],
        ),
      ],
    );
  }

  Widget _draw(BuildContext context) {
    final mine = _side >= 0;
    final msg = mine
        ? 'Prépare-toi, tu joues ce duel !'
        : _isAnim
        ? 'Tu animes ce duel 🎤'
        : you.yb('out')
        ? 'Tu es éliminé, mais tu peux encore parier.'
        : 'Tu vas pouvoir parier sur ce duel.';
    if (!isHost && !_isAnim) return PhoneCenter(emoji: mine ? '🥊' : '👀', title: '${_name(0)} contre ${_name(1)}', sub: msg);
    final bonus = live.pids('bonus');
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 50, 18, 18),
      children: [
        Text(
          live.s('round') ?? '',
          textAlign: TextAlign.center,
          style: Pb.t(18, weight: 600, color: Pb.yellow),
        ),
        Text('${_name(0)} contre ${_name(1)}', textAlign: TextAlign.center, style: Pb.t(27, weight: 700, height: 1.15)),
        const SizedBox(height: 4),
        Text(
          msg,
          textAlign: TextAlign.center,
          style: Pb.t(16, color: Pb.muted),
        ),
        const SizedBox(height: 16),
        _big('Présenter le duel', () => _g('fat_next')),
        if (isHost && mine) ...[const SizedBox(height: 20), _relay()],
        if (isHost && live['ages'] is Map) ...[
          const SizedBox(height: 22),
          Text('Questions selon l’âge', textAlign: TextAlign.center, style: Pb.t(16, weight: 600)),
          Text('Touche un joueur : adulte, 7-10 ans, 11-16 ans', textAlign: TextAlign.center, style: Pb.t(14, color: Pb.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              for (final p in room.players.where((p) => p.bot == null))
                if (((live['ages'] as Map)[p.pid] as num? ?? 0).toInt() case final age)
                  FilterChip(
                    label: Text('${p.emoji} ${p.name}${const ['', ' · 7-10', ' · 11-16'][age.clamp(0, 2)]}', style: Pb.t(15, weight: 600, color: age > 0 ? Pb.bg : Pb.text)),
                    selected: age > 0,
                    selectedColor: age == 1 ? Pb.green : Pb.cyan,
                    backgroundColor: Pb.card,
                    showCheckmark: false,
                    onSelected: (_) => _g('fat_age', {'pid': p.pid}),
                  ),
            ],
          ),
        ],
        if (isHost) ...[
          const SizedBox(height: 22),
          Text('Coup de pouce : +${live.i('bonusSec')} s à chaque duel', textAlign: TextAlign.center, style: Pb.t(16, weight: 600)),
          Text(
            'Pour les enfants, par exemple',
            textAlign: TextAlign.center,
            style: Pb.t(14, color: Pb.muted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              for (final p in room.players.where((p) => p.bot == null))
                FilterChip(
                  label: Text('${p.emoji} ${p.name}', style: Pb.t(15, weight: 600, color: bonus.contains(p.pid) ? Pb.bg : Pb.text)),
                  selected: bonus.contains(p.pid),
                  selectedColor: Pb.yellow,
                  backgroundColor: Pb.card,
                  showCheckmark: false,
                  onSelected: (_) => _g('fat_bonus', {'pid': p.pid}),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _bet(BuildContext context) {
    final n = live.pids('bets').length;
    if (_isAnim) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 50, 18, 18),
        child: Column(
          children: [
            const Spacer(),
            const Text('🎤', style: TextStyle(fontSize: 70)),
            Text('${_name(live.i('hand'))} commence', textAlign: TextAlign.center, style: Pb.t(28, weight: 700)),
            const SizedBox(height: 6),
            Text(
              'Laisse le temps de parier ($n pari${n > 1 ? 's' : ''}), puis lance le duel.',
              textAlign: TextAlign.center,
              style: Pb.t(17, color: Pb.muted),
            ),
            const Spacer(),
            _big('Commencer le duel', () => _g('fat_next')),
          ],
        ),
      );
    }
    if (_side >= 0) {
      final c = PhoneCenter(emoji: '🥊', title: live.i('hand') == _side ? 'C’est toi qui commences !' : '${_name(1 - _side)} commence', sub: 'Pose ton téléphone : tu réponds à voix haute.');
      return isHost
          ? Column(
              children: [
                Expanded(child: c),
                Padding(padding: const EdgeInsets.all(18), child: _relay()),
              ],
            )
          : c;
    }
    final bet = you.ys('bet');
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 60, 18, 18),
      children: [
        Text('Qui va gagner ?', textAlign: TextAlign.center, style: Pb.t(28, weight: 700)),
        Text(
          bet == null ? '+100 points si tu as raison' : 'Pari enregistré, tu peux encore changer',
          textAlign: TextAlign.center,
          style: Pb.t(16, color: bet == null ? Pb.muted : Pb.green),
        ),
        const SizedBox(height: 20),
        for (final i in const [0, 1])
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Material(
              color: bet == _pair[i] ? Pb.cardHi : Pb.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: bet == _pair[i] ? Pb.yellow : Colors.transparent, width: 4),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => _g('fat_bet', {'pid': _pair[i]}),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      PbAvatar(size: 84, emoji: _p(i)?.emoji ?? '👋', color: _p(i)?.color ?? 0, photoPath: _p(i)?.photo),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Text(_name(i), maxLines: 1, overflow: TextOverflow.ellipsis, style: Pb.t(26, weight: 700)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  // L'animateur : question, réponse, TOP puis BON / FAUX
  Widget _judge(BuildContext context) {
    final hand = live.i('hand');
    final run = live['run'] == true;
    final shown = live['shown'] == true;
    final last = live['last'] as Map?;
    final color = Pb.playerColor(_p(hand)?.color ?? 0);
    Widget btn(String label, Color c, VoidCallback? onTap, {double size = 36}) => Expanded(
      child: Material(
        color: c,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTapDown: onTap == null ? null : (_) => onTap(), // tout de suite au toucher : le chrono n'attend pas
          onTap: onTap == null ? null : () {},
          child: Center(
            child: FittedBox(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: Pb.t(size, weight: 700, color: Pb.bg),
              ),
            ),
          ),
        ),
      ),
    );
    void judge(bool ok, {bool pass = false}) => _g('fat_judge', {'q': you.yi('q'), 'ok': ok, if (pass) 'pass': true});
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 48, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${_name(hand)} répond',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Pb.t(20, weight: 700, color: Pb.bg),
                  ),
                ),
                FatClock(
                  live: live,
                  side: hand,
                  builder: (ms) => Text(fatTime(ms), style: Pb.t(26, weight: 700, color: Pb.bg)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 122,
            padding: const EdgeInsets.all(12),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Pb.card, borderRadius: BorderRadius.circular(20)),
            child: Text(
              (you.ys('question') ?? '').replaceAll(' ?', '\u00A0?'),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Pb.t((you.ys('question') ?? '').length > 80 ? 18 : 21, weight: 600, height: 1.2),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: Pb.yellow, borderRadius: BorderRadius.circular(20)),
            child: Column(
              children: [
                Text('Réponse (toi seul la vois)', style: Pb.t(13, weight: 600, color: Pb.bg)),
                Text(
                  you.ys('answer') ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Pb.t(25, weight: 700, color: Pb.bg, height: 1.1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!run)
                  btn(shown ? '▶ TOP\non reprend' : '▶ TOP !', Pb.cyan, () => _g('fat_top'), size: 46)
                else
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              btn('BON', Pb.green, () => judge(true)),
                              const SizedBox(width: 10),
                              btn('FAUX', Pb.red, () => judge(false)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          flex: 3,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [btn('PASSE', _passColor, () => judge(false, pass: true), size: 30)],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 22,
            child: Text(
              run || last == null
                  ? (run ? 'Faux ou Passe : question suivante, le chrono continue' : 'Dis « Top ! » : la question s’affiche et le chrono part')
                  : (shown ? 'Chrono en pause' : 'Au tour de ${_name(hand)} : lance-le avec TOP'),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Pb.t(14, color: Pb.muted),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                  onPressed: you.yb('undo') ? () => _g('fat_undo') : null,
                  child: const Text('↩ Annuler'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                  onPressed: run ? () => _g('fat_pause') : null,
                  child: const Text('⏸ Pause'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _watch() {
    final hand = live.i('hand');
    if (_side < 0) {
      final bet = you.ys('bet');
      return PhoneCenter(emoji: '📺', title: 'Regarde la TV', sub: bet == null ? 'Et surtout, ne souffle pas !' : 'Tu as parié sur ${room.player(bet)?.name ?? '?'}. Ne souffle pas !');
    }
    final me = hand == _side;
    return PhoneCenter(
      emoji: me ? '🗣️' : '😮‍💨',
      title: me ? (live['run'] == true ? 'Réponds à voix haute !' : 'À toi, prépare-toi…') : 'Souffle un peu',
      color: me ? Pb.yellow : Pb.text,
      extra: FatClock(
        live: live,
        side: _side,
        builder: (ms) => Text(fatTime(ms), style: Pb.t(100, weight: 700, height: 1.1, color: me ? Pb.yellow : Pb.muted)),
      ),
      sub: me ? 'Tu peux dire « je passe »' : 'C’est au tour de ${_name(hand)}',
    );
  }

  Widget _out() {
    final w = live.s('winner');
    final bet = you.ys('bet');
    final Widget c = _side >= 0
        ? (w == myPid ? const PhoneCenter(emoji: '💪', title: 'Duel gagné !', color: Pb.green, sub: '+300 points') : const PhoneCenter(emoji: '💥', title: 'Éliminé…', color: Pb.red, sub: 'Ton chrono est tombé à zéro'))
        : bet == null
        ? PhoneCenter(emoji: '🏁', title: '${room.player(w ?? '')?.name ?? '?'} gagne le duel')
        : bet == w
        ? const PhoneCenter(emoji: '🎯', title: 'Bien parié !', color: Pb.green, sub: '+100 points')
        : const PhoneCenter(emoji: '🙃', title: 'Pari perdu', sub: 'La prochaine fois…');
    if (!_isAnim && !isHost) return c;
    return Column(
      children: [
        Expanded(child: c),
        Padding(padding: const EdgeInsets.all(18), child: _big(live['final'] == true ? 'Voir le podium' : 'Suite du tournoi', () => _g('fat_next'))),
      ],
    );
  }
}
