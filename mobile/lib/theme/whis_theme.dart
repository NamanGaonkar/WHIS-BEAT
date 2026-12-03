import 'dart:async';
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum WhisThemeMode { adaptiveDark, adaptiveLight }

enum PlayerStyle { gradient, fullCover }

class WhisPalette {
  final Color background;
  final Color surface;
  final Color elevatedSurface;
  final Color glassSurface;
  final Color popover;
  final Color muted;
  final Color foreground;
  final Color mutedForeground;
  final Color border;
  final Color primary;
  final Color primaryForeground;
  final Color accent;
  final Color danger;
  final Color progressBar;
  final Brightness brightness;

  Color get onAccent =>
      accent.computeLuminance() > 0.45 ? const Color(0xFF09090B) : Colors.white;

  const WhisPalette({
    required this.background,
    required this.surface,
    required this.elevatedSurface,
    required this.glassSurface,
    required this.popover,
    required this.muted,
    required this.foreground,
    required this.mutedForeground,
    required this.border,
    required this.primary,
    required this.primaryForeground,
    required this.accent,
    required this.danger,
    required this.progressBar,
    required this.brightness,
  });

  static WhisPalette darkWithAccent(Color accent) => WhisPalette(
        background: const Color(0xFF09090B),
        surface: const Color(0xFF141418),
        elevatedSurface: const Color(0xFF1E1E24),
        glassSurface: const Color(0x14FFFFFF),
        popover: const Color(0xFF18181D),
        muted: const Color(0xFF26262E),
        foreground: const Color(0xFFFAFAFA),
        mutedForeground: const Color(0xFFA1A1AA),
        border: const Color(0x1FFFFFFF),
        primary: const Color(0xFFFFFFFF),
        primaryForeground: const Color(0xFF09090B),
        accent: accent,
        danger: const Color(0xFFEF4444),
        progressBar: const Color(0xFFFFFFFF),
        brightness: Brightness.dark,
      );

  static WhisPalette lightWithAccent(Color accent) => WhisPalette(
        background: const Color(0xFFF8F8FA),
        surface: const Color(0xFFFFFFFF),
        elevatedSurface: const Color(0xFFEEEEF2),
        glassSurface: const Color(0xBFFFFFFF),
        popover: const Color(0xFFFFFFFF),
        muted: const Color(0xFFE4E4EA),
        foreground: const Color(0xFF09090B),
        mutedForeground: const Color(0xFF3F3F46),
        border: const Color(0x26000000),
        primary: const Color(0xFF09090B),
        primaryForeground: const Color(0xFFFFFFFF),
        accent: accent,
        danger: const Color(0xFFDC2626),
        progressBar: const Color(0xFF09090B),
        brightness: Brightness.light,
      );

  WhisPalette tintedWith(Color? tint) {
    if (tint == null) return this;
    final hsl = HSLColor.fromColor(tint);
    final isLight = brightness == Brightness.light;
    final wash = hsl
        .withSaturation(hsl.saturation.clamp(0.22, isLight ? 0.45 : 0.62))
        .withLightness(isLight ? 0.90 : 0.14)
        .toColor();
    return WhisPalette(
      background: isLight ? Color.lerp(background, wash, 0.28)! : background,
      surface: Color.lerp(surface, wash, isLight ? 0.25 : 0.35)!,
      elevatedSurface: Color.lerp(elevatedSurface, wash, isLight ? 0.30 : 0.32)!,
      glassSurface: glassSurface,
      popover: popover,
      muted: Color.lerp(muted, wash, 0.25)!,
      foreground: foreground,
      mutedForeground: mutedForeground,
      border: border,
      primary: primary,
      primaryForeground: primaryForeground,
      accent: accent,
      danger: danger,
      progressBar: progressBar,
      brightness: brightness,
    );
  }
}

