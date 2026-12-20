import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'turn_alert/turn_alert.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../games/calcul_ui.dart';
import '../games/blindtest_ui.dart';
import '../games/cine_ui.dart';
import '../games/meninges_ui.dart';
import '../games/rebus_ui.dart';
import '../games/expressions_ui.dart';
import '../games/dessin_ui.dart';
import '../games/justeprix_ui.dart';
import '../games/memoire_ui.dart';
import '../games/preferences_ui.dart';
import '../games/quiadit_ui.dart';
import '../games/photoroulette_ui.dart';
import '../games/loto_ui.dart';
import '../games/loto_nicks.dart';
import '../games/oie_ui.dart';
import '../games/serpents_ui.dart';
import '../games/yams_ui.dart';
import '../games/skipbroc_ui.dart';
import '../games/scrabroc_ui.dart';
import '../games/pouilleux_ui.dart';
import '../games/tas_ui.dart';
import '../games/rules.dart';
import '../games/pioche_ui.dart';
import '../games/survie_ui.dart';
import '../games/zoom_ui.dart';
import '../games/draw_board.dart';
import '../games/droles_ui.dart';
import '../games/bluff_ui.dart';
import '../games/chevaux_ui.dart';
import '../games/chiffres_ui.dart';
import '../games/quidenous_ui.dart';
import '../games/quiz_play.dart';
import '../games/reflexes_ui.dart';
import '../games/quiz_state.dart';
import '../games/tv_game.dart';
import '../live_feed.dart';
import '../models.dart';
import '../sfx.dart';
import '../voice.dart';
import '../games/party_ui.dart';
import '../net.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../app_mode.dart';
import 'app_update.dart';
import 'home_icon/home_icon.dart';
import 'invite/invite.dart';
import 'profile.dart';
import 'scan_screen.dart';

enum _Step { loading, form, joining, lobby }

/// Écran du téléphone : on rejoint avec le code, son pseudo et sa photo,
/// puis on attend dans le salon (l'hôte choisit et lance le jeu).
class PlayScreen extends StatefulWidget {
  const PlayScreen({super.key, this.initialCode});
  final String? initialCode;

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  late final PbSocket _sock;
  StreamSubscription? _sub;
  late final AppLifecycleListener _life;
  SharedPreferences? _prefs;

  _Step _step = _Step.loading;
  Profile _profile = Profile();
  late final _code = TextEditingController(text: (widget.initialCode ?? '').toUpperCase());
  final _pw = TextEditingController();
  bool _showScreen = false; // salon permanent : l'écran du jeu aussi sur le téléphone (masqué à chaque début de partie)
  bool _phoneSfx = true; // salon permanent : les bruitages de la TV aussi sur le téléphone
  final _sfx = SfxDirector();
  final _voice = VoiceDirector();
  final _stats = ValueNotifier<Map<String, dynamic>?>(null);
  String? _formError;

  // Session en cours (pour revenir après une coupure)
  String? _sCode;
  String? _sToken;
  String? _myPid;
  RoomView? _room;
  Map<String, dynamic>? _you; // état perso dans la partie en cours
  bool _pendingJoin = false;
  // « Salons disponibles » (formulaire) : salons ouverts sur le même Wi-Fi, redemandés toutes les 4 s
  List<Map<String, dynamic>>? _nearby;
  Timer? _nearbyTimer;

  @override
  void initState() {
    super.initState();
    _sock = PbSocket(onOpen: _onOpen);
    _sub = _sock.messages.listen(_onMessage);
    DrawBoard.instance.requestSync = () => _sock.send({'t': 'game_msg', 'm': {'t': 'drw_sync'}});
    _life = AppLifecycleListener(onResume: _sock.kick);
    _nearbyTimer = Timer.periodic(const Duration(seconds: 4), (_) => _askNearby());
    _init();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    _profile = await Profile.load(prefs);
    _phoneSfx = prefs.getBool('phone_sfx') ?? true;
    TurnAlert.instance.enabled = prefs.getBool('turn_alert') ?? true;
    MngLive.sound = prefs.getBool('answer_sfx') ?? true;
    _sCode = prefs.getString('s_code');
    _sToken = prefs.getString('s_token');
    final wanted = widget.initialCode?.toUpperCase();
    // On a déjà une place dans ce salon (ou pas de code imposé) : on tente d'y revenir
    final canResume = _sCode != null && _sToken != null && (wanted == null || wanted.isEmpty || wanted == _sCode);
    if (!canResume) _clearSession();
    if (_code.text.isEmpty && _sCode != null) _code.text = _sCode!;
    setState(() => _step = canResume ? _Step.joining : _Step.form);
    _sock.connect();
  }

  void _askNearby() {
    if (_step == _Step.form) _sock.send({'t': 'rooms_nearby'});
  }

  void _onOpen(PbSocket s) {
    if (_step == _Step.form) s.send({'t': 'rooms_nearby'});
    if (_sCode != null && _sToken != null) {
      s.send({'t': 'resume', 'code': _sCode, 'token': _sToken});
    } else if (_pendingJoin) {
      s.send(_joinMsg(_cleanCode(_code.text)));
    }
  }

  static String _cleanCode(String s) => s.trim().toUpperCase().replaceAll(RegExp('[^A-Z]'), '');
  static bool _isPerm(String code) => code.length >= 5;

  // Salons permanents où ce téléphone est déjà entré (jeton gardé)
  List<String> _myPermCodes() =>
      (_prefs?.getKeys() ?? const <String>{}).where((k) => k.startsWith('m_')).map((k) => k.substring(2)).toList()..sort();

