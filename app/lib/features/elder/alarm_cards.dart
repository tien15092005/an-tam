part of 'alarm_screen.dart';

/// Fixed ceramic-white card palette for ultra-high contrast on the deep emerald sanctuary,
/// regardless of system light/dark mode.
const _ceramicInk = Color(0xFF171513);
const _ceramicMuted = Color(0xFF57524C);
const _ceramicEmerald = Color(0xFF0C6B62);
const _ceramicEmeraldSoft = Color(0xFFE3F4F1);
const _ceramicOk = Color(0xFF147A3A);
const _ceramicOkSoft = Color(0xFFE7F6EC);

class _CeramicAlarmCard extends StatelessWidget {
  const _CeramicAlarmCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.97),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white.withValues(alpha: 0.65)),
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: 0.24), blurRadius: 28, offset: const Offset(0, 12)),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md + 4),
        child: child,
      ),
    ),
  );
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.minute, required this.exercise, this.onGo});

  final DateTime minute;
  final ElderExercise exercise;

  /// Shown only when medicines ring at the same minute (the big button handles exercise-only alarms).
  final VoidCallback? onGo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hhmm = '${minute.hour.toString().padLeft(2, '0')}:${minute.minute.toString().padLeft(2, '0')}';
    return _CeramicAlarmCard(
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(color: _ceramicOkSoft, shape: BoxShape.circle),
                child: const Icon(
                  Icons.directions_walk_rounded,
                  size: 54,
                  color: _ceramicOk,
                  semanticLabel: 'Tập thể dục',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                exercise.title,
                style: text.headlineSmall?.copyWith(
                  color: _ceramicInk,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  height: 1.18,
                ),
                textAlign: TextAlign.center,
              ),
              if (exercise.durationMin != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${exercise.durationMin} phút',
                  style: text.titleMedium?.copyWith(color: _ceramicEmerald, fontSize: 22, fontWeight: FontWeight.w700),
                ),
              ],
              if (exercise.note != null) ...[
                const SizedBox(height: AppSpacing.xs + 2),
                Text(
                  exercise.note!,
                  style: text.bodyLarge?.copyWith(color: _ceramicMuted, fontSize: 20),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: _ceramicOkSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule_rounded, size: 18, color: _ceramicOk),
                    const SizedBox(width: 6),
                    Text(
                      'Giờ tập $hhmm',
                      style: text.bodyLarge?.copyWith(
                        color: _ceramicOk,
                        fontSize: 17.5,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              if (onGo != null) ...[
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: _ceramicOkSoft,
                    foregroundColor: _ceramicOk,
                    side: BorderSide(color: _ceramicOk.withValues(alpha: 0.35), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: onGo,
                  icon: const Icon(Icons.directions_walk_rounded),
                  label: const Text('Tôi đi tập đây'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MedCard extends StatelessWidget {
  const _MedCard({required this.minute, required this.med});

  final DateTime minute;
  final ElderMed med;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hhmm = '${minute.hour.toString().padLeft(2, '0')}:${minute.minute.toString().padLeft(2, '0')}';
    return _CeramicAlarmCard(
      child: LayoutBuilder(
        builder: (context, box) {
          final photo = (box.maxWidth * 0.56).clamp(120.0, 180.0);
          return Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Semantics(
                    label: 'Ảnh thuốc ${med.name}',
                    image: true,
                    child: med.photos.isEmpty
                        ? NoMedPhoto(size: photo, lightSurface: true)
                        : LocalMedPhoto(path: med.photos.first, size: photo, lightSurface: true),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    med.name,
                    style: text.headlineSmall?.copyWith(
                      color: _ceramicInk,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      height: 1.18,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (med.dosage != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      med.dosage!,
                      style: text.titleMedium?.copyWith(
                        color: _ceramicEmerald,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (med.description.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs + 2),
                    Text(
                      med.description,
                      style: text.bodyLarge?.copyWith(color: _ceramicMuted, fontSize: 20),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (med.note != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      med.note!,
                      style: text.bodyLarge?.copyWith(color: _ceramicMuted, fontSize: 19),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: _ceramicEmeraldSoft,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.schedule_rounded, size: 18, color: _ceramicEmerald),
                        const SizedBox(width: 6),
                        Text(
                          'Giờ uống $hhmm',
                          style: text.bodyLarge?.copyWith(
                            color: _ceramicEmerald,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
