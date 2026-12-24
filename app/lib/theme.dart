import 'dart:io';
import 'dart:ui' show lerpDouble;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'env.dart';

/// Colores semánticos de la app. Todas las pantallas leen de aquí
/// (vía `context.pal`), nunca colores fijos.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.id,
    required this.name,
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.surfaceHighest,
    required this.accent,
    required this.text,
    required this.textMuted,
    this.description = '',
    this.glass = false,
  });

  final String id;
  final String name;
  final String description;
  final Brightness brightness;

  /// Fondo de la ventana (detrás de los paneles).
  final Color background;

  /// Paneles principales (barra lateral, contenido, reproductor).
  final Color surface;

  /// Elementos sobre paneles: hover, tarjetas, campos.
  final Color surfaceHigh;
  final Color surfaceHighest;
  final Color accent;
  final Color text;
  final Color textMuted;

  /// Superficies translúcidas (deja ver el blur de Hyprland).
  final bool glass;

  bool get isDark => brightness == Brightness.dark;
  Color get onAccent =>
      accent.computeLuminance() > 0.45 ? const Color(0xFF0B0B0B) : Colors.white;
  Color get divider => text.withValues(alpha: isDark ? 0.08 : 0.10);
  Color get hover => text.withValues(alpha: isDark ? 0.07 : 0.06);

  @override
  AppPalette copyWith({
    String? id,
    String? name,
    String? description,
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? surfaceHigh,
    Color? surfaceHighest,
    Color? accent,
    Color? text,
    Color? textMuted,
    bool? glass,
  }) =>
      AppPalette(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        brightness: brightness ?? this.brightness,
        background: background ?? this.background,
        surface: surface ?? this.surface,
        surfaceHigh: surfaceHigh ?? this.surfaceHigh,
        surfaceHighest: surfaceHighest ?? this.surfaceHighest,
        accent: accent ?? this.accent,
        text: text ?? this.text,
        textMuted: textMuted ?? this.textMuted,
        glass: glass ?? this.glass,
      );

  /// Versión translúcida: los fondos pierden opacidad.
  AppPalette withGlass(double opacity) => copyWith(
        glass: true,
        background: background.withValues(alpha: opacity * 0.75),
        surface: surface.withValues(alpha: opacity),
        surfaceHigh: surfaceHigh.withValues(alpha: (opacity + 0.15).clamp(0, 1)),
        surfaceHighest: surfaceHighest.withValues(alpha: (opacity + 0.2).clamp(0, 1)),
      );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      id: t < .5 ? id : other.id,
      name: t < .5 ? name : other.name,
      description: t < .5 ? description : other.description,
      brightness: t < .5 ? brightness : other.brightness,
      background: l(background, other.background),
      surface: l(surface, other.surface),
      surfaceHigh: l(surfaceHigh, other.surfaceHigh),
      surfaceHighest: l(surfaceHighest, other.surfaceHighest),
      accent: l(accent, other.accent),
      text: l(text, other.text),
      textMuted: l(textMuted, other.textMuted),
      glass: t < .5 ? glass : other.glass,
    );
  }
}

extension PaletteContext on BuildContext {
  AppPalette get pal => Theme.of(this).extension<AppPalette>()!;
}

Color hex(String s) {
  var h = s.trim().replaceAll('#', '').replaceAll('"', '');
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  if (h.length == 6) h = 'FF$h';
  return Color(int.parse(h, radix: 16));
}

String toHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

AppPalette _p(String id, String name, String desc, String bg, String surface, String high,
        String highest, String accent, String text, String muted,
        [Brightness b = Brightness.dark]) =>
    AppPalette(
      id: id,
      name: name,
      description: desc,
      brightness: b,
      background: hex(bg),
      surface: hex(surface),
      surfaceHigh: hex(high),
      surfaceHighest: hex(highest),
      accent: hex(accent),
      text: hex(text),
      textMuted: hex(muted),
    );

