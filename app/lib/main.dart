import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';

import 'api.dart';
import 'library.dart';
import 'mpris.dart';
import 'player.dart';
import 'settings.dart';
import 'theme.dart';
import 'ui/player_bar.dart';
import 'ui/shell.dart';
import 'env.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Depuración: MILIAN_MUSIC_SLOWANIM=10 ralentiza las animaciones.
  final slow = double.tryParse(env('MILIAN_MUSIC_SLOWANIM') ?? '');
  if (slow != null) timeDilation = slow;
  MediaKit.ensureInitialized();
  if (!webDemo) {
    await _ensureBackend();
    Api.instance.restartBackend = _restartBackend;
  }

  final settings = AppSettings.instance;
  await settings.load();

  final controller = PlayerController()
    ..autoRadioEnabled = (() => settings.autoRadio)
    ..onVolumeChanged = (v) {
      if ((v - settings.volume).abs() >= 1) settings.update((s) => s.volume = v);
    };
  await controller.setVolume(settings.volume);

  // Color de la portada actual → tema dinámico / modo inmersivo
  controller.trackNotifier.addListener(() async {
    final c = await CoverColors.of(controller.trackNotifier.value?.thumbnail);
    settings.setDynamicSeed(c);
  });

  if (!webDemo) {
    try {
      Mpris(controller);
    } catch (e) {
      debugPrint('MPRIS no disponible: $e');
    }
  }

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider.value(value: controller),
      ChangeNotifierProvider(create: (_) => LibraryStore()),
      ChangeNotifierProvider(create: (_) => PanelState()),
    ],
    child: const MusicApp(),
  ));
}

/// Arranca de nuevo el backend y espera a que responda (máx. ~15 s).
Future<void> _restartBackend() async {
  debugPrint('Backend sin respuesta: reiniciándolo');
  Api.instance.restartBackend = null; // evita recursión mientras arranca
  try {
    // Si acabamos de lanzar uno, solo esperamos a que termine de arrancar.
    final recent = _lastSpawn != null && DateTime.now().difference(_lastSpawn!) < const Duration(seconds: 20);
    if (!recent) await _ensureBackend();
    for (var i = 0; i < 60; i++) {
      try {
        await Api.instance.apiVersion();
        return;
      } on ApiException {
        await Future.delayed(const Duration(milliseconds: 250));
      }
    }
  } finally {
    Api.instance.restartBackend = _restartBackend;
  }
}

DateTime? _lastSpawn;


/// Carpeta del backend. Orden: YTM_BACKEND_DIR, junto al ejecutable (versión
/// descargada: bundle/../backend), estructura del código fuente
/// (app/build/linux/x64/release/bundle → ../../../../../backend) y la
/// instalación en ~/.local/share/milian-music/backend.
String? findBackendDir() {
  final exeDir = File(Platform.resolvedExecutable).parent.path;
  final home = env('HOME') ?? '';
  final candidates = [
    ?env('YTM_BACKEND_DIR'),
    '$exeDir/backend',
    '$exeDir/../backend',
    '$exeDir/../../../../../backend',
    '$home/.local/share/milian-music/backend',
  ];
  for (final c in candidates) {
    if (File('$c/server.py').existsSync() && File('$c/.venv/bin/python').existsSync()) {
      return Directory(c).absolute.path;
    }
  }
  return null;
}

/// Versión mínima de la API del backend que necesita esta app.
const _requiredApi = 10;

/// Arranca el backend Python si no está corriendo, o lo reinicia si es una
/// versión antigua (le faltarían endpoints). El backend se apaga solo cuando
/// esta app termina (vigila nuestro PID).
Future<void> _ensureBackend() async {
  try {
    final v = await Api.instance.apiVersion();
    if (v >= _requiredApi) {
      // Ya está corriendo y al día: registrarnos para que no se apague
      // mientras esta app siga abierta.
      await Api.instance.attach(pid);
      return;
    }
    // Desactualizado: pedirle que se cierre (o forzarlo si no sabe hacerlo)
    try {
      await Api.instance.shutdown();
    } catch (_) {
      await Process.run('fuser', ['-k', '$backendPort/tcp']);
    }
    for (var i = 0; i < 20; i++) {
      await Future.delayed(const Duration(milliseconds: 150));
      try {
        Api.instance.resetConnections();
        await Api.instance.apiVersion();
      } on ApiException {
        break; // ya no responde
      }
    }
  } on ApiException {
    // no está corriendo
  }
  Api.instance.resetConnections();
  final dir = findBackendDir();
  if (dir == null) {
    backendProblem = 'No se encontró el backend (carpeta "backend" con su entorno .venv). '
        'Ejecuta ./install.sh en la carpeta de la app.';
    debugPrint(backendProblem);
    return;
  }
  final python = '$dir/.venv/bin/python';
  _lastSpawn = DateTime.now();
  await Process.start(
    python,
    ['server.py', '--parent-pid', '$pid'],
    environment: {'YTM_PORT': '$backendPort'},
    workingDirectory: dir,
    mode: ProcessStartMode.detached,
  );
}

class MusicApp extends StatelessWidget {
  const MusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSettings>();
    final theme = s.theme;
    return MaterialApp(
      title: webDemo ? 'Milian Music · Demo' : 'Música',
      debugShowCheckedModeBanner: false,
      theme: theme,
      themeAnimationDuration: const Duration(milliseconds: 350),
      builder: (context, child) {
        final pal = context.pal;
        // Fondo de la ventana (translúcido si el tema es "cristal").
        return ColoredBox(
          color: s.layout == AppLayout.inmersiva ? Colors.transparent : pal.background,
          child: ScaffoldMessenger(
            child: Scaffold(backgroundColor: Colors.transparent, body: child!),
          ),
        );
      },
      home: const LoginGate(),
    );
  }
}
