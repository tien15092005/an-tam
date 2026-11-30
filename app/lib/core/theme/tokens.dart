import 'package:material_ui/material_ui.dart';

/// One set of colours ("An Nhiên" — warm porcelain + botanical emerald).
/// [AppColors] serves the light or dark one, following the phone's setting.
class Palette {
  const Palette({
    required this.background,
    required this.surface,
    required this.surfaceTint,
    required this.ink,
    required this.inkSub,
    required this.muted,
    required this.line,
    required this.hairline,
    required this.primary,
    required this.primaryMid,
    required this.primaryDeep,
    required this.primarySoft,
    required this.primaryText,
    required this.onAccent,
    required this.ok,
    required this.okSoft,
    required this.warn,
    required this.warnSoft,
    required this.danger,
    required this.dangerSoft,
    required this.avatarTop,
    required this.avatarBottom,
    required this.avatarInk,
  });

  final Color background, surface, surfaceTint, ink, inkSub, muted, line, hairline;
  final Color primary, primaryMid, primaryDeep, primarySoft, primaryText;

  /// Text and icons on a filled primary / ok / danger button.
  final Color onAccent;
  final Color ok, okSoft, warn, warnSoft, danger, dangerSoft;
  final Color avatarTop, avatarBottom, avatarInk;

  /// Warm porcelain & botanical emerald for high readability on HD+ PLS LCD (Galaxy A05).
  static const light = Palette(
    background: Color(0xFFF6F3EC),
    surface: Color(0xFFFFFFFF),
    surfaceTint: Color(0xFFEFEAE0),
    ink: Color(0xFF171513),
    inkSub: Color(0xFF57524C),
    muted: Color(0xFF6B655D),
    line: Color(0xFFE5DFD5),
    hairline: Color(0x12171513),
    primary: Color(0xFF0C6B62),
    primaryMid: Color(0xFF0A544E),
    primaryDeep: Color(0xFF073D39),
    primarySoft: Color(0xFFE3F4F1),
    primaryText: Color(0xFF0A564F),
    onAccent: Color(0xFFFFFFFF),
    ok: Color(0xFF147A3A),
    okSoft: Color(0xFFE7F6EC),
    warn: Color(0xFFB45309),
    warnSoft: Color(0xFFFDF4E3),
    danger: Color(0xFFC82828),
    dangerSoft: Color(0xFFFEF1F1),
    avatarTop: Color(0xFF27231E),
    avatarBottom: Color(0xFF443B31),
    avatarInk: Color(0xFFFAF6F0),
  );

  /// Warm deep charcoal & luminous mint-emerald for low-glare night reading.
  static const dark = Palette(
    background: Color(0xFF0E1312),
    surface: Color(0xFF171E1C),
    surfaceTint: Color(0xFF212A27),
    ink: Color(0xFFF4F1EC),
    inkSub: Color(0xFFC4BEB4),
    muted: Color(0xFF938E85),
    line: Color(0xFF2A3431),
    hairline: Color(0x14FFFFFF),
    primary: Color(0xFF2DD4BF),
    primaryMid: Color(0xFF0D4B46),
    primaryDeep: Color(0xFF093532),
    primarySoft: Color(0xFF16322F),
    primaryText: Color(0xFF5EEAD4),
    onAccent: Color(0xFF092421),
    ok: Color(0xFF34D399),
    okSoft: Color(0xFF143227),
    warn: Color(0xFFFBBF24),
    warnSoft: Color(0xFF332812),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF381C1D),
    avatarTop: Color(0xFF2D3835),
    avatarBottom: Color(0xFF1D2623),
    avatarInk: Color(0xFFF0ECE4),
  );
}

/// Design tokens. The app root sets [dark] from the phone's light/dark setting and rebuilds the screens.
abstract final class AppColors {
  static bool dark = false;
  static Palette get _p => dark ? Palette.dark : Palette.light;

