import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Soft atmospheric light wash at the top of a screen (Oura / Airbnb style),
/// melting seamlessly into [AppColors.background].
class AmbientScaffoldBg extends StatelessWidget {
  const AmbientScaffoldBg({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final aura = AppColors.dark
        ? const Color(0xFF2DD4BF).withValues(alpha: 0.13)
        : const Color(0xFF108476).withValues(alpha: 0.12);
    final warmMid = AppColors.dark
        ? const Color(0xFF0F766E).withValues(alpha: 0.05)
        : const Color(0xFFEAB308).withValues(alpha: 0.045);

    return ColoredBox(
      color: AppColors.background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -1.05),
                  radius: 1.15,
                  colors: [aura, warmMid, AppColors.background.withValues(alpha: 0)],
                  stops: const [0.0, 0.52, 1.0],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Elevated ceramic-like card with multi-layer ambient shadow and low-alpha hairline border.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.radius = AppRadius.lg,
    this.color,
    this.gradient,
    this.borderColor,
    this.borderWidth = 1.0,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final double borderWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shapeRadius = BorderRadius.circular(radius);
    final inner = Padding(padding: padding ?? EdgeInsets.zero, child: child);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? AppColors.surface) : null,
        gradient: gradient,
        borderRadius: shapeRadius,
        border: Border.all(color: borderColor ?? AppColors.hairline, width: borderWidth),
        boxShadow: AppShadows.card,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: shapeRadius,
        clipBehavior: Clip.antiAlias,
        child: onTap != null ? InkWell(onTap: onTap, borderRadius: shapeRadius, child: inner) : inner,
      ),
    );
  }
}

/// Clean status pill with a 6dp dot + concise label (avoids noisy icon clutter).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    required this.background,
    this.fontSize = 11.5,
  });

  final String label;
  final Color color;
  final Color background;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppRadius.pill)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, color: color, height: 1.1),
          ),
        ),
      ],
    ),
  );
}

/// One destination inside [FloatingGlassDock].
class DockItem {
  const DockItem({required this.label, required this.icon, this.badge = 0});
  final String label;
  final IconData icon;
  final int badge;
}

/// Floating frosted-glass capsule bottom navigation dock (One UI 7 / iOS modern style).
class FloatingGlassDock extends StatelessWidget {
  const FloatingGlassDock({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<DockItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final glassBg = AppColors.dark
        ? const Color(0xFF1A2220).withValues(alpha: 0.88)
        : Colors.white.withValues(alpha: 0.9);
    final rimColor = AppColors.dark ? Colors.white.withValues(alpha: 0.09) : const Color(0xFF171513).withValues(alpha: 0.06);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: AppShadows.dock,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: glassBg,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: rimColor),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          flex: i == selectedIndex ? 16 : 9,
                          child: _DockButton(
                            item: items[i],
                            selected: i == selectedIndex,
                            onTap: () => onSelected(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({required this.item, required this.selected, required this.onTap});

  final DockItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBg = AppColors.primary;
    final fg = selected ? AppColors.onAccent : AppColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: item.badge > 0 ? '${item.label}, ${item.badge} thông báo' : item.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(horizontal: selected ? 10 : 8, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(item.icon, size: 21, color: fg),
                  if (item.badge > 0 && !selected)
                    Positioned(
                      right: -3,
                      top: -2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
                      ),
                    ),
                ],
              ),
              if (selected) ...[
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fg, height: 1.1),
                  ),
                ),
                if (item.badge > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: AppColors.dark
                          ? AppColors.onAccent.withValues(alpha: 0.16)
                          : Colors.white.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${item.badge}',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: fg, height: 1.1),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Delicate concentric geometric arcs used in the caregiver Hero card and elder Alarm sanctuary.
class BotanicalArcsPainter extends CustomPainter {
  const BotanicalArcsPainter({
    this.centerAlignment = const Alignment(1.0, -1.0),
    this.color = const Color(0x22FFFFFF),
    this.fillInner = false,
  });

  final Alignment centerAlignment;
  final Color color;
  final bool fillInner;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * (0.5 + centerAlignment.x * 0.5);
    final cy = size.height * (0.5 + centerAlignment.y * 0.5);
    final center = Offset(cx, cy);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = color;

    if (fillInner) {
      canvas.drawCircle(
        center,
        78,
        Paint()
          ..style = PaintingStyle.fill
          ..color = color.withValues(alpha: color.a * 0.3),
      );
    }
    for (final r in const [44.0, 82.0, 124.0, 168.0]) {
      canvas.drawCircle(center, r, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant BotanicalArcsPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.centerAlignment != centerAlignment || oldDelegate.fillInner != fillInner;
}