  // Jeton de membre d'un salon permanent : plus besoin du mot de passe la fois suivante
  String? _mtoken(String code) => _prefs?.getString('m_$code');

  Map<String, dynamic> _joinMsg(String code) => {
        't': 'join',
        'code': code,
        if (_isPerm(code)) ...{
          'password': _pw.text,
          if (_mtoken(code) != null) 'mtoken': _mtoken(code),
        },
        ..._profile.toMessage(),
      };

  void _clearSession() {
    _sCode = null;
    _sToken = null;
    _myPid = null;
    _prefs?.remove('s_code');
    _prefs?.remove('s_token');
  }

  void _backToForm(String? msg) {
    _clearSession();
    LiveFeed.instance.reset();
    setState(() {
      _room = null;
      _pendingJoin = false;
      _step = _Step.form;
      _formError = msg;
    });
    _askNearby();
  }

  void _onMessage(Map<String, dynamic> m) {
    if (LiveFeed.instance.handle(m)) return;
    switch (m['t']) {
      case 'rooms_nearby':
        final list = (m['rooms'] as List? ?? const []).whereType<Map<String, dynamic>>().toList();
        if (mounted) setState(() => _nearby = list);
        return;
      case 'perm_stats':
        _stats.value = m;
      case 'loto_nicks':
        LotoNicks.list.value = (m['list'] as List? ?? const []).whereType<Map<String, dynamic>>().toList();
      case 'joined':
        _sCode = m['code'] as String;
        _sToken = m['token'] as String;
        _myPid = m['pid'] as String;
        _prefs?.setString('s_code', _sCode!);
        _prefs?.setString('s_token', _sToken!);
        if (m['mtoken'] is String) _prefs?.setString('m_${_sCode!}', m['mtoken'] as String);
        _pw.clear();
        _pendingJoin = false;
        HapticFeedback.mediumImpact();
        setState(() => _step = _Step.lobby);
      case 'room':
        final wasLive = _room?.live != null;
        setState(() {
          _room = RoomView.fromJson(m['room'] as Map<String, dynamic>);
          // Début de partie : l'écran du jeu est masqué (bouton « Voir l'écran du jeu » pour l'afficher)
          if (!wasLive && _room!.live != null) _showScreen = false;
          _you = m['you'] as Map<String, dynamic>?;
        });
        // « À toi de jouer ! » : son et vibration quand c'est mon tour
        TurnAlert.instance.onState(_room!.live?['id'] as String?, _you);
        // Joueur à distance (salon permanent) : les mêmes bruitages que la TV, s'il le veut
        if (_room!.perm && _phoneSfx) {
          Sfx.instance.init();
          Voice.instance.init();
          _sfx.onRoom(m['room'] as Map<String, dynamic>);
          _voice.onRoom(m['room'] as Map<String, dynamic>);
        }
        // Blind test : l'extrait aussi sur le téléphone des joueurs à distance
        BtAudio.instance.onRoom(m['room'] as Map<String, dynamic>, enabled: _room!.perm && _phoneSfx);
      case 'draw':
        DrawBoard.instance.apply(m);
      case 'mng_q':
        MngLive.q.value = m;
      case 'scr_preview':
        ScrPreview.value.value = m;
      case 'cel_word_res':
        CelWord.value.value = m;
      case 'scr_refused':
        _toast('❌ ${m['msg']}');
      case 'dsn_close':
        _toast('🔥 Chaud ! « ${m['text']} » est presque bon');
      case 'profile_ok':
        _toast('Profil mis à jour');
      case 'kicked':
        _backToForm("L'hôte t'a retiré du salon.");
      case 'closed':
        _backToForm('Le salon a été fermé.');
      case 'left':
        _backToForm(null);
      case 'replaced':
        _backToForm('Tu as rejoint le salon depuis un autre onglet.');
      case 'error':
        final code = m['code'] as String?;
        final msg = m['msg'] as String? ?? 'Erreur';
        // Salon permanent : la place a expiré (serveur redémarré…) mais le téléphone est
        // membre : on rentre tout seul, sans redemander le mot de passe
        final was = _sCode;
        if (code == 'expired' && was != null && _isPerm(was) && _mtoken(was) != null && _prefs != null) {
          _clearSession();
          _code.text = was;
          _pendingJoin = true;
          setState(() => _step = _Step.joining);
          _sock.send(_joinMsg(was));
          return;
        }
        if (code == 'need_pass' && _isPerm(_cleanCode(_code.text))) _prefs?.remove('m_${_cleanCode(_code.text)}');
        if (_step == _Step.lobby && code != 'expired' && code != 'no_room') {
          _toast(msg);
        } else {
          _backToForm(code == 'expired' ? 'Ta place a expiré, rejoins à nouveau.' : msg);
        }
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _join() async {
    final code = _cleanCode(_code.text);
    if (code.length < 4 || code.length > 12) {
      return setState(() => _formError = 'Le code fait 4 lettres (il est affiché sur la TV), ou c’est le nom d’un salon permanent');
    }
    if (_isPerm(code) && _pw.text.isEmpty && _mtoken(code) == null) return setState(() => _formError = 'Mot de passe du salon');
    if (_profile.name.trim().isEmpty) return setState(() => _formError = 'Choisis un pseudo');
    FocusScope.of(context).unfocus();
    await _profile.save(_prefs!);
    _clearSession();
    setState(() {
      _formError = null;
      _step = _Step.joining;
      _pendingJoin = true;
    });
    if (_sock.state.value == NetState.online) {
      _sock.send(_joinMsg(code));
    } else {
      _sock.kick();
    }
  }

  Future<void> _editProfile() async {
    final draft = _profile.copy();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Pb.bg2,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => _ProfileSheet(draft: draft),
    );
    if (ok != true) return;
    _profile = draft;
    await _profile.save(_prefs!);
    _sock.send({'t': 'profile', ..._profile.toMessage()});
    setState(() {});
  }

  Future<void> _leave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Pb.bg2,
        title: Text('Quitter le salon ?', style: Pb.t(22, weight: 600)),
        content: Text('Tu pourras revenir avec le code.', style: Pb.t(17, color: Pb.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Rester')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Quitter')),
        ],
      ),
    );
    if (ok == true) _sock.send({'t': 'leave'});
  }

  @override
  void dispose() {
    _sub?.cancel();
    _sfx.dispose();
    _life.dispose();
    _nearbyTimer?.cancel();
    _sock.dispose();
    _code.dispose();
    _pw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PartyBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(children: [
                Expanded(
                  child: Stack(children: [
                    Positioned.fill(child: _body()),
                    Positioned(top: 8, left: 0, right: 0, child: Center(child: _NetPill(state: _sock.state))),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    switch (_step) {
      case _Step.loading:
        return const SizedBox.shrink();
      case _Step.joining:
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(color: Pb.pink),
            const SizedBox(height: 18),
            Text('Connexion au salon…', style: Pb.t(20, color: Pb.muted)),
            const SizedBox(height: 30),
            TextButton(onPressed: () => _backToForm(null), child: const Text('Annuler')),
          ]),
        );
      case _Step.form:
        return _form();
      case _Step.lobby:
        final room = _room;
        if (room == null) return const Center(child: CircularProgressIndicator(color: Pb.pink));
        final live = room.live;
        // Soirée enchaînée : entracte (classement) et podium final
        if (live == null && room.soiree != null && room.soiree!.step != 'game') {
          return PhoneSoiree(room: room, myPid: _myPid, isHost: room.hostPid == _myPid, send: _sock.send);
        }
        if (live != null && room.perm) return _withScreen(room, _play(room));
        if (live != null) return _play(room);
        return _LobbyView(
          room: room,
          myPid: _myPid,
          onEdit: _editProfile,
          onLeave: _leave,
          send: _sock.send,
          phoneSfx: _phoneSfx,
          turnAlert: TurnAlert.instance.enabled,
          onTurnAlert: (v) {
            _prefs?.setBool('turn_alert', v);
            setState(() => TurnAlert.instance.enabled = v);
            if (v) TurnAlert.instance.ping();
          },
          onPhoneSfx: _setPhoneSfx,
          answerSfx: MngLive.sound,
          onAnswerSfx: (v) {
            _prefs?.setBool('answer_sfx', v);
            setState(() => MngLive.sound = v);
          },
          onStats: _openStats,
        );
    }
  }

  // Classements du salon permanent (du jour, de tous les temps, champions)
  void _openStats() {
    _stats.value = null;
    _sock.send({'t': 'perm_stats'});
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Pb.bg2,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .75,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            child: ValueListenableBuilder(
              valueListenable: _stats,
              builder: (_, st, _) => st == null
                  ? const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: Pb.pink)))
                  : PermStatsView(stats: st, games: _room?.games ?? const []),
            ),
          ),
        ),
      ),
    );
  }

  void _setPhoneSfx(bool v) {
    _prefs?.setBool('phone_sfx', v);
    setState(() => _phoneSfx = v);
    if (v) {
      Sfx.instance.init().then((_) => Sfx.instance.play('pop'));
    }
  }

  void _setShowScreen(bool v) {
    setState(() => _showScreen = v);
  }

  // Salon permanent (joueurs à distance) : ce que montre la TV, en petit au-dessus des
  // commandes. Un appui le masque ou le réaffiche.
  // L'écran rétrécit pour laisser au jeu sa hauteur (620 px) : les commandes du bas restent
  // visibles sans avoir à faire défiler (au pire 110 px d'écran). S'il n'y a quand même pas la
  // place, **toute la page** défile (écran compris) : avant, seul le jeu défilait, et un doigt posé
  // sur l'écran du jeu ne faisait rien (« le défilement ne marche pas toujours » sur iPhone).
  // Le jeu reçoit alors au moins 620 px : son propre défilement (`_roomy`) n'a plus rien à faire.
  // Structure toujours identique (clavier du Dessin, voir `_roomy`).
  Widget _withScreen(RoomView room, Widget play) {
    return LayoutBuilder(builder: (context, c) {
      final minH = _minHeightFor(room);
      final screenH = math.max(110.0, math.min((c.maxWidth - 20) * 9 / 16, c.maxHeight - 34 - minH));
      final topH = 34 + (_showScreen ? screenH : 48.0);
      return SingleChildScrollView(
        child: Column(children: [
          const SizedBox(height: 34),
          if (_showScreen)
            GestureDetector(
              onTap: () => _setShowScreen(false),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  child: SizedBox(
                    height: screenH,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: PartyBackground(
                          child: FittedBox(child: SizedBox(width: 1920, height: 1080, child: tvGameView(room))),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 48,
              child: TextButton.icon(
                onPressed: () => _setShowScreen(true),
                icon: const Icon(Icons.tv_rounded, size: 18),
                label: Text('Voir l’écran du jeu', style: Pb.t(15, weight: 600)),
              ),
            ),
          SizedBox(height: math.max(c.maxHeight - topH, minH), child: play),
        ]),
      );
    });
  }

  // Jeux de société : petit bouton « 📖 Règles » en haut à gauche
  Widget _play(RoomView room) => withRules(room.live?['id'] as String?, _roomy(_playGame(room), _minHeightFor(room)));

  // Écran trop court (iPhone avec les barres de Safari, ou l'écran du jeu affiché au-dessus dans un
  // salon permanent) : le jeu garde une hauteur suffisante et on fait défiler, au lieu d'écraser les
  // commandes (boutons et cartes du bas coupés, et qu'on ne peut plus toucher).
  static const _minPlayHeight = 620.0;
  // Jeux à 4 réponses qui se partagent la hauteur (`PhoneChoices`) : ils tiennent dans moins,
  // et sur un petit écran la 4e réponse ne doit pas être cachée sous la barre du bas.
  static const _compactGames = {'quiz', 'cine', 'blindtest', 'rebus', 'expressions', 'zoom', 'survie', 'meninges'};
  static double _minHeightFor(RoomView room) => _compactGames.contains(room.live?['id']) ? 480.0 : _minPlayHeight;
  // Toujours la même structure (SingleChildScrollView), quelle que soit la hauteur : si on passait
  // de « game » à « défilement + game » quand le clavier s'ouvre (la hauteur baisse), le champ texte
  // était reconstruit, perdait le focus et le clavier se refermait aussitôt (Dessin sur Android).
  Widget _roomy(Widget game, [double minH = _minPlayHeight]) => LayoutBuilder(builder: (context, c) {
        if (!c.hasBoundedHeight) return game;
        return SingleChildScrollView(
          child: SizedBox(height: math.max(c.maxHeight, minH), child: game),
        );
      });

  Widget _playGame(RoomView room) {
    final live = room.live;
    final host = room.hostPid == _myPid;
    switch (live?['id']) {
      case 'quiz':
        return QuizPlay(
          room: room,
          q: QuizState.fromJson(live!),
          you: _you == null ? null : QuizYou.fromJson(_you!),
          isHost: host,
          send: _sock.send,
        );
      case 'quidenous':
        return QdnPlay(room: room, live: live!, you: _you, myPid: _myPid, isHost: host, send: _sock.send);
      case 'droles':
        return DrlPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'reflexes':
        return RfxPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'dessin':
        return DsnPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'justeprix':
        return JpPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'quiadit':
        return QadPlay(room: room, live: live!, you: _you, myPid: _myPid, isHost: host, send: _sock.send);
      case 'photoroulette':
        return PhrPlay(room: room, live: live!, you: _you, myPid: _myPid, isHost: host, send: _sock.send);
      case 'calcul':
        return CalcPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'memoire':
        return MemPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'preferences':
        return PrfPlay(room: room, live: live!, you: _you, myPid: _myPid, isHost: host, send: _sock.send);
      case 'zoom':
        return ZoomPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'survie':
        return SurvPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'meninges':
        return MngPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'cine':
        return CinePlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'blindtest':
        return BtPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'rebus':
        return RbsPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'expressions':
        return ExpPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'pioche':
        return PchPlay(room: room, live: live!, you: _you, myPid: _myPid, isHost: host, send: _sock.send);
      case 'oie':
        return OiePlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'chevaux':
        return ChvPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'serpents':
        return SnkPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'yams':
        return YmsPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'skipbroc':
        return SbrPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'scrabroc':
        return ScrPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'pouilleux':
        return PouPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'tas':
        return TasPlay(room: room, live: live!, you: _you, isHost: host, send: _sock.send);
      case 'bluff':
        return BlfPlay(room: room, live: live!, you: _you, myPid: _myPid, isHost: host, send: _sock.send);
      case 'chiffres':
        return CelPlay(room: room, live: live!, you: _you, myPid: _myPid, isHost: host, send: _sock.send);
      case 'loto':
        return LotoPlay(room: room, live: live!, you: _you, myPid: _myPid, isHost: host, send: _sock.send);
    }
    return const SizedBox.shrink();
  }

  Widget _form() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 40, 22, 30),
      children: [
        const PhoneUpdateBanner(),
        const Center(child: PbLogo(size: 38)),
        const SizedBox(height: 26),
        _NearbyRooms(
          rooms: _nearby,
          myPerm: _myPermCodes(),
          onPick: (code) {
            setState(() => _code.text = code);
            _join();
          },
        ),
        Text('Code affiché sur la TV (ou nom du salon permanent)', style: Pb.t(16, weight: 600, color: Pb.muted)),
        const SizedBox(height: 8),
        TextField(
          controller: _code,
          maxLength: 12,
          onChanged: (_) => setState(() {}),
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')),
            TextInputFormatter.withFunction((o, n) => n.copyWith(text: n.text.toUpperCase())),
          ],
          style: Pb.t(_code.text.length > 6 ? 30 : 40, weight: 700, color: Pb.yellow)
              .copyWith(letterSpacing: _code.text.length > 6 ? 4 : 14),
          decoration: const InputDecoration(hintText: 'ABCD', counterText: ''),
        ),
        // Appli téléphone : scanner le QR de la TV au lieu de taper le code
        if (isPhoneApp) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final code = await scanRoomCode(context);
              if (code == null || !mounted) return;
              setState(() => _code.text = code);
            },
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Scanner le QR de la TV'),
          ),
        ],
        // Salon permanent : mot de passe (sauf si ce téléphone y est déjà venu)
        if (_isPerm(_cleanCode(_code.text))) ...[
          const SizedBox(height: 14),
          TextField(
            controller: _pw,
            obscureText: true,
            style: Pb.t(20),
            decoration: InputDecoration(
              labelText: 'Mot de passe du salon 🔒',
              helperText: _mtoken(_cleanCode(_code.text)) != null ? 'Tu es déjà venu ici : pas besoin du mot de passe' : null,
              helperStyle: Pb.t(14, color: Pb.green),
            ),
          ),
        ],
        const SizedBox(height: 24),
        ProfileEditor(
          profile: _profile,
          onChanged: () {
            setState(() {});
            if (_prefs != null) _profile.save(_prefs!);
          },
        ),
        if (_formError != null) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Pb.red.withValues(alpha: .18), borderRadius: BorderRadius.circular(14)),
            child: Text(_formError!, style: Pb.t(16, color: const Color(0xFFFFB3B3))),
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: _join, child: const Text("C'est parti !")),
        const SizedBox(height: 12),
        const Center(child: HomeIconButton()),
      ],
    );
  }
}

