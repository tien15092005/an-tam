import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_surfaces.dart';
import '../../core/theme/tokens.dart';

/// First screen: the elder's phone and the caregiver's phone take different paths.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: AmbientScaffoldBg(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - AppSpacing.xl),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.lg),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 76,
                          height: 76,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: AppColors.heroGradient,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: AppShadows.glow(AppColors.primaryDeep),
                          ),
                          child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 38),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'An Tâm',
                        style: text.headlineMedium?.copyWith(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.7,
                          height: 1.15,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Nhắc bố mẹ uống thuốc, cả nhà cùng yên tâm',
                        style: text.bodyLarge?.copyWith(color: AppColors.inkSub, height: 1.45),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      _RoleCard(
                        icon: Icons.elderly_rounded,
                        title: 'Tôi là bố / mẹ',
                        subtitle: 'Nhập mã 6 số con gửi',
                        color: AppColors.primary,
                        background: AppColors.primarySoft,
                        onTap: () => context.push('/pair'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _RoleCard(
                        icon: Icons.family_restroom_rounded,
                        title: 'Tôi là người con',
                        subtitle: 'Đăng nhập để chăm sóc bố mẹ cùng anh chị em',
                        color: AppColors.navy,
                        background: AppColors.navySoft,
                        onTap: () => context.push('/login'),
                      ),
                      const Spacer(),
                      const SizedBox(height: AppSpacing.xl),
                      Center(
                        child: TextButton(
                          onPressed: () => context.push('/connection'),
                          child: const Text('Cài đặt máy chủ'),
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

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
      radius: AppRadius.lg,
      padding: const EdgeInsets.all(18),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: color, size: 30),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                const SizedBox(height: 3),
                Text(subtitle, style: text.bodyMedium?.copyWith(color: AppColors.inkSub, height: 1.38)),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 24),
        ],
      ),
    );
  }
}
