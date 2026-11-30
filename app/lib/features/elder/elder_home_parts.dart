part of 'elder_home_screen.dart';

String _doseSpeech(ElderMed m) => [
  m.name,
  if (m.dosage != null) m.dosage!,
  if (m.description.isNotEmpty) m.description,
  if (m.note != null) m.note!,
].join('. ');

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.background, required this.text, this.onTap});

  final IconData icon;
  final Color color;
  final Color background;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SoftCard(
    margin: const EdgeInsets.only(bottom: AppSpacing.md),
    padding: const EdgeInsets.all(AppSpacing.md),
    radius: AppRadius.lg,
    color: background,
    borderColor: color.withValues(alpha: 0.3),
    onTap: onTap,
    child: Row(
      children: [
        Icon(icon, color: color, size: 30),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
        if (onTap != null) Icon(Icons.chevron_right_rounded, color: color, size: 28),
      ],
    ),
  );
}

void _showDose(BuildContext context, DoseSlot slot) {
  final m = slot.med;
  final speech = _doseSpeech(m);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Theme(
      data: AppTheme.build(UiDensity.elder),
      child: Builder(
        builder: (context) {
          final text = Theme.of(context).textTheme;
          final size = (MediaQuery.of(context).size.width - 2 * AppSpacing.lg).clamp(120.0, 320.0);
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  m.photos.isEmpty ? NoMedPhoto(size: size) : LocalMedPhoto(path: m.photos.first, size: size),
                  if (m.photos.length > 1) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text('Ảnh bao bì', style: text.bodyLarge),
                    LocalMedPhoto(path: m.photos[1], size: size * 0.6),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Text(m.name, style: text.headlineSmall, textAlign: TextAlign.center),
                  Text(
                    'Uống lúc ${hhmm(slot.at)}${m.dosage == null ? '' : ' · ${m.dosage}'}',
                    style: text.titleMedium?.copyWith(color: AppColors.primaryText),
                    textAlign: TextAlign.center,
                  ),
                  if (m.description.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(m.description, style: text.bodyLarge, textAlign: TextAlign.center),
                  ],
                  if (m.note != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      m.note!,
                      style: text.bodyLarge?.copyWith(color: AppColors.muted),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(72),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    onPressed: () => AlarmChannel.speak(speech),
                    icon: const Icon(Icons.volume_up_rounded, size: 30),
                    label: const Text('Nghe đọc'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Nếu nghi ngờ, hãy đối chiếu vỏ thuốc và hỏi dược sĩ, bác sĩ.',
                    style: text.bodyMedium?.copyWith(color: AppColors.muted),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// The next dose: elevated card with pill photo and "Nghe đọc" pill. Tap for details.
class _NextCard extends StatelessWidget {
  const _NextCard({required this.slot, required this.now});

  final DoseSlot slot;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final m = slot.med;
    final due = slot.statusAt(now) == DoseStatus.due;
    return SoftCard(
      radius: AppRadius.xl,
      borderColor: AppColors.primary.withValues(alpha: 0.22),
      borderWidth: 1.25,
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      onTap: () => _showDose(context, slot),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  due ? 'Đến giờ uống · ${hhmm(slot.at)}' : 'Tiếp theo · ${hhmm(slot.at)}',
                  style: text.titleMedium?.copyWith(
                    color: AppColors.primaryText,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Semantics(
                button: true,
                label: 'Nghe đọc ${m.name}',
                child: Material(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => AlarmChannel.speak(_doseSpeech(m)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.volume_up_rounded, size: 19, color: AppColors.primaryText),
                          const SizedBox(width: 5),
                          Text(
                            'Nghe đọc',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryText,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              m.photos.isEmpty ? const NoMedPhoto(size: 88) : LocalMedPhoto(path: m.photos.first, size: 88),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.name,
                      style: text.headlineSmall?.copyWith(
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                        height: 1.18,
                        color: AppColors.ink,
                      ),
                    ),
                    if (m.dosage != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        m.dosage!,
                        style: text.bodyLarge?.copyWith(
                          fontSize: 21,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText,
                        ),
                      ),
                    ],
                    if (m.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        m.description,
                        style: text.bodyLarge?.copyWith(color: AppColors.inkSub, fontSize: 20),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A dose whose alarm went quiet without an answer. The elder can still answer it here.
class _WaitingCard extends StatelessWidget {
  const _WaitingCard({required this.minute, required this.slots, required this.onTaken, required this.onNotTaken});

  final DateTime minute;
  final List<DoseSlot> slots;
  final VoidCallback onTaken;
  final VoidCallback onNotTaken;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      gradient: AppColors.warnCardGradient,
      borderColor: AppColors.warn.withValues(alpha: 0.32),
      borderWidth: 1.5,
      radius: AppRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: AppColors.warn,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: AppColors.warn.withValues(alpha: 0.35), blurRadius: 6)],
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Text(
                  'Thuốc ${hhmm(minute)} chưa trả lời',
                  style: text.titleMedium?.copyWith(
                    fontSize: 20.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.warn,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            slots.map((d) => [d.med.name, d.med.dosage].whereType<String>().join(' ')).join(', '),
            style: text.titleLarge?.copyWith(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.ink),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.ok,
              foregroundColor: AppColors.onAccent,
              minimumSize: const Size.fromHeight(80),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              textStyle: text.titleMedium?.copyWith(fontSize: 23, fontWeight: FontWeight.w700),
            ),
            onPressed: onTaken,
            icon: const Icon(Icons.check_rounded, size: 32),
            label: const Text('ĐÃ UỐNG RỒI'),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(64),
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.ink,
              side: BorderSide(color: AppColors.line, width: 1.25),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: onNotTaken,
            child: const Text('Chưa uống được'),
          ),
        ],
      ),
    );
  }
}

/// "07:30 · Đã uống thuốc" in green (or amber for "chưa uống được").
class _DoneRow extends StatelessWidget {
  const _DoneRow({required this.ok, required this.label, this.onTap});

  final bool ok;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = ok ? AppColors.ok : AppColors.warn;
    final bg = ok ? AppColors.okSoft : AppColors.warnSoft;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: color.withValues(alpha: 0.22)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 66),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    child: Icon(
                      ok ? Icons.check_rounded : Icons.priority_high_rounded,
                      color: AppColors.onAccent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      label,
                      style: text.titleMedium?.copyWith(fontSize: 20.5, fontWeight: FontWeight.w600, color: AppColors.ink),
                    ),
                  ),
                  if (onTap != null) Icon(Icons.chevron_right_rounded, color: color.withValues(alpha: 0.7), size: 26),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One exercise of today; "Tôi đi tập đây" once it is time (or later), "Đã tập" after.
class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({required this.slot, required this.now, required this.onGo});

  final ExerciseSlot slot;
  final DateTime now;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final st = slot.statusAt(now);
    final (label, icon, color, soft) = st == DoseStatus.taken
        ? ('Đã tập', Icons.check_circle_rounded, AppColors.ok, AppColors.okSoft)
        : st == DoseStatus.missed
        ? ('Chưa tập', Icons.error_outline_rounded, AppColors.warn, AppColors.warnSoft)
        : statusLook(st);
    final e = slot.exercise;
    return SoftCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      radius: AppRadius.lg,
      color: soft,
      borderColor: color.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.ok.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.directions_walk_rounded, size: 30, color: AppColors.ok),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hhmm(slot.at),
                      style: text.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 24),
                    ),
                    Text(e.title, style: text.titleMedium?.copyWith(fontSize: 22, fontWeight: FontWeight.w700)),
                    if (e.durationMin != null) Text('${e.durationMin} phút', style: text.bodyLarge),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(icon, color: color, size: 22),
                        const SizedBox(width: AppSpacing.xs + 2),
                        Flexible(
                          child: Text(
                            label == 'Đến giờ uống' ? 'Đến giờ tập' : label,
                            style: text.bodyLarge?.copyWith(color: color, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (st == DoseStatus.due || st == DoseStatus.missed) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.ok,
                foregroundColor: AppColors.onAccent,
                minimumSize: const Size.fromHeight(72),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                textStyle: text.titleMedium?.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              onPressed: onGo,
              icon: const Icon(Icons.directions_walk_rounded, size: 30),
              label: const Text('TÔI ĐI TẬP ĐÂY'),
            ),
          ],
        ],
      ),
    );
  }
}