class _ProfileSheet extends StatefulWidget {
  const _ProfileSheet({required this.draft});
  final Profile draft;

  @override
  State<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<_ProfileSheet> {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Mon profil', textAlign: TextAlign.center, style: Pb.t(24, weight: 700)),
            const SizedBox(height: 18),
            ProfileEditor(profile: widget.draft, onChanged: () => setState(() {})),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: widget.draft.name.trim().isEmpty ? null : () => Navigator.pop(context, true),
              child: const Text('Enregistrer'),
            ),
          ]),
        ),
      ),
    );
  }
}

class _LobbyView extends StatelessWidget {
  const _LobbyView({
    required this.room,
    required this.myPid,
    required this.onEdit,
    required this.onLeave,
    required this.send,
    required this.phoneSfx,
    required this.onPhoneSfx,
    required this.turnAlert,
    required this.onTurnAlert,
    required this.answerSfx,
    required this.onAnswerSfx,
    required this.onStats,
  });

  final VoidCallback onStats;

  final bool phoneSfx, turnAlert, answerSfx;
  final ValueChanged<bool> onPhoneSfx, onTurnAlert, onAnswerSfx;
  final RoomView room;
  final String? myPid;
  final VoidCallback onEdit;
  final VoidCallback onLeave;
  final void Function(Map<String, dynamic>) send;