  static Color get background => _p.background;
  static Color get surface => _p.surface;
  static Color get surfaceTint => _p.surfaceTint;
  static Color get ink => _p.ink;
  static Color get inkSub => _p.inkSub;
  static Color get muted => _p.muted;
  static Color get line => _p.line;
  static Color get hairline => _p.hairline;
  static Color get primary => _p.primary;
  static Color get primaryMid => _p.primaryMid;
  static Color get primaryDeep => _p.primaryDeep;
  static Color get primarySoft => _p.primarySoft;
  static Color get primaryText => _p.primaryText;
  static Color get onAccent => _p.onAccent;

  /// Legacy alias kept so existing references compile cleanly.
  static Color get navy => _p.primary;
  static Color get navySoft => _p.primarySoft;
  static Color get ok => _p.ok;
  static Color get okSoft => _p.okSoft;
  static Color get warn => _p.warn;
  static Color get warnSoft => _p.warnSoft;
  static Color get danger => _p.danger;
  static Color get dangerSoft => _p.dangerSoft;
  static Color get avatarTop => _p.avatarTop;
  static Color get avatarBottom => _p.avatarBottom;
  static Color get avatarInk => _p.avatarInk;

  /// Rich hero gradient (deep botanical emerald in both light & dark).
  static LinearGradient get heroGradient => dark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF136B63), Color(0xFF0D4B46), Color(0xFF093532)],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF117C72), Color(0xFF0A544E), Color(0xFF073D39)],
        );

  /// Serene deep emerald sanctuary for full-screen alarms.
  static const alarmSanctuary = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0D5E57), Color(0xFF093E3A), Color(0xFF072B29)],
  );

  /// Soft rose blush gradient for caregiver attention cards.
  static LinearGradient get dangerCardGradient => dark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF281819), Color(0xFF171E1C)],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF6F5), Color(0xFFFFFFFF)],
        );

  /// Warm honey-ivory gradient for unanswered elder waiting cards.
  static LinearGradient get warnCardGradient => dark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF262015), Color(0xFF171E1C)],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFBF0), Color(0xFFFFFFFF)],
        );
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

abstract final class AppRadius {
  static const sm = 12.0;
  static const md = 18.0;
  static const lg = 24.0;
  static const xl = 28.0;
  static const pill = 999.0;
}

abstract final class AppShadows {
  static List<BoxShadow> get card => AppColors.dark
      ? [
          BoxShadow(color: Colors.black.withValues(alpha: 0.42), blurRadius: 22, offset: const Offset(0, 8)),
        ]
      : [
          BoxShadow(color: const Color(0xFF171513).withValues(alpha: 0.03), blurRadius: 4, offset: const Offset(0, 1)),
          BoxShadow(color: const Color(0xFF171513).withValues(alpha: 0.065), blurRadius: 24, offset: const Offset(0, 10)),
        ];

  static List<BoxShadow> get dock => AppColors.dark
      ? [
          BoxShadow(color: Colors.black.withValues(alpha: 0.56), blurRadius: 28, offset: const Offset(0, 12)),
        ]
      : [
          BoxShadow(color: const Color(0xFF171513).withValues(alpha: 0.14), blurRadius: 28, offset: const Offset(0, 10)),
        ];

  static List<BoxShadow> glow(Color color) => [
        BoxShadow(color: color.withValues(alpha: AppColors.dark ? 0.35 : 0.32), blurRadius: 18, offset: const Offset(0, 8)),
      ];
}

/// Elder mode is the large, low-density variant; caregiver mode is the regular app.
enum UiDensity { caregiver, elder }

class DensityScale {
  const DensityScale._({
    required this.body,
    required this.title,
    required this.headline,
    required this.minTouchTarget,
  });

  final double body;
  final double title;
  final double headline;
  final double minTouchTarget;

  static const caregiver = DensityScale._(body: 15, title: 18, headline: 25, minTouchTarget: 48);

  // Elder rules from the plan: body >= 20sp, titles >= 32sp, primary buttons >= 72dp tall.
  static const elder = DensityScale._(body: 21, title: 32, headline: 40, minTouchTarget: 72);

  static DensityScale of(UiDensity density) => density == UiDensity.elder ? elder : caregiver;
}
