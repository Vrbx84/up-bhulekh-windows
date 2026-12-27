/// Liquid Glass theme system — Dart port of Vrbx84/up-bhulekh Theme.kt.
/// All 8 built-in presets with OBSIDIAN_DARK as default.
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemePreset {
  obsidianDark(
    id: 'obsidian_dark',
    titleHi: 'ओब्सीडियन डार्क (डार्क ग्लास)',
    subtitleHi: 'स्लीक जेट-ब्लैक बैकग्राउंड पर स्मोकी डार्क लिक्विड ग्लास',
    previewStart: Color(0xFF09090B),
    previewEnd: Color(0xFF52525B),
    isDark: true,
  ),
  crystalLight(
    id: 'crystal_light',
    titleHi: 'क्रिस्टल लाइट (लाइट ग्लास)',
    subtitleHi: 'साफ़ ब्राइट बैकग्राउंड पर प्योर ट्रांसपेरेंट लाइट लिक्विड ग्लास',
    previewStart: Color(0xFFE0F2FE),
    previewEnd: Color(0xFFFFFFFF),
    isDark: false,
  ),
  frostDark(
    id: 'frost_dark',
    titleHi: 'फ्रॉस्ट डार्क (ब्लर ग्लास)',
    subtitleHi: 'डार्क ब्लर बैकग्राउंड पर चमकदार लाइट लिक्विड ग्लास',
    previewStart: Color(0xFF0B1020),
    previewEnd: Color(0xFFE2E8F0),
    isDark: true,
  ),
  emerald(
    id: 'emerald',
    titleHi: 'पन्ना ग्लास (हरा)',
    subtitleHi: 'क्लासिक भूलेख हरा व टील फ्रॉस्टेड ग्लास',
    previewStart: Color(0xFF1B5E20),
    previewEnd: Color(0xFF26A69A),
    isDark: true,
  ),
  ocean(
    id: 'ocean',
    titleHi: 'नीलम ग्लास (नीला)',
    subtitleHi: 'शांत सागर नीला व एक्वा लिक्विड ग्लास',
    previewStart: Color(0xFF0D47A1),
    previewEnd: Color(0xFF00ACC1),
    isDark: true,
  ),
  sunset(
    id: 'sunset',
    titleHi: 'अंबर ग्लास (केसरिया)',
    subtitleHi: 'रॉयल अंबर व गोल्डन सनसेट ग्लास',
    previewStart: Color(0xFFBF360C),
    previewEnd: Color(0xFFFFB300),
    isDark: true,
  ),
  amethyst(
    id: 'amethyst',
    titleHi: 'जामुनी ग्लास (बैंगनी)',
    subtitleHi: 'मॉडर्न इंडिगो व लैवेंडर ऑरोरा ग्लास',
    previewStart: Color(0xFF4A148C),
    previewEnd: Color(0xFF7E57C2),
    isDark: true,
  ),
  midnight(
    id: 'midnight',
    titleHi: 'मिडनाइट डार्क ग्लास',
    subtitleHi: 'आँखों के लिए आरामदायक गहरा डार्क ग्लास',
    previewStart: Color(0xFF0F2027),
    previewEnd: Color(0xFF2CE6A8),
    isDark: true,
  );

  final String id;
  final String titleHi;
  final String subtitleHi;
  final Color previewStart;
  final Color previewEnd;
  final bool isDark;

  const AppThemePreset({
    required this.id,
    required this.titleHi,
    required this.subtitleHi,
    required this.previewStart,
    required this.previewEnd,
    required this.isDark,
  });

  static AppThemePreset fromId(String? id) {
    for (final p in AppThemePreset.values) {
      if (p.id == id) return p;
    }
    return AppThemePreset.frostDark;
  }
}

class GlassPalette {
  final bool isDark;
  final Color bgTop;
  final Color bgMid;
  final Color bgBottom;
  final Color orb1;
  final Color orb2;
  final Color orb3;
  final Color cardTop;
  final Color cardBottom;
  final Color cardBorderTop;
  final Color cardBorderBottom;
  final Color bannerTop;
  final Color bannerBottom;
  final Color bannerBorder;
  final Color bannerContent;
  final Color dialogTop;
  final Color dialogBottom;
  final Color fieldFill;
  final Color fieldBorder;
  final Color accent;
  final Color secondary;
  final Color textPrimary;
  final Color textSecondary;