  @override
  Widget build(BuildContext context) {
    final me = room.players.where((p) => p.pid == myPid).firstOrNull;
    final isHost = myPid != null && room.hostPid == myPid;
    final game = room.game;

    Widget option(MapEntry<String, GameOption> e) => LayoutBuilder(
        builder: (context, box) => _manyValues(e.value) || !_chipsFit(context, e.value, box.maxWidth)
        ? _OptionDropdown(label: e.value.label, values: e.value.values, value: room.options[e.key] ?? e.value.def,
            onChanged: (v) => send({'t': 'game_option', 'key': e.key, 'value': v}))
        : Row(children: [
            Text(e.value.label, style: Pb.t(16, weight: 600, color: Pb.muted)),
            const Spacer(),
            for (final v in e.value.values)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text('$v', style: Pb.t(15, weight: 600)),
                  selected: room.options[e.key] == v,
                  showCheckmark: false,
                  selectedColor: Pb.cyan,
                  labelStyle: TextStyle(color: room.options[e.key] == v ? Pb.bg : Pb.text),
                  backgroundColor: Pb.bg2,
                  side: BorderSide.none,
                  onSelected: (_) => send({'t': 'game_option', 'key': e.key, 'value': v}),
                ),
              ),
          ]));

    Widget switchTile(String title, bool value, ValueChanged<bool> onChanged, {String? subtitle}) => SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          dense: true,
          value: value,
          activeThumbColor: Pb.pink,
          onChanged: onChanged,
          title: Text(title, style: Pb.t(15, weight: 600)),
          subtitle: subtitle == null ? null : Text(subtitle, style: Pb.t(13, color: Pb.muted)),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 24),
      children: [
        const PhoneUpdateBanner(),
        // ---- Moi (compact) ----
        if (me != null)
          Row(children: [
            PbAvatar(size: 48, emoji: me.emoji, color: me.color, photoPath: me.photo),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(me.name, style: Pb.t(20, weight: 700), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(isHost ? '👑 Hôte · salon ${room.code}' : 'Salon ${room.code}', style: Pb.t(14, color: Pb.muted)),
              ]),
            ),
            IconButton.filledTonal(
              onPressed: onEdit,
              style: IconButton.styleFrom(backgroundColor: Pb.card),
              icon: const Icon(Icons.edit_rounded, color: Pb.muted, size: 20),
              tooltip: 'Modifier mon profil',
            ),
          ]),
        if (!room.tvConnected && !room.perm) ...[
          const SizedBox(height: 10),
          Text('📺 La TV n’est plus connectée au salon', textAlign: TextAlign.center, style: Pb.t(15, color: Pb.yellow)),
        ],
        const SizedBox(height: 16),

        // ---- Jeu : toujours ouvert ----
        if (isHost) ...[
          _GamePicker(room: room, send: send),
          if (game != null && game.options.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
              decoration: BoxDecoration(color: Pb.card, borderRadius: BorderRadius.circular(18)),
              child: Column(children: [
                for (final (i, e) in game.options.entries.indexed) ...[
                  if (i > 0) Divider(height: 1, color: Pb.text.withValues(alpha: .07)),
                  Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: option(e)),
                ],
                // Loto d'un salon permanent : expressions des numéros modifiables
                if (game.id == 'loto' && room.perm) ...[
                  Divider(height: 1, color: Pb.text.withValues(alpha: .07)),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LotoNicksPage(send: send))),
                    icon: const Icon(Icons.edit_note_rounded, color: Pb.cyan),
                    label: Text('Expressions des numéros', style: Pb.t(16, weight: 600, color: Pb.cyan)),
                  ),
                ],
              ]),
            ),
          const SizedBox(height: 12),
          SizedBox(
            height: 58,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Pb.green,
                foregroundColor: const Color(0xFF06301A),
                disabledBackgroundColor: Pb.card,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                textStyle: Pb.t(20, weight: 700),
              ),
              onPressed: game == null || !game.ready ? null : () => send({'t': 'start_game'}),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.play_arrow_rounded, size: 30),
                const SizedBox(width: 6),
                Flexible(child: Text(game == null ? 'Lancer' : 'Lancer ${game.title}', maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ),
          ),
          if (game != null && !game.bots && room.hasBots)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('🤖 Les robots ne jouent pas à ce jeu : ils attendent au salon.',
                  textAlign: TextAlign.center, style: Pb.t(14, color: Pb.muted)),
            ),
        ] else
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: Pb.card.withValues(alpha: .7), borderRadius: BorderRadius.circular(20)),
            child: Column(children: [
              if (game != null) Text(game.emoji, style: const TextStyle(fontSize: 44)),
              const SizedBox(height: 6),
              Text(game?.title ?? '', style: Pb.t(22, weight: 700)),
              const SizedBox(height: 6),
              Text(
                '${room.host?.name ?? 'L’hôte'} choisit le jeu…\n${room.perm ? 'Ça va commencer !' : 'Regarde la TV !'}',
                textAlign: TextAlign.center,
                style: Pb.t(16, color: Pb.muted),
              ),
            ]),
          ),
        const SizedBox(height: 14),

        // ---- Joueurs ----
        _Section(
          key: const ValueKey('sec_joueurs'),
          title: '👥 Joueurs',
          initiallyOpen: !isHost,
          header: _FacePile(players: room.players),
          trailing: '${room.players.length}/${room.maxPlayers}',
          children: [
            for (final p in room.players)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  PbAvatar(size: 38, emoji: p.emoji, color: p.color, photoPath: p.photo, dimmed: !p.connected),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '${p.name}${p.pid == room.hostPid ? '  👑' : ''}${p.pid == myPid ? '  (toi)' : ''}'),
                        if (p.bot != null) TextSpan(text: '  robot ${p.bot == 'facile' ? 'Facile' : 'Malin'}', style: Pb.t(13, weight: 600, color: Pb.cyan)),
                      ]),
                      style: Pb.t(17, weight: 500, color: p.connected ? Pb.text : Pb.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (p.score > 0) Text(Pb.pts(p.score), style: Pb.t(15, weight: 600, color: Pb.yellow)),
                  if (isHost && p.pid != myPid)
                    IconButton(
                      tooltip: 'Retirer du salon',
                      icon: const Icon(Icons.close_rounded, color: Pb.muted, size: 20),
                      onPressed: () => _confirmKick(context, p),
                    )
                  else
                    const SizedBox(width: 12),
                ]),
              ),
            if (isHost && room.players.length < room.maxPlayers)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: OutlinedButton.icon(onPressed: () => _addBot(context), icon: const Text('🤖'), label: const Text('Ajouter un robot')),
              ),
            const SizedBox(height: 8),
            InviteButton(code: room.code, perm: room.perm),
          ],
        ),

        // ---- Soirée et équipes ----
        if (isHost || room.teams != null)
          _Section(
            key: const ValueKey('sec_soiree'),
            title: isHost ? '🎯 Soirée et équipes' : '👨‍👩‍👧 Équipes',
            initiallyOpen: !isHost,
            trailing: room.teams != null ? '${room.teams!.count} équipes' : null,
            children: [
              if (isHost) ...[
                OutlinedButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Pb.bg2,
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
                    builder: (_) => SoireePicker(room: room, send: send),
                  ),
                  icon: const Text('🎯'),
                  label: const Text('Soirée enchaînée (2 à 6 jeux)'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    send({'t': 'tv_board', 'on': !room.board});
                  },
                  icon: Text(room.board ? '✖️' : '📺'),
                  label: Text(room.board ? 'Cacher le classement de la TV' : 'Classement sur la TV'),
                ),
                const SizedBox(height: 10),
              ],
              PhoneTeams(room: room, myPid: myPid, isHost: isHost, send: send),
            ],
          ),

        // ---- Salon permanent ----
        if (room.perm)
          _Section(
            key: const ValueKey('sec_perm'),
            title: '🔒 Salon permanent',
            trailing: room.code,
            children: [
              Text(
                'Pas de TV chez toi ? Pendant la partie, touche « Voir l’écran du jeu » en haut. Pour le voir en grand : '
                'ouvre ${serverBase().host}/tv sur un PC ou une TV → Salon permanent → Ouvrir.',
                style: Pb.t(14, color: Pb.muted),
              ),
              switchTile('Sons et voix sur mon téléphone', phoneSfx, onPhoneSfx),
              TextButton.icon(
                onPressed: onStats,
                icon: const Text('🏆'),
                label: Text('Classements (du jour, de tous les temps)', style: Pb.t(15, weight: 600)),
              ),
            ],
          ),

        // ---- Mon téléphone ----
        _Section(
          key: const ValueKey('sec_tel'),
          title: '⚙️ Mon téléphone',
          trailing: 'sons, quitter',
          children: [
            switchTile('🔔 Son et vibration à mon tour', turnAlert, onTurnAlert, subtitle: 'Jeux de société au tour par tour'),
            switchTile('🔊 Petits sons de mes réponses', answerSfx, onAnswerSfx, subtitle: 'Bataille de méninges : juste / faux'),
            const Center(child: HomeIconButton()),
            TextButton(onPressed: onLeave, child: Text('🚪 Quitter le salon', style: Pb.t(16, color: Pb.red))),
          ],
        ),
      ],
    );
  }

  // Choix du niveau du robot
  Future<void> _addBot(BuildContext context) async {
    final level = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Pb.bg2,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('🤖 Ajouter un robot', style: Pb.t(22, weight: 700)),
            const SizedBox(height: 6),
            Text(
              'Il joue aux jeux de société (pas à Photo roulette ni au Loto en cartons papier). '
              'Pendant les autres jeux, il attend au salon. Retire-le avec la croix.',
              style: Pb.t(15, color: Pb.muted),
            ),
            const SizedBox(height: 16),
            for (final (id, title, sub) in const [
              ('facile', 'Facile', 'Joue un peu au hasard, oublie parfois « Dernière carte ! »'),
              ('malin', 'Malin', 'Réfléchit à ses coups, dénonce vite, vise les grosses cases'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: Pb.card,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => Navigator.pop(ctx, id),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: Pb.t(20, weight: 700)),
                        Text(sub, style: Pb.t(14, color: Pb.muted)),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
    if (level != null) send({'t': 'bot_add', 'level': level});
  }

  Future<void> _confirmKick(BuildContext context, PlayerView p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Pb.bg2,
        title: Text('Retirer ${p.name} ?', style: Pb.t(22, weight: 600)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Non')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Retirer')),
        ],
      ),
    );
    if (ok == true) send({'t': 'kick', 'pid': p.pid});
  }
}