/// Temas incluidos. "omarchy", "dynamic" y "custom" se calculan aparte.
final presetPalettes = <AppPalette>[
  _p('verde', 'Verde noche', 'Negro profundo con acento verde', '#000000', '#121212', '#1f1f1f',
      '#2a2a2a', '#1ed760', '#ffffff', '#b3b3b3'),
  _p('rojo', 'Rojo música', 'Oscuro neutro con rojo vibrante', '#030303', '#0f0f0f', '#212121',
      '#2e2e2e', '#ff4e45', '#ffffff', '#aaaaaa'),
  _p('catppuccin', 'Catppuccin', 'Mocha: pastel y suave', '#11111b', '#1e1e2e', '#313244', '#45475a',
      '#cba6f7', '#cdd6f4', '#a6adc8'),
  _p('tokyonight', 'Tokyo Night', 'Azules nocturnos', '#16161e', '#1a1b26', '#24283b', '#2f354f',
      '#7aa2f7', '#c0caf5', '#9aa5ce'),
  _p('nord', 'Nord', 'Gris ártico y cian', '#242933', '#2e3440', '#3b4252', '#434c5e', '#88c0d0',
      '#eceff4', '#a3adbd'),
  _p('gruvbox', 'Gruvbox', 'Cálido y retro', '#1d2021', '#282828', '#3c3836', '#504945', '#fabd2f',
      '#ebdbb2', '#a89984'),
  _p('rosepine', 'Rosé Pine', 'Elegante, tonos rosados', '#191724', '#1f1d2e', '#26233a', '#403d52',
      '#ebbcba', '#e0def4', '#908caa'),
  _p('dracula', 'Dracula', 'Clásico con rosa neón', '#191a21', '#282a36', '#343746', '#44475a',
      '#ff79c6', '#f8f8f2', '#a6accd'),
  _p('everforest', 'Everforest', 'Verde bosque relajado', '#1e2326', '#272e33', '#2e383c', '#414b50',
      '#a7c080', '#d3c6aa', '#9da9a0'),
  _p('amoled', 'AMOLED', 'Negro puro, blanco y nada más', '#000000', '#000000', '#111111',
      '#1c1c1c', '#ffffff', '#ffffff', '#8f8f8f'),
  _p('claro', 'Claro', 'Tema de día', '#e9e9ee', '#ffffff', '#f0f0f4', '#e2e2e8', '#d93025',
      '#111111', '#5f6368', Brightness.light),
];

final defaultPalette = presetPalettes.first;

/// Paleta generada desde un color de acento y un fondo base.
AppPalette paletteFromBase({
  required String id,
  required String name,
  required Color accent,
  required Color base,
  String description = '',
}) {
  final dark = base.computeLuminance() < 0.4;
  Color shift(double amount) => dark
      ? Color.lerp(base, Colors.white, amount)!
      : Color.lerp(base, Colors.black, amount)!;
  return AppPalette(
    id: id,
    name: name,
    description: description,
    brightness: dark ? Brightness.dark : Brightness.light,
    background: dark ? Color.lerp(base, Colors.black, 0.35)! : Color.lerp(base, Colors.black, 0.06)!,
    surface: base,
    surfaceHigh: shift(0.07),
    surfaceHighest: shift(0.13),
    accent: accent,
    text: dark ? const Color(0xFFF4F4F6) : const Color(0xFF111111),
    textMuted: dark ? const Color(0xFFA9A9B3) : const Color(0xFF5F6368),
  );
}

// ---------------------------------------------------------------------------
// Tema de Omarchy
// ---------------------------------------------------------------------------

class OmarchyTheme {
  static final _home = env('HOME') ?? '';
  static String get colorsPath => '$_home/.local/state/omarchy/current/theme/colors.toml';
  static String get namePath => '$_home/.local/state/omarchy/current/theme.name';

  static String? currentName() {
    try {
      return File(namePath).readAsStringSync().trim();
    } catch (_) {
      return null;
    }
  }

  /// Marca de cambio (para detectar `omarchy theme set`).
  static String stamp() {
    try {
      final f = File(colorsPath);
      return '${f.lastModifiedSync().millisecondsSinceEpoch}-${currentName()}';
    } catch (_) {
      return '';
    }
  }

  static AppPalette? load() {
    final Map<String, String> c = {};
    try {
      for (final line in File(colorsPath).readAsLinesSync()) {
        final m = RegExp(r'^\s*([a-z_]+)\s*=\s*"([^"]+)"').firstMatch(line);
        if (m != null) c[m.group(1)!] = m.group(2)!;
      }
    } catch (_) {
      return null;
    }
    if (c['background'] == null || c['accent'] == null) return null;
    Color get(String k, String fallback) {
      try {
        return hex(c[k] ?? c[fallback]!);
      } catch (_) {
        return hex(c['background']!);
      }
    }

    final light = c['mode'] == 'light';
    final bg = get('background', 'background');
    final rawName = currentName() ?? 'Omarchy';
    return AppPalette(
      id: 'omarchy',
      name: 'Omarchy',
      description: 'Sigue tu tema: $rawName',
      brightness: light ? Brightness.light : Brightness.dark,
      background: c['darker_background'] != null ? get('darker_background', 'background') : bg,
      surface: c['dark_background'] != null ? get('dark_background', 'background') : bg,
      surfaceHigh: c['background'] != null ? bg : get('lighter_background', 'background'),
      surfaceHighest: get('lighter_background', 'selection'),
      accent: get('accent', 'blue'),
      text: get('foreground', 'foreground'),
      textMuted: get('dark_foreground', 'foreground'),
    );
  }

  /// Fuente configurada en Omarchy (`omarchy font current`).
  static Future<String?> font() async {
    try {
      final r = await Process.run('omarchy-font-current', const []);
      final f = (r.stdout as String).trim();
      return f.isEmpty ? null : f;
    } catch (_) {
      return null;
    }
  }
}

