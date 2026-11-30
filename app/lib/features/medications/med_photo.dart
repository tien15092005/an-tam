import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import 'medications_api.dart';

/// A medication photo loaded through the signed-in API client (caregiver side).
class RemoteMedPhoto extends ConsumerWidget {
  const RemoteMedPhoto({super.key, required this.url, this.size = 64});

  final String url;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(medicationImageProvider(url));
    return _Frame(
      size: size,
      child: bytes.when(
        data: (b) => Image.memory(b, fit: BoxFit.cover, width: size, height: size),
        loading: () => const Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
        error: (_, _) => Icon(Icons.broken_image_outlined, color: AppColors.muted),
      ),
    );
  }
}

/// A photo already saved on the elder's phone (works offline).
class LocalMedPhoto extends StatelessWidget {
  const LocalMedPhoto({super.key, required this.path, this.size = 96, this.lightSurface = false});

  final String path;
  final double size;
  final bool lightSurface;

  @override
  Widget build(BuildContext context) => _Frame(
    size: size,
    lightSurface: lightSurface,
    child: Image.file(
      File(path),
      fit: BoxFit.cover,
      width: size,
      height: size,
      errorBuilder: (_, _, _) => Icon(
        Icons.medication_outlined,
        color: lightSurface ? Palette.light.primary : AppColors.primary,
        size: size * 0.45,
      ),
    ),
  );
}

/// Placeholder when a medication has no photo yet.
class NoMedPhoto extends StatelessWidget {
  const NoMedPhoto({super.key, this.size = 64, this.lightSurface = false});

  final double size;
  final bool lightSurface;

  @override
  Widget build(BuildContext context) => _Frame(
    size: size,
    lightSurface: lightSurface,
    child: Icon(
      Icons.medication_outlined,
      color: lightSurface ? Palette.light.primary : AppColors.primary,
      size: size * 0.46,
    ),
  );
}

class _Frame extends StatelessWidget {
  const _Frame({required this.size, required this.child, this.lightSurface = false});

  final double size;
  final Widget child;
  final bool lightSurface;

  @override
  Widget build(BuildContext context) {
    final radius = (size * 0.26).clamp(12.0, 28.0);
    final useDark = AppColors.dark && !lightSurface;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: useDark
              ? const [Color(0xFF232C2A), Color(0xFF19201E)]
              : const [Color(0xFFFBF8F2), Color(0xFFEDE6D9)],
        ),
        border: Border.all(color: useDark ? Palette.dark.hairline : Palette.light.hairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: useDark ? 0.25 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - 0.5),
        child: Center(child: child),
      ),
    );
  }
}