/// Section repliable du salon (titre, résumé à droite, contenu au toucher)
class _Section extends StatefulWidget {
  const _Section({super.key, required this.title, required this.children, this.header, this.trailing, this.initiallyOpen = false});
  final String title;
  final Widget? header;
  final String? trailing;
  final bool initiallyOpen;
  final List<Widget> children;

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Pb.card,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _open = !_open);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(children: [
                Text(widget.title, style: Pb.t(17, weight: 600)),
                if (widget.header != null) ...[const SizedBox(width: 12), widget.header!],
                const Spacer(),
                if (widget.trailing != null) Text(widget.trailing!, style: Pb.t(14, color: Pb.muted)),
                AnimatedRotation(
                  turns: _open ? .5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.expand_more_rounded, color: Pb.muted),
                ),
              ]),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Avatars qui se chevauchent (5 premiers joueurs)
class _FacePile extends StatelessWidget {
  const _FacePile({required this.players});
  final List<PlayerView> players;

  @override
  Widget build(BuildContext context) {
    final shown = players.take(5).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 30,
      width: 34 + (shown.length - 1) * 20.0,
      child: Stack(clipBehavior: Clip.none, children: [
        for (final (i, p) in shown.indexed)
          Positioned(left: i * 20.0, child: PbAvatar(size: 30, emoji: p.emoji, color: p.color, photoPath: p.photo, dimmed: !p.connected)),
      ]),
    );
  }
}