class WhisThemeController extends ChangeNotifier {
  WhisThemeMode _mode = WhisThemeMode.adaptiveDark;
  PlayerStyle _playerStyle = PlayerStyle.gradient;
  bool _blurEnabled = true;
  double _lyricsScale = 1.0;
  Color _accentColor = const Color(0xFF3B82F6); // Clean iOS Blue default (no green!)
  Color? _coverTint;
  String? _lastArtUrl;

  WhisThemeMode get mode => _mode;
  PlayerStyle get playerStyle => _playerStyle;
  bool get blurEnabled => _blurEnabled;
  double get lyricsScale => _lyricsScale;
  Color get accentColor => _accentColor;
  Color? get coverTint => _coverTint;

  WhisPalette get palette {
    switch (_mode) {
      case WhisThemeMode.adaptiveLight:
        return WhisPalette.lightWithAccent(_accentColor).tintedWith(_coverTint);
      case WhisThemeMode.adaptiveDark:
        return WhisPalette.darkWithAccent(_accentColor).tintedWith(_coverTint);
    }
  }

  ThemeData get themeData {
    final p = palette;
    return ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: p.background,
      colorScheme: ColorScheme(
        brightness: p.brightness,
        primary: p.accent,
        onPrimary: p.onAccent,
        secondary: p.accent,
        onSecondary: p.onAccent,
        error: p.danger,
        onError: Colors.white,
        surface: p.surface,
        onSurface: p.foreground,
      ),
      cardColor: p.surface,
      dividerColor: p.border,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: p.foreground,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: p.foreground,
        ),
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
          color: p.foreground,
        ),
        titleLarge: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
          color: p.foreground,
        ),
        titleMedium: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          color: p.foreground,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w400,
          color: p.foreground,
        ),
        bodySmall: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w400,
          color: p.mutedForeground,
        ),
      ),
    );
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final modeIndex = prefs.getInt('whis_theme_mode') ?? 0;
    _mode = (modeIndex == 2 || modeIndex == WhisThemeMode.adaptiveLight.index)
        ? WhisThemeMode.adaptiveLight
        : WhisThemeMode.adaptiveDark;
    final styleIndex = prefs.getInt('whis_player_style') ?? 0;
    _playerStyle = PlayerStyle.values[styleIndex.clamp(0, PlayerStyle.values.length - 1)];
    _blurEnabled = prefs.getBool('whis_blur_enabled') ?? true;
    _lyricsScale = prefs.getDouble('whis_lyrics_scale') ?? 1.0;
    final accentVal = prefs.getInt('whis_accent_color');
    if (accentVal != null) {
      _accentColor = Color(accentVal);
    }
    notifyListeners();
  }

  Future<void> setMode(WhisThemeMode mode) async {
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('whis_theme_mode', mode.index);
  }

  Future<void> setPlayerStyle(PlayerStyle style) async {
    _playerStyle = style;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('whis_player_style', style.index);
  }

  Future<void> setAccentColor(Color color) async {
    _accentColor = color;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('whis_accent_color', color.toARGB32());
  }

  Future<void> setBlurEnabled(bool enabled) async {
    _blurEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('whis_blur_enabled', enabled);
  }

  Future<void> setLyricsScale(double scale) async {
    _lyricsScale = scale.clamp(0.7, 1.6);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('whis_lyrics_scale', _lyricsScale);
  }

  Future<void> updateFromArtUrl(String? artUrl) async {
    if (artUrl == _lastArtUrl) return;
    _lastArtUrl = artUrl;
    if (artUrl == null || artUrl.isEmpty) {
      _coverTint = null;
      notifyListeners();
      return;
    }
    try {
      final generator = await PaletteGenerator.fromImageProvider(
        NetworkImage(artUrl),
        maximumColorCount: 8,
        timeout: const Duration(seconds: 4),
      );
      _coverTint = generator.vibrantColor?.color ??
          generator.dominantColor?.color ??
          generator.mutedColor?.color;
      notifyListeners();
    } catch (_) {}
  }
}