  const GlassPalette({
    required this.isDark,
    required this.bgTop,
    required this.bgMid,
    required this.bgBottom,
    required this.orb1,
    required this.orb2,
    required this.orb3,
    required this.cardTop,
    required this.cardBottom,
    required this.cardBorderTop,
    required this.cardBorderBottom,
    required this.bannerTop,
    required this.bannerBottom,
    required this.bannerBorder,
    required this.bannerContent,
    required this.dialogTop,
    required this.dialogBottom,
    required this.fieldFill,
    required this.fieldBorder,
    required this.accent,
    required this.secondary,
    required this.textPrimary,
    required this.textSecondary,
  });

  static GlassPalette of(AppThemePreset preset) {
    switch (preset) {
      case AppThemePreset.crystalLight:
        return GlassPalette(
          isDark: false,
          bgTop: Color(0xFFFFFFFF),
          bgMid: Color(0xFFF7F7F8),
          bgBottom: Color(0xFFEEEEF0),
          orb1: Color(0x66E5E7EB),
          orb2: Color(0x59F3F4F6),
          orb3: Color(0x4DD1D5DB),
          cardTop: Color(0xE0FFFFFF),
          cardBottom: Color(0xB8FFFFFF),
          cardBorderTop: Color(0xFFFFFFFF),
          cardBorderBottom: Color(0xB3D1D5DB),
          bannerTop: Color(0xF0FFFFFF),
          bannerBottom: Color(0xD6F4F4F5),
          bannerBorder: Color(0xFFD4D4D8),
          bannerContent: Color(0xFF111827),
          dialogTop: Color(0xF8FFFFFF),
          dialogBottom: Color(0xF0F4F4F5),
          fieldFill: Color(0xD9FFFFFF),
          fieldBorder: Color(0x99A1A1AA),
          accent: Color(0xFF111827),
          secondary: Color(0xFF374151),
          textPrimary: Color(0xFF111827),
          textSecondary: Color(0xFF4B5563),
        );
      case AppThemePreset.obsidianDark:
        return GlassPalette(
          isDark: true,
          bgTop: Color(0xFF000000),
          bgMid: Color(0xFF050506),
          bgBottom: Color(0xFF000000),
          orb1: Color(0x3827272A),
          orb2: Color(0x2E18181B),
          orb3: Color(0x243F3F46),
          cardTop: Color(0x1EFFFFFF),
          cardBottom: Color(0x0AFFFFFF),
          cardBorderTop: Color(0x3DFFFFFF),
          cardBorderBottom: Color(0x12FFFFFF),
          bannerTop: Color(0xCC121214),
          bannerBottom: Color(0xB3050506),
          bannerBorder: Color(0x33FFFFFF),
          bannerContent: Color(0xFFFFFFFF),
          dialogTop: Color(0xF5121214),
          dialogBottom: Color(0xF0050506),
          fieldFill: Color(0x17FFFFFF),
          fieldBorder: Color(0x33FFFFFF),
          accent: Color(0xFFFFFFFF),
          secondary: Color(0xFFA1A1AA),
          textPrimary: Color(0xFFF4F4F5),
          textSecondary: Color(0xFFA1A1AA),
        );
      case AppThemePreset.frostDark:
        return GlassPalette(
          isDark: true,
          bgTop: Color(0xFF070B14),
          bgMid: Color(0xFF0E1424),
          bgBottom: Color(0xFF090D16),
          orb1: Color(0x6B60A5FA),
          orb2: Color(0x57A78BFA),
          orb3: Color(0x472DD4BF),
          cardTop: Color(0x38FFFFFF),
          cardBottom: Color(0x1AFFFFFF),
          cardBorderTop: Color(0x88FFFFFF),
          cardBorderBottom: Color(0x2EFFFFFF),
          bannerTop: Color(0x44FFFFFF),
          bannerBottom: Color(0x24FFFFFF),
          bannerBorder: Color(0x66FFFFFF),
          bannerContent: Color(0xFFFFFFFF),
          dialogTop: Color(0xEE141C2E),
          dialogBottom: Color(0xEB0B1020),
          fieldFill: Color(0x22FFFFFF),
          fieldBorder: Color(0x44FFFFFF),
          accent: Color(0xFFE2F1FF),
          secondary: Color(0xFF93C5FD),
          textPrimary: Color(0xFFF8FAFC),
          textSecondary: Color(0xFFCBD5E1),
        );
      case AppThemePreset.emerald:
        return _darkGlass(
          bgTop: Color(0xFF071612),
          bgMid: Color(0xFF0B221D),
          bgBottom: Color(0xFF081415),
          orb1: Color(0x4D34D399),
          orb2: Color(0x402DD4BF),
          orb3: Color(0x33A7F3D0),
          banner: Color(0xFF0F3A2A),
          accent: Color(0xFF6FE39B),
          secondary: Color(0xFF5EEAD4),
        );
      case AppThemePreset.ocean:
        return _darkGlass(
          bgTop: Color(0xFF061322),
          bgMid: Color(0xFF0B2239),
          bgBottom: Color(0xFF081420),
          orb1: Color(0x4D38BDF8),
          orb2: Color(0x4022D3EE),
          orb3: Color(0x33818CF8),
          banner: Color(0xFF0E2F58),
          accent: Color(0xFF7CC4FA),
          secondary: Color(0xFF5CE1E6),
        );
      case AppThemePreset.sunset:
        return _darkGlass(
          bgTop: Color(0xFF1B0F0A),
          bgMid: Color(0xFF2B1810),
          bgBottom: Color(0xFF171014),
          orb1: Color(0x4DFB923C),
          orb2: Color(0x40FBBF24),
          orb3: Color(0x33FB7185),
          banner: Color(0xFF47200D),
          accent: Color(0xFFFFB273),
          secondary: Color(0xFFFFD166),
        );
      case AppThemePreset.amethyst:
        return _darkGlass(
          bgTop: Color(0xFF110A21),
          bgMid: Color(0xFF1D1235),
          bgBottom: Color(0xFF110F24),
          orb1: Color(0x4DA78BFA),
          orb2: Color(0x4060A5FA),
          orb3: Color(0x33F472B6),
          banner: Color(0xFF2E1656),
          accent: Color(0xFFD0A9FF),
          secondary: Color(0xFF93C5FD),
        );
      case AppThemePreset.midnight:
        return _darkGlass(
          bgTop: Color(0xFF050A0E),
          bgMid: Color(0xFF0B161C),
          bgBottom: Color(0xFF060B10),
          orb1: Color(0x4D2CE6A8),
          orb2: Color(0x4038BDF8),
          orb3: Color(0x336366F1),
          banner: Color(0xFF0D2824),
          accent: Color(0xFF4FFFB0),
          secondary: Color(0xFF38BDF8),
        );
    }
  }