/// Choix du jeu (hôte) : le jeu choisi, et la liste des jeux qui se déroule en le touchant
class _GamePicker extends StatefulWidget {
  const _GamePicker({required this.room, required this.send});
  final RoomView room;
  final void Function(Map<String, dynamic>) send;

  @override
  State<_GamePicker> createState() => _GamePickerState();
}

class _GamePickerState extends State<_GamePicker> {
  bool _open = false;
  String? _tab; // onglet affiché dans la liste (par défaut : celui du jeu choisi)

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final cur = room.games.where((g) => g.id == room.selectedGame).firstOrNull ?? room.games.first;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _GameTile(
        g: cur,
        players: room.playersFor(cur),
        selected: true,
        trailing: AnimatedRotation(
          turns: _open ? .5 : 0,
          duration: const Duration(milliseconds: 200),
          child: const Icon(Icons.expand_more_rounded, color: Pb.text, size: 30),
        ),
        onTap: () => setState(() {
          _open = !_open;
          _tab = null; // à l'ouverture : l'onglet du jeu choisi
        }),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: !_open
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(children: [
                  // Onglets : Jeux de société / Jeux fun
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [
                      for (final c in gameCategories) ...[
                        if (c != gameCategories.first) const SizedBox(width: 8),
                        Expanded(
                          child: _CatTab(
                            label: '${c.$3} ${c.$2}',
                            selected: c.$1 == (_tab ?? cur.cat),
                            onTap: () => setState(() => _tab = c.$1),
                          ),
                        ),
                      ],
                    ]),
                  ),
                  for (final g in room.games)
                    if (g.id != cur.id && g.cat == (_tab ?? cur.cat))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _GameTile(
                          g: g,
                          players: room.playersFor(g),
                          selected: false,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.send({'t': 'select_game', 'game': g.id});
                            setState(() => _open = false);
                          },
                        ),
                      ),
                ]),
              ),
      ),
      const SizedBox(height: 8),
    ]);
  }
}

