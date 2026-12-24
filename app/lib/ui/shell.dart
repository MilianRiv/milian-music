import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../library.dart';
import '../player.dart';
import '../settings.dart';
import '../theme.dart';
import 'lottie_preview.dart';
import 'anim.dart';
import 'nav.dart';
import 'pages.dart';
import 'player_bar.dart';
import 'settings_page.dart';
import 'sidebar.dart';
import 'widgets.dart';
import '../demo/demo_ui.dart';
import '../env.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.account});
  final AccountInfo account;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    context.read<LibraryStore>().load();
    if (webDemo) {
      final player = context.read<PlayerController>();
      Api.instance.playlist('RDmix1').then((c) => player.cueList(c.tracks));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showDemoWelcome(context);
      });
    }
    // Depuración: MILIAN_MUSIC_START=settings | search | playlist:<id> | album:<id> | artist:<id>
    final start = env('MILIAN_MUSIC_START');
    if (start != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final (kind, id) = start.contains(':')
            ? (start.split(':')[0], start.split(':')[1])
            : (start, '');
        switch (kind) {
          case 'settings':
            goSettings();
          case 'search':
            AppNav.searchQuery.value = id;
            goSearch();
          case 'playlist':
            AppNav.push(CollectionPage.playlist(id, ''));
          case 'album':
            AppNav.push(CollectionPage.album(id, ''));
          case 'artist':
            AppNav.push(ArtistPage(id: id, title: ''));
          case 'queue':
            context.read<PanelState>().show(RightPanelTab.queue);
          case 'settingsToggle':
            goSettings();
            Future.delayed(const Duration(seconds: 3), goSettings);
          case 'timing':
            Future.delayed(const Duration(seconds: 8), () async {
              if (!mounted) return;
              final c = context.read<PlayerController>();
              for (var i = 0; i < 3; i++) {
                final sw = Stopwatch()..start();
                await c.next();
                while (!c.playing && sw.elapsed < const Duration(seconds: 20)) {
                  await Future.delayed(const Duration(milliseconds: 20));
                }
                debugPrint(
                  'TIMING siguiente #$i: ${sw.elapsedMilliseconds} ms (${c.current?.title})',
                );
                await Future.delayed(const Duration(seconds: 5));
              }
            });
          case 'goAlbum':
          case 'goArtist':
            Future.delayed(const Duration(seconds: 5), () {
              if (!mounted) return;
              final t = context.read<PlayerController>().current;
              if (t == null) return;
              kind == 'goAlbum'
                  ? goToAlbum(context, t)
                  : goToArtist(context, t, null);
            });
          case 'like':
            // Pulsa el corazón de la barra inferior (simula el clic del usuario).
            Future.delayed(const Duration(seconds: 6), () {
              if (!mounted) return;
              final c = context.read<PlayerController>();
              final t = c.current;
              if (t != null && t.liked) {
                c.toggleLikeFor(t); // empezar desde "no me gusta"
              }
              Future.delayed(
                const Duration(milliseconds: 500),
                () => debugLikeTap.value++,
              );
            });
          case 'about':
            goAbout();
          case 'lottie':
            AppNav.push(
              const SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: LottiePreview(),
              ),
            );
          case 'fullvideo':
            Future.delayed(const Duration(seconds: 4), () {
              if (!mounted) return;
              openFullscreenPlayer(context);
              context.read<PlayerController>().setVideoMode(true);
            });
          case 'full':
            Future.delayed(const Duration(seconds: 4), () {
              if (mounted) openFullscreenPlayer(context);
            });
        }
      });
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _searchFocus.dispose();
    super.dispose();
  }

  bool get _typing {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx != null &&
        (ctx.widget is EditableText ||
            ctx.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent) return false;
    final c = context.read<PlayerController>();
    final k = HardwareKeyboard.instance;
    final ctrl = k.isControlPressed;
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.space && !_typing && !ctrl) {
      c.playPause();
      return true;
    }
    if (ctrl) {
      if (key == LogicalKeyboardKey.arrowRight) return _do(c.next);
      if (key == LogicalKeyboardKey.arrowLeft) return _do(c.previous);
      if (key == LogicalKeyboardKey.arrowUp) {
        return _do(() => c.setVolume((c.volume + 5).clamp(0, 100)));
      }
      if (key == LogicalKeyboardKey.arrowDown) {
        return _do(() => c.setVolume((c.volume - 5).clamp(0, 100)));
      }
      if (key == LogicalKeyboardKey.keyL) return _do(c.toggleLike);
      if (key == LogicalKeyboardKey.keyS) return _do(c.toggleShuffle);
      if (key == LogicalKeyboardKey.keyR) return _do(c.cycleRepeat);
      if (key == LogicalKeyboardKey.keyK || key == LogicalKeyboardKey.keyF) {
        return _do(() => _searchFocus.requestFocus());
      }
      if (key == LogicalKeyboardKey.comma) return _do(goSettings);
    }
    if (key == LogicalKeyboardKey.f11) {
      return _do(() => openFullscreenPlayer(context));
    }
    if (key == LogicalKeyboardKey.escape) {
      final panel = context.read<PanelState>();
      if (panel.narrow && panel.overlayOpen) return _do(panel.close);
    }
    if (k.isAltPressed && key == LogicalKeyboardKey.arrowLeft) {
      return _do(AppNav.back);
    }
    return false;
  }

  bool _do(VoidCallback f) {
    f();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final layout = context.select<AppSettings, AppLayout>((s) => s.layout);
    final showRight = context.select<AppSettings, bool>(
      (s) => s.showRightPanel,
    );
    final hasTrack = context.select<PlayerController, bool>(
      (c) => c.current != null,
    );

    final main = _MainArea(searchFocus: _searchFocus, account: widget.account);

    final panel = context.watch<PanelState>();

    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final narrow = w <= 1180;
        if (panel.narrow != narrow) {
          panel.narrow = narrow;
          if (!narrow) panel.overlayOpen = false;
        }
        final rightOk = showRight && hasTrack && !narrow;
        final overlayOk = narrow && panel.overlayOpen && hasTrack;

        Widget body;
        switch (layout) {
          case AppLayout.clasica:
            body = Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      SizedBox(
                        width: w > 1000 ? 260 : 76,
                        child: Sidebar(compact: w <= 1000, panels: false),
                      ),
                      VerticalDivider(width: 1, color: context.pal.divider),
                      Expanded(
                        child: Container(
                          color: context.pal.surface,
                          child: main,
                        ),
                      ),
                      if (rightOk) ...[
                        VerticalDivider(width: 1, color: context.pal.divider),
                        SizedBox(
                          width: 340,
                          child: Container(
                            color: context.pal.surface,
                            child: const NowPlayingPanel(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (hasTrack)
                  Container(
                    decoration: BoxDecoration(
                      color: context.pal.surface,
                      border: Border(
                        top: BorderSide(color: context.pal.divider),
                      ),
                    ),
                    child: const PlayerBar(),
                  ),
              ],
            );
          case AppLayout.paneles:
          case AppLayout.compacta:
          case AppLayout.inmersiva:
            final compactSide = layout == AppLayout.compacta || w < 960;
            body = Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          width: compactSide ? 76 : (w > 1500 ? 340 : 290),
                          child: Sidebar(compact: compactSide),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Panel(child: main)),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          child: rightOk
                              ? Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: SizedBox(
                                    width: layout == AppLayout.compacta
                                        ? 320
                                        : 350,
                                    child: const Panel(
                                      child: NowPlayingPanel(),
                                    ),
                                  ),
                                )
                              : const SizedBox(width: 0),
                        ),
                      ],
                    ),
                  ),
                  if (hasTrack)
                    const PlayerBar()
                  else
                    const SizedBox(height: 8),
                ],
              ),
            );
        }

        // Panel flotante (cola / letra / reproduciendo) cuando no cabe fijo.
        body = Stack(
          children: [
            Positioned.fill(child: body),
            if (overlayOk) ...[
              Positioned.fill(
                bottom: 88,
                child: GestureDetector(
                  onTap: panel.close,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 200),
                    builder: (context, v, _) => ColoredBox(
                      color: Colors.black.withValues(alpha: .35 * v),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                bottom: 96,
                width: w < 420 ? w - 16 : 380,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1, end: 0),
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, child) => Transform.translate(
                    offset: Offset(v * 60, 0),
                    child: Opacity(opacity: 1 - v, child: child),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    elevation: 18,
                    shadowColor: Colors.black,
                    borderRadius: BorderRadius.circular(appRadius(context)),
                    child: Panel(
                      color: context.pal.surface.withValues(alpha: 1),
                      child: const NowPlayingPanel(),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );

        if (layout == AppLayout.inmersiva) {
          final pal = context.pal;
          return Stack(
            children: [
              const Positioned.fill(child: ImmersiveBackground()),
              Theme(
                data: Theme.of(
                  context,
                ).copyWith(extensions: [pal.glass ? pal : pal.withGlass(.5)]),
                child: body,
              ),
            ],
          );
        }
        return body;
      },
    );
  }
}

