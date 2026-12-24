import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';
import 'env.dart';

/// Interfaces (distribuciones de pantalla) disponibles.
enum AppLayout {
  paneles('Paneles', 'Biblioteca lateral, paneles redondeados y panel de reproducción a la derecha.'),
  clasica('Clásica', 'Barra de navegación con iconos y contenido a pantalla completa.'),
  compacta('Compacta', 'Biblioteca solo con portadas y listas densas: más contenido en pantalla.'),
  inmersiva('Inmersiva', 'La portada que suena se difumina detrás de toda la interfaz.');

  const AppLayout(this.label, this.description);
  final String label;
  final String description;
}

class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final instance = AppSettings._();

  static final _dir = '${env('HOME')}/.config/milian-music';
  static File get _file => File('$_dir/settings.json');

  // ---- preferencias persistidas ----
  String themeId = 'omarchy';
  AppLayout layout = AppLayout.paneles;
  Color? accentOverride;
  Color customAccent = const Color(0xFFE53935);
  Color customBase = const Color(0xFF15151C);
  bool glass = false;
  double glassOpacity = 0.72;
  double radius = 12;
  String font = 'omarchy'; // 'omarchy' | 'default' | nombre de familia
  bool dynamicHeaders = true;
  bool autoRadio = true;
  bool restoreSession = true;
  bool showRightPanel = true;
  double volume = 80;

  // ---- estado calculado ----
  String? omarchyFont;
  AppPalette? _omarchyPalette;
  Color? _dynamicSeed;
  List<String> availableFonts = [];

  Timer? _watch;
  DateTime? _lastWrite;
  String _omarchyStamp = '';

  Future<void> load() async {
    if (webDemo) {
      // Demo web: sin archivos ni fuentes del sistema; tema que cambia con la portada.
      themeId = 'dynamic';
      font = 'default';
      return;
    }
    _readFile();
    _omarchyPalette = OmarchyTheme.load();
    _omarchyStamp = OmarchyTheme.stamp();
    omarchyFont = await OmarchyTheme.font();
    availableFonts = await _detectFonts();
    await ensureFont(fontFamily);
    // Vigila cambios externos: el archivo de ajustes y `omarchy theme set`.
    _watch = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
  }

  void _readFile() {
    try {
      final j = jsonDecode(_file.readAsStringSync()) as Map<String, dynamic>;
      themeId = j['theme'] as String? ?? themeId;
      layout = AppLayout.values.asNameMap()[j['layout']] ?? layout;
      accentOverride = j['accentOverride'] == null ? null : hex(j['accentOverride'] as String);
      customAccent = j['customAccent'] == null ? customAccent : hex(j['customAccent'] as String);
      customBase = j['customBase'] == null ? customBase : hex(j['customBase'] as String);
      glass = j['glass'] as bool? ?? glass;
      glassOpacity = (j['glassOpacity'] as num?)?.toDouble() ?? glassOpacity;
      radius = (j['radius'] as num?)?.toDouble() ?? radius;
      font = j['font'] as String? ?? font;
      dynamicHeaders = j['dynamicHeaders'] as bool? ?? dynamicHeaders;
      autoRadio = j['autoRadio'] as bool? ?? autoRadio;
      restoreSession = j['restoreSession'] as bool? ?? restoreSession;
      showRightPanel = j['showRightPanel'] as bool? ?? showRightPanel;
      volume = (j['volume'] as num?)?.toDouble() ?? volume;
    } catch (_) {
      // sin archivo o corrupto: valores por defecto
    }
  }

  Map<String, dynamic> toJson() => {
        'theme': themeId,
        'layout': layout.name,
        'accentOverride': accentOverride == null ? null : toHex(accentOverride!),
        'customAccent': toHex(customAccent),
        'customBase': toHex(customBase),
        'glass': glass,
        'glassOpacity': double.parse(glassOpacity.toStringAsFixed(2)),
        'radius': radius,
        'font': font,
        'dynamicHeaders': dynamicHeaders,
        'autoRadio': autoRadio,
        'restoreSession': restoreSession,
        'showRightPanel': showRightPanel,
        'volume': volume.roundToDouble(),
      };

  Timer? _saveDebounce;
  void _save() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 400), () {
      try {
        Directory(_dir).createSync(recursive: true);
        _file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(toJson()));
        _lastWrite = _file.lastModifiedSync();
      } catch (_) {}
    });
  }

  void _poll() {
    // Ajustes editados a mano en settings.json
    try {
      final m = _file.lastModifiedSync();
      if (_lastWrite == null || m.isAfter(_lastWrite!)) {
        _lastWrite = m;
        _readFile();
        notifyListeners();
      }
    } catch (_) {}
    // Cambió el tema de Omarchy
    final st = OmarchyTheme.stamp();
    if (st != _omarchyStamp) {
      _omarchyStamp = st;
      _omarchyPalette = OmarchyTheme.load();
      OmarchyTheme.font().then((f) async {
        omarchyFont = f;
        await ensureFont(fontFamily);
        notifyListeners();
      });
      notifyListeners();
    }
  }

  /// Llama a [fn], notifica y guarda.
  void update(void Function(AppSettings s) fn) {
    final before = fontFamily;
    fn(this);
    notifyListeners();
    _save();
    if (fontFamily != before) ensureFont(fontFamily).then((_) => notifyListeners());
  }

  final _loadedFonts = <String>{};

  /// Flutter en Linux no busca fuentes del sistema por nombre: cargamos los
  /// archivos de la familia (vía fontconfig) para poder usarla.
  Future<void> ensureFont(String? family) async {
    if (family == null || _loadedFonts.contains(family)) return;
    _loadedFonts.add(family);
    try {
      final r = await Process.run('fc-list', [family, 'file', 'style']);
      final files = (r.stdout as String)
          .split('\n')
          .where((l) => l.contains(':') && !RegExp('italic|oblique', caseSensitive: false).hasMatch(l))
          .map((l) => l.substring(0, l.indexOf(':')).trim())
          .where((f) => f.isNotEmpty)
          .take(12)
          .toList();
      if (files.isEmpty) return;
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
      }
      await loader.load();
    } catch (_) {
      // si falla, Flutter usa la fuente por defecto
    }
  }

  /// La portada actual (para el tema dinámico y el modo inmersivo).
  void setDynamicSeed(Color? c) {
    if (c == _dynamicSeed) return;
    _dynamicSeed = c;
    if (themeId == 'dynamic') notifyListeners();
  }

  AppPalette? get omarchyPalette => _omarchyPalette;

  AppPalette get customPalette => paletteFromBase(
        id: 'custom',
        name: 'Personalizado',
        description: 'Tus propios colores',
        accent: customAccent,
        base: customBase,
      );

  AppPalette get dynamicPreview =>
      dynamicPalette(_dynamicSeed ?? const Color(0xFF8E5BD8));

  /// Todas las opciones de tema, en el orden en que se muestran.
  List<AppPalette> get allPalettes => [
        ?_omarchyPalette,
        dynamicPreview,
        ...presetPalettes,
        customPalette,
      ];

  AppPalette paletteFor(String id) {
    switch (id) {
      case 'omarchy':
        return _omarchyPalette ?? defaultPalette;
      case 'dynamic':
        return dynamicPreview;
      case 'custom':
        return customPalette;
    }
    return presetPalettes.firstWhere((p) => p.id == id, orElse: () => defaultPalette);
  }

  /// Paleta efectiva con acento y transparencia aplicados.
  AppPalette get palette {
    var p = paletteFor(themeId);
    if (accentOverride != null) p = p.copyWith(accent: accentOverride);
    if (glass) p = p.withGlass(glassOpacity);
    return p;
  }

  String? get fontFamily => switch (font) {
        'omarchy' => omarchyFont,
        'default' => null,
        _ => font,
      };

  ThemeData get theme => buildTheme(
        palette,
        radius: radius,
        fontFamily: fontFamily,
        density: layout == AppLayout.compacta ? -1 : 0,
      );

  static Future<List<String>> _detectFonts() async {
    const candidates = [
      'Inter',
      'Noto Sans',
      'Cantarell',
      'Ubuntu',
      'Roboto',
      'Liberation Sans',
      'DejaVu Sans',
      'JetBrainsMono Nerd Font',
      'CaskaydiaMono Nerd Font',
      'Iosevka Nerd Font',
      'FiraCode Nerd Font',
    ];
    try {
      final r = await Process.run('fc-list', [':', 'family']);
      final families = (r.stdout as String)
          .split('\n')
          .expand((l) => l.split(','))
          .map((s) => s.trim())
          .toSet();
      return candidates.where(families.contains).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  void dispose() {
    _watch?.cancel();
    super.dispose();
  }
}