/// Onglet de la liste des jeux (téléphone de l'hôte)
class _CatTab extends StatelessWidget {
  const _CatTab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Pb.pink : Pb.card.withValues(alpha: .7),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(label, textAlign: TextAlign.center, style: Pb.t(15, weight: 700, color: selected ? Pb.text : Pb.muted)),
        ),
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({required this.g, required this.players, required this.selected, required this.onTap, this.trailing});
  final GameInfo g;
  final int players; // joueurs connectés : en rouge si pas assez pour ce jeu
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Pb.cardHi : Pb.card.withValues(alpha: .7),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? Pb.pink : Colors.transparent, width: 2),
          ),
          child: Row(children: [
            Text(g.emoji, style: const TextStyle(fontSize: 30)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(g.title, style: Pb.t(18, weight: 600))),
                  const SizedBox(width: 8),
                  _MinPlayers(min: g.min, enough: players >= g.min),
                ]),
                Text(g.pitch, style: Pb.t(14, color: Pb.muted)),
              ]),
            ),
            if (!g.ready)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Pb.yellow.withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
                child: Text('Bientôt', style: Pb.t(12, weight: 600, color: Pb.yellow)),
              ),
            ?trailing,
          ]),
        ),
      ),
    );
  }
}

/// « 👥 3+ » : nombre de joueurs minimum, en rouge s'il en manque
class _MinPlayers extends StatelessWidget {
  const _MinPlayers({required this.min, required this.enough});
  final int min;
  final bool enough;