  static GlassPalette _darkGlass({
    required Color bgTop,
    required Color bgMid,
    required Color bgBottom,
    required Color orb1,
    required Color orb2,
    required Color orb3,
    required Color banner,
    required Color accent,
    required Color secondary,
  }) =>
      GlassPalette(
        isDark: true,
        bgTop: bgTop,
        bgMid: bgMid,
        bgBottom: bgBottom,
        orb1: orb1,
        orb2: orb2,
        orb3: orb3,
        cardTop: Color(0x24FFFFFF),
        cardBottom: Color(0x0EFFFFFF),
        cardBorderTop: Color(0x47FFFFFF),
        cardBorderBottom: Color(0x17FFFFFF),
        bannerTop: banner.withOpacity(0.92),
        bannerBottom: bgBottom.withOpacity(0.88),
        bannerBorder: accent.withOpacity(0.35),
        bannerContent: Colors.white,
        dialogTop: bgMid.withOpacity(0.97),
        dialogBottom: bgBottom.withOpacity(0.97),
        fieldFill: Color(0x1BFFFFFF),
        fieldBorder: accent.withOpacity(0.32),
        accent: accent,
        secondary: secondary,
        textPrimary: Color(0xFFF0F6F4),
        textSecondary: Color(0xFFC6D4CF),
      );
}

class ThemeController extends ChangeNotifier {
  AppThemePreset _preset = AppThemePreset.frostDark;

  AppThemePreset get preset => _preset;
  GlassPalette get palette => GlassPalette.of(_preset);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('glass_theme');
      _preset = AppThemePreset.fromId(saved);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setPreset(AppThemePreset preset) async {
    _preset = preset;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('glass_theme', preset.id);
    } catch (_) {}
  }

  ThemeData buildThemeData() {
    final p = palette;
    final brightness = p.isDark ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.isDark ? Color(0xFF07110E) : Colors.white,
      secondary: p.secondary,
      onSecondary: p.isDark ? Color(0xFF07110E) : Colors.white,
      error: p.isDark ? Color(0xFFEF9A9A) : Color(0xFFC62828),
      onError: p.isDark ? Color(0xFF690005) : Colors.white,
      surface: p.isDark ? Color(0xFF14181E) : Colors.white,
      onSurface: p.textPrimary,
      background: p.bgTop,
      onBackground: p.textPrimary,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'NotoSansDevanagari',
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      cardTheme: CardTheme(
        color: p.cardTop,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.fieldFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.fieldBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.fieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
      ),
    );
  }
}

class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThemeScope>()!.notifier!;

  static GlassPalette paletteOf(BuildContext context) => of(context).palette;
}
