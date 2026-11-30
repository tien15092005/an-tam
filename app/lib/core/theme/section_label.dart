import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Refined section heading ("Cần bạn xem", "Lịch trình hôm nay").
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.color, this.trailing});
  final String text;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: AppSpacing.sm),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: color ?? AppColors.muted,
              letterSpacing: 0.15,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Round initial avatar for a person ("T" for Tiến, "B" for Bố).
class InitialAvatar extends StatelessWidget {
  const InitialAvatar(
    this.name, {
    super.key,
    this.size = 40,
    this.strong = false,
    this.userProfile = false,
    this.showOnlineDot = false,
  });

  final String name;
  final double size;
  final bool strong;

  /// Warm charcoal editorial style for the signed-in caregiver's avatar.
  final bool userProfile;
  final bool showOnlineDot;

  static String initialOf(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    final last = words.isEmpty ? '' : words.last;
    return last.isEmpty ? '?' : last.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final BoxDecoration deco;
    final Color textColor;
    if (userProfile) {
      deco = BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.avatarTop, AppColors.avatarBottom],
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 10, offset: const Offset(0, 4))],
      );
      textColor = AppColors.avatarInk;
    } else if (strong) {
      deco = BoxDecoration(shape: BoxShape.circle, gradient: AppColors.heroGradient);
      textColor = Colors.white;
    } else {
      deco = BoxDecoration(shape: BoxShape.circle, color: AppColors.primarySoft);
      textColor = AppColors.primaryText;
    }

    final circle = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: deco,
      child: Text(
        initialOf(name),
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: size * 0.4, color: textColor, height: 1),
      ),
    );

    if (!showOnlineDot) return circle;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        circle,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: AppColors.ok,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.background, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}