  @override
  Widget build(BuildContext context) {
    final c = enough ? Pb.muted : Pb.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: c.withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
      child: Text(min <= 1 ? '👥 dès 1' : '👥 $min+', style: Pb.t(12, weight: 600, color: c)),
    );
  }
}

class _NetPill extends StatelessWidget {
  const _NetPill({required this.state});
  final ValueNotifier<NetState> state;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: state,
      builder: (_, s, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: s == NetState.online
            ? const SizedBox.shrink()
            : Container(
                key: const ValueKey('off'),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(color: Pb.red.withValues(alpha: .9), borderRadius: BorderRadius.circular(20)),
                child: Text('Reconnexion…', style: Pb.t(14, weight: 600)),
              ),
      ),
    );
  }
}

/// Formulaire : « Salons disponibles ». Les salons normaux ouverts sur le même Wi-Fi (le
/// serveur ne montre jamais ceux des autres maisons), les salons permanents ouverts (protégés
/// par leur mot de passe) et ceux où ce téléphone est déjà entré. Un appui rejoint le salon.
class _NearbyRooms extends StatelessWidget {
  const _NearbyRooms({required this.rooms, required this.myPerm, required this.onPick});
  final List<Map<String, dynamic>>? rooms; // null = pas encore de réponse
  final List<String> myPerm;
  final void Function(String code) onPick;

  @override
  Widget build(BuildContext context) {
    final near = rooms ?? const [];
    final nearCodes = near.map((r) => r['code']).toSet();
    final mine = myPerm.where((c) => !nearCodes.contains(c)).toList();
    if (rooms == null && mine.isEmpty) return const SizedBox.shrink();

    Widget tile({required String code, required String title, required String sub, Widget? lead, bool highlight = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: highlight ? Pb.cardHi : Pb.card,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                HapticFeedback.selectionClick();
                onPick(code);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  if (lead != null) ...[lead, const SizedBox(width: 12)],
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: Pb.t(20, weight: 700, color: Pb.yellow).copyWith(letterSpacing: 2)),
                      Text(sub, style: Pb.t(14, color: Pb.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Pb.muted),
                ]),
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('📡 Salons disponibles', style: Pb.t(18, weight: 700)),
        const SizedBox(height: 8),
        for (final r in near)
          tile(
            code: r['code'] as String,
            highlight: true,
            title: r['code'] as String,
            lead: r['host'] is Map
                ? PbAvatar(size: 40, emoji: (r['host'] as Map)['emoji'] as String? ?? '🙂', color: ((r['host'] as Map)['color'] as num?)?.toInt() ?? 0)
                : const Text('📺', style: TextStyle(fontSize: 30)),
            sub: [
              if (r['perm'] == true) '🔒 permanent',
              '${r['players']} joueur${(r['players'] as num) > 1 ? 's' : ''}',
              if (r['host'] is Map) '👑 ${(r['host'] as Map)['name']}',
              if (r['playing'] != null) '🎮 ${r['playing']} en cours',
            ].join(' · '),
          ),
        if (rooms != null && near.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Aucun salon ouvert pour l’instant. Allume PartyBroc sur la TV, ou tape le code ci-dessous.',
                style: Pb.t(14, color: Pb.muted)),
          ),
        for (final c in mine)
          tile(code: c, title: c, sub: '🔒 Ton salon permanent', lead: const Text('🏠', style: TextStyle(fontSize: 30))),
      ]),
    );
  }
}

// Beaucoup de choix, ou des choix longs (playlists du Blind test) : une liste déroulante,
// les puces ne tiendraient pas sur une ligne
/// Les puces d'une option tiennent-elles sur une ligne ? (sinon : liste déroulante)
bool _chipsFit(BuildContext context, GameOption o, double maxWidth) {
  final scaler = MediaQuery.textScalerOf(context);
  double w(String s, double size) => (TextPainter(
        text: TextSpan(text: s, style: Pb.t(size, weight: 600)),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
      )..layout())
          .width;
  // libellé + marge, puis chaque puce : texte + rembourrage de la puce (≈ 34) + écart 6
  final need = w(o.label, 16) + 16 + o.values.fold<double>(0, (n, v) => n + w('$v', 15) + 40);
  return need <= maxWidth;
}

bool _manyValues(GameOption o) => o.values.length > 4 || o.values.fold<int>(0, (n, v) => n + '$v'.length) > 40;

class _OptionDropdown extends StatelessWidget {
  const _OptionDropdown({required this.label, required this.values, required this.value, required this.onChanged});
  final String label;
  final List<Object> values;
  final Object value;
  final ValueChanged<Object> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: Pb.t(16, weight: 600, color: Pb.muted)),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: Pb.card, borderRadius: BorderRadius.circular(14)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<Object>(
                value: values.contains(value) ? value : values.first,
                isExpanded: true,
                dropdownColor: Pb.bg2,
                borderRadius: BorderRadius.circular(14),
                iconEnabledColor: Pb.pink,
                menuMaxHeight: 420,
                style: Pb.t(16, weight: 600),
                items: [
                  for (final v in values)
                    DropdownMenuItem(
                      value: v,
                      child: Text('$v', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) onChanged(v);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