// ---------------------------------------------------------------------------
// Colores desde portadas
// ---------------------------------------------------------------------------

class CoverColors {
  static final Map<String, Color> _cache = {};

  static Color? cached(String? url) => url == null ? null : _cache[_key(url)];

  static String _key(String url) => url.replaceAll(RegExp(r'=w\d+-h\d+.*$'), '');

  /// Color dominante y "usable" de una portada (tono vivo, no gris).
  static Future<Color?> of(String? url) async {
    if (url == null) return null;
    final k = _key(url);
    if (_cache.containsKey(k)) return _cache[k];
    try {
      final small = url.replaceAll(RegExp(r'=w\d+-h\d+'), '=w120-h120');
      final scheme = await ColorScheme.fromImageProvider(
        // En la web, CachedNetworkImageProvider no termina de resolver aquí.
        provider: kIsWeb ? NetworkImage(small) : CachedNetworkImageProvider(small),
        brightness: Brightness.dark,
      );
      final c = scheme.primary;
      _cache[k] = c;
      return c;
    } catch (_) {
      return null;
    }
  }
}

/// Paleta dinámica: todo se tiñe con el color de la portada actual.
AppPalette dynamicPalette(Color seed, {bool light = false}) {
  final hsl = HSLColor.fromColor(seed);
  final accent = hsl.withSaturation((hsl.saturation * 1.1).clamp(0.35, 0.9)).withLightness(light ? 0.42 : 0.68).toColor();
  final base = hsl
      .withSaturation((hsl.saturation * 0.55).clamp(0.12, 0.45))
      .withLightness(light ? 0.95 : 0.11)
      .toColor();
  return paletteFromBase(
    id: 'dynamic',
    name: 'Dinámico',
    description: 'Cambia con la portada que suena',
    accent: accent,
    base: base,
  );
}

// ---------------------------------------------------------------------------
// ThemeData
// ---------------------------------------------------------------------------

ThemeData buildTheme(AppPalette p, {double radius = 12, String? fontFamily, double density = 0}) {
  final scheme = ColorScheme.fromSeed(seedColor: p.accent, brightness: p.brightness).copyWith(
    primary: p.accent,
    onPrimary: p.onAccent,
    secondary: p.accent,
    onSecondary: p.onAccent,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.textMuted,
    surfaceContainerLowest: p.background,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surfaceHigh,
    surfaceContainerHighest: p.surfaceHighest,
    outline: p.textMuted.withValues(alpha: 0.5),
    outlineVariant: p.divider,
    secondaryContainer: p.accent.withValues(alpha: 0.22),
    onSecondaryContainer: p.text,
  );
  final r = BorderRadius.circular(radius);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: p.brightness,
    fontFamily: fontFamily,
    visualDensity: VisualDensity(horizontal: density, vertical: density),
  );
  final text = base.textTheme.apply(bodyColor: p.text, displayColor: p.text);
  return base.copyWith(
    extensions: [p],
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: p.surface,
    dividerColor: p.divider,
    hoverColor: p.hover,
    splashFactory: InkSparkle.splashFactory,
    textTheme: text.copyWith(
      displaySmall: text.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1),
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.5),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 22),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodySmall: text.bodySmall?.copyWith(color: p.textMuted),
    ),
    iconTheme: IconThemeData(color: p.text),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: p.surfaceHighest, borderRadius: BorderRadius.circular(6)),
      textStyle: TextStyle(color: p.text, fontSize: 12),
      waitDuration: const Duration(milliseconds: 500),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surfaceHighest.withValues(alpha: 1),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(lerpDouble(radius, 8, .4)!)),
      textStyle: TextStyle(color: p.text, fontSize: 14),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(p.surfaceHighest.withValues(alpha: 1)),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.text,
      contentTextStyle: TextStyle(color: p.surface.withValues(alpha: 1), fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: r),
      width: 420,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: p.text,
      inactiveTrackColor: p.text.withValues(alpha: 0.18),
      thumbColor: p.text,
      overlayColor: p.text.withValues(alpha: 0.08),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6, elevation: 0),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surfaceHigh,
      selectedColor: p.text,
      labelStyle: TextStyle(color: p.text, fontWeight: FontWeight.w500),
      secondaryLabelStyle: TextStyle(color: p.surface.withValues(alpha: 1), fontWeight: FontWeight.w600),
      side: BorderSide.none,
      shape: const StadiumBorder(),
      showCheckmark: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceHigh,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
      hintStyle: TextStyle(color: p.textMuted),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(p.text.withValues(alpha: 0.25)),
      radius: const Radius.circular(8),
      thickness: const WidgetStatePropertyAll(8),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.text,
      unselectedLabelColor: p.textMuted,
      indicatorColor: p.accent,
      dividerColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surfaceHigh.withValues(alpha: 1),
      shape: RoundedRectangleBorder(borderRadius: r),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent),
  );
}