/// Área de contenido: barra superior + navegador de páginas.
class _MainArea extends StatelessWidget {
  const _MainArea({required this.searchFocus, required this.account});
  final FocusNode searchFocus;
  final AccountInfo account;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TopBar(searchFocus: searchFocus, account: account),
        Expanded(
          child: Navigator(
            key: AppNav.key,
            observers: [NavObserver()],
            onGenerateRoute: (_) =>
                AppNav.route(const HomePage(), name: 'home'),
          ),
        ),
      ],
    );
  }
}

class _TopBar extends StatefulWidget {
  const _TopBar({required this.searchFocus, required this.account});
  final FocusNode searchFocus;
  final AccountInfo account;
  @override
  State<_TopBar> createState() => _TopBarState();
}

class _TopBarState extends State<_TopBar> {
  final _ctrl = TextEditingController();
  Timer? _debounce;

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 380), () => _submit(q));
  }

  void _submit(String q) {
    AppNav.searchQuery.value = q;
    if (AppNav.section.value != 'search' ||
        (AppNav.key.currentState?.canPop() ?? false)) {
      goSearch();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Row(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: AppNav.canPop,
            builder: (context, canPop, _) => _RoundBtn(
              icon: Icons.chevron_left_rounded,
              tooltip: 'Atrás (Alt+←)',
              onTap: canPop ? AppNav.back : null,
            ),
          ),
          const SizedBox(width: 8),
          _RoundBtn(icon: Icons.home_rounded, tooltip: 'Inicio', onTap: goHome),
          const SizedBox(width: 12),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: SizedBox(
                height: 44,
                child: TextField(
                  controller: _ctrl,
                  focusNode: widget.searchFocus,
                  onChanged: _onChanged,
                  onSubmitted: _submit,
                  onTap: () {
                    if (AppNav.section.value != 'search') goSearch();
                  },
                  style: const TextStyle(fontSize: 14.5),
                  decoration: InputDecoration(
                    hintText: '¿Qué quieres escuchar?',
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: pal.textMuted,
                    ),
                    suffixIcon: ValueListenableBuilder(
                      valueListenable: _ctrl,
                      builder: (context, v, _) => v.text.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Center(
                                widthFactor: 1,
                                child: Text(
                                  'Ctrl K',
                                  style: TextStyle(
                                    color: pal.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            )
                          : IconButton(
                              iconSize: 18,
                              onPressed: () {
                                _ctrl.clear();
                                AppNav.searchQuery.value = '';
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          if (webDemo) ...[const DemoDownloadButton(), const SizedBox(width: 8)],
          ValueListenableBuilder<String>(
            valueListenable: AppNav.section,
            builder: (context, section, _) => _RoundBtn(
              icon: Icons.tune_rounded,
              tooltip: 'Temas y ajustes (Ctrl+,)',
              onTap: goSettings,
              active: section == 'settings',
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: widget.account.name,
            offset: const Offset(0, 48),
            onSelected: (v) {
              if (v == 'settings') goSettings();
              if (v == 'library') goLibrary();
              if (v == 'about') goAbout();
              if (v == 'logout') widget.account.logout();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text(
                  widget.account.name,
                  style: TextStyle(color: pal.textMuted),
                ),
              ),
              const PopupMenuItem(
                value: 'library',
                child: Text('Tu biblioteca'),
              ),
              const PopupMenuItem(
                value: 'settings',
                child: Text('Temas y ajustes'),
              ),
              const PopupMenuItem(value: 'about', child: Text('Acerca de')),
              if (!webDemo) ...[
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'logout',
                  child: Text('Desconectar cuenta'),
                ),
              ],
            ],
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: pal.surfaceHigh,
                shape: BoxShape.circle,
              ),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: pal.accent,
                backgroundImage: widget.account.photo != null
                    ? NetworkImage(widget.account.photo!)
                    : null,
                child: widget.account.photo == null
                    ? Text(
                        widget.account.name.isEmpty
                            ? '?'
                            : widget.account.name[0],
                        style: TextStyle(
                          color: pal.onAccent,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.active = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? pal.text : pal.surfaceHigh,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(
              icon,
              size: 22,
              color: active
                  ? pal.surface.withValues(alpha: 1)
                  : (onTap == null
                        ? pal.textMuted.withValues(alpha: .4)
                        : pal.text),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sesión
// ---------------------------------------------------------------------------

/// Decide qué mostrar: la app (si hay sesión) o la pantalla de conexión.
class LoginGate extends StatefulWidget {
  const LoginGate({super.key});
  @override
  State<LoginGate> createState() => _LoginGateState();
}

class _LoginGateState extends State<LoginGate> {
  Map<String, dynamic>? _account;
  bool _checking = true;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() => _checking = true);
    Map<String, dynamic>? st;
    for (var i = 0; i < 20 && st == null; i++) {
      try {
        st = await Api.instance.status();
      } on ApiException {
        await Future.delayed(const Duration(seconds: 1));
      }
    }
    if (!mounted) return;
    setState(() {
      _account = st?['loggedIn'] == true ? st : null;
      _checking = false;
    });
    _maybeRestore();
  }

  void _maybeRestore() {
    if (_account == null || _restored) return;
    _restored = true;
    if (AppSettings.instance.restoreSession) {
      context.read<PlayerController>().restoreSession();
    }
  }

  Future<void> _logout() async {
    await context.read<PlayerController>().player.stop();
    await Api.instance.logout();
    if (mounted) setState(() => _account = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Center(child: MusicLoader(size: 120, label: 'Conectando…'));
    }
    if (_account != null) {
      final info = AccountInfo(
        name: demoMode ? 'Tu cuenta' : (_account!['name']?.toString() ?? 'Tu cuenta'),
        photo: demoMode ? null : _account!['photo'] as String?,
        logout: _logout,
      );
      return Provider<AccountInfo?>.value(
        value: info,
        child: AppShell(account: info),
      );
    }
    return ConnectScreen(
      onConnected: (acc) {
        setState(() => _account = acc);
        _maybeRestore();
      },
    );
  }
}

enum _Phase { idle, connecting, waiting, error }

/// Pantalla "Conectar": toma la sesión del navegador o abre el login de
/// Google en él y espera a que la sesión aparezca.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key, required this.onConnected});
  final void Function(Map<String, dynamic> account) onConnected;
  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  List<Map<String, dynamic>> _browsers = [];
  String _browser = 'firefox';
  _Phase _phase = _Phase.idle;
  String? _message;
  Timer? _poll;
  DateTime? _waitStarted;
  static const _waitLimit = Duration(minutes: 5);

  @override
  void initState() {
    super.initState();
    Api.instance
        .authBrowsers()
        .then((b) {
          if (!mounted) return;
          setState(() {
            _browsers = b
                .where((x) => x['hasProfile'] == true || x['canOpen'] == true)
                .toList();
            // El navegador predeterminado del sistema primero; si no, el primero disponible.
            final def = _browsers.where((x) => x['default'] == true);
            if (def.isNotEmpty) {
              _browser = def.first['id'] as String;
            } else if (_browsers.isNotEmpty &&
                !_browsers.any((x) => x['id'] == _browser)) {
              _browser = _browsers.first['id'] as String;
            }
          });
        })
        .catchError((Object e) {
          if (mounted) {
            setState(() {
              _phase = _Phase.error;
              _message = backendProblem ?? '$e';
            });
          }
        });
  }

  // ---- modo manual: pegar encabezados ----
  bool _manual = false;
  final _headersCtrl = TextEditingController();

  Future<void> _connectManual() async {
    final text = _headersCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _phase = _Phase.connecting;
      _message = null;
    });
    try {
      final acc = await Api.instance.authPaste(text);
      if (mounted) widget.onConnected(acc);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.error;
          _message = e.message;
        });
      }
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  String get _browserName => (_browsers.firstWhere(
    (b) => b['id'] == _browser,
    orElse: () => {'name': _browser},
  )['name']).toString();

  Future<void> _connect() async {
    setState(() {
      _phase = _Phase.connecting;
      _message = null;
    });
    final ok = await _tryOnce();
    if (ok || !mounted || _phase == _Phase.error) return;
    await _openAndWait();
  }

  Future<void> _openAndWait() async {
    try {
      await Api.instance.authOpen(_browser);
    } catch (e) {
      setState(() {
        _phase = _Phase.error;
        _message = 'No se pudo abrir $_browserName: $e';
      });
      return;
    }
    setState(() {
      _phase = _Phase.waiting;
      _waitStarted = DateTime.now();
    });
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) async {
      if (_phase != _Phase.waiting) return;
      if (DateTime.now().difference(_waitStarted!) > _waitLimit) {
        _cancel(
          msg: 'Se agotó el tiempo de espera. Vuelve a intentarlo cuando hayas iniciado sesión.',
        );
        return;
      }
      await _tryOnce(silentNoSession: true);
    });
  }

  Future<bool> _tryOnce({bool silentNoSession = false}) async {
    try {
      final acc = await Api.instance.authConnect(_browser);
      _poll?.cancel();
      if (mounted) widget.onConnected(acc);
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      if (e.statusCode == 409) {
        if (!silentNoSession) setState(() => _message = e.message);
      } else {
        _poll?.cancel();
        setState(() {
          _phase = _Phase.error;
          _message = e.message;
        });
      }
      return false;
    }
  }

  void _cancel({String? msg}) {
    _poll?.cancel();
    setState(() {
      _phase = msg == null ? _Phase.idle : _Phase.error;
      _message = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final busy = _phase == _Phase.connecting || _phase == _Phase.waiting;
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -.6),
          radius: 1.2,
          colors: [pal.accent.withValues(alpha: .25), Colors.transparent],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: 460,
            child: Panel(
              padding: const EdgeInsets.all(36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: pal.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      size: 40,
                      color: pal.onAccent,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Conecta tu cuenta',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Usamos la sesión de YouTube Music que ya tienes abierta en tu navegador. '
                    'Si no la tienes, abriremos la página de Google para que entres.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: pal.textMuted, height: 1.4),
                  ),
                  const SizedBox(height: 26),
                  DropdownMenu<String>(
                    width: 320,
                    enabled: !busy,
                    label: const Text('Navegador'),
                    initialSelection: _browser,
                    key: ValueKey(_browsers.length),
                    dropdownMenuEntries: [
                      for (final b in _browsers)
                        DropdownMenuEntry(
                          value: b['id'] as String,
                          label: b['name'] as String,
                        ),
                    ],
                    onSelected: (v) => setState(() => _browser = v ?? _browser),
                  ),
                  const SizedBox(height: 20),
                  if (_phase == _Phase.waiting) ...[
                    const WaveLoader(width: 300),
                    const SizedBox(height: 16),
                    Text(
                      'Inicia sesión en la ventana de $_browserName que se abrió.\n'
                      'Te conectaremos automáticamente en cuanto termines.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () => Api.instance.authOpen(_browser),
                          child: const Text('Abrir de nuevo'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => _cancel(),
                          child: const Text('Cancelar'),
                        ),
                      ],
                    ),
                  ] else
                    SizedBox(
                      width: 320,
                      height: 50,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        onPressed: busy || _browsers.isEmpty ? null : _connect,
                        icon: _phase == _Phase.connecting
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: pal.onAccent,
                                ),
                              )
                            : const Icon(Icons.login_rounded),
                        label: Text('Conectar con $_browserName'),
                      ),
                    ),
                  if (_message != null && _phase != _Phase.waiting) ...[
                    const SizedBox(height: 16),
                    Text(
                      _message!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _phase == _Phase.error
                            ? Colors.redAccent
                            : pal.textMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: busy
                        ? null
                        : () => setState(() => _manual = !_manual),
                    icon: Icon(
                      _manual ? Icons.expand_less_rounded : Icons.key_rounded,
                      size: 18,
                    ),
                    label: Text(
                      _manual
                          ? 'Ocultar modo manual'
                          : '¿No funciona? Conectar pegando encabezados',
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    child: !_manual
                        ? const SizedBox(width: double.infinity)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 8),
                              Text(
                                '1. Abre music.youtube.com con tu sesión iniciada.\n'
                                '2. Pulsa F12 → pestaña Red (Network) y recarga la página.\n'
                                '3. Elige una petición "browse" → Encabezados de la solicitud → '
                                'clic derecho → Copiar todo (o selecciónalos y cópialos).\n'
                                '4. Pégalos aquí. Se guardan solo en tu equipo.',
                                style: TextStyle(
                                  color: pal.textMuted,
                                  fontSize: 12.5,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _headersCtrl,
                                minLines: 4,
                                maxLines: 8,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'cookie: …\nx-goog-authuser: 0\n…',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton(
                                  onPressed: busy ? null : _connectManual,
                                  child: const Text('Conectar'),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
