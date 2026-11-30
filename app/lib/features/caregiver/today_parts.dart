part of 'today_tab.dart';

/// Compact warm segmented pill switcher for families with multiple elders.
class ElderPillSwitcher extends StatelessWidget {
  const ElderPillSwitcher({
    super.key,
    required this.elders,
    required this.selectedId,
    required this.onChanged,
    this.compact = false,
  });

  final List<GroupMember> elders;
  final int? selectedId;
  final ValueChanged<int> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    Widget pill(GroupMember e) {
      final active = e.userId == selectedId;
      return Semantics(
        button: true,
        selected: active,
        label: e.displayName,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onTap: () => onChanged(e.userId),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 12, vertical: compact ? 6 : 7),
              decoration: BoxDecoration(
                color: active ? AppColors.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: AppColors.dark ? 0.3 : 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: compact ? 54 : 132),
                child: Text(
                  e.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? AppColors.ink : AppColors.muted,
                    height: 1.15,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (compact) {
      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppColors.surfaceTint,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < elders.length; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              pill(elders[i]),
            ],
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [for (final e in elders) pill(e)],
      ),
    );
  }
}

class _ElderPillSwitcher extends ElderPillSwitcher {
  const _ElderPillSwitcher({
    required super.elders,
    required super.selectedId,
    required super.onChanged,
    super.compact,
  });
}

class _EmptyFamily extends StatelessWidget {
  const _EmptyFamily({required this.owner});
  final bool owner;

  @override
  Widget build(BuildContext context) => SoftCard(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
          child: Icon(Icons.elderly, color: AppColors.primary, size: 24),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            owner
                ? 'Chưa có hồ sơ bố mẹ. Vào tab "Gia đình" để thêm bố / mẹ và lấy mã ghép máy.'
                : 'Chưa có hồ sơ bố mẹ. Người đặt lịch thuốc sẽ thêm.',
          ),
        ),
      ],
    ),
  );
}

/// Luxury emerald hero card with botanical arcs, expressive fraction, dose rhythm bars, and frosted next-dose bar.
class _Hero extends StatelessWidget {
  const _Hero({required this.view});
  final DayView view;

  static const _weekday = {1: 'Thứ Hai', 2: 'Thứ Ba', 3: 'Thứ Tư', 4: 'Thứ Năm', 5: 'Thứ Sáu', 6: 'Thứ Bảy', 7: 'Chủ Nhật'};

  @override
  Widget build(BuildContext context) {
    final total = view.slots.length;
    final taken = view.slots.where((s) => s.status == 'TAKEN').length;
    final next = view.byTime.entries.where((e) => e.value.any((s) => s.status == 'UPCOMING' || s.status == 'DUE')).firstOrNull;
    final d = view.date;
    final times = view.byTime.keys.take(5).toList();

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: AppShadows.glow(AppColors.primaryDeep),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: BotanicalArcsPainter(centerAlignment: Alignment(0.95, -0.95)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_weekday[d.weekday]}, ${d.day}/${d.month}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withValues(alpha: 0.78),
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (total == 0)
                              const Text(
                                'Hôm nay không có thuốc',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  height: 1.22,
                                ),
                              )
                            else
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '$taken',
                                      style: const TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        height: 1.05,
                                        letterSpacing: -0.8,
                                        fontFeatures: [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                    TextSpan(
                                      text: ' / $total liều',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.white.withValues(alpha: 0.8),
                                        height: 1.15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(color: Color(0xFF6EE7B7), shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 108),
                              child: Text(
                                view.callName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (total > 0) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      label: 'Đã uống $taken trên $total liều',
                      excludeSemantics: true,
                      child: Row(
                        children: [
                          for (var i = 0; i < view.slots.length; i++) ...[
                            if (i > 0) const SizedBox(width: 5),
                            Expanded(
                              child: Container(
                                height: 10,
                                decoration: BoxDecoration(
                                  color: _barColor(view.slots[i].status),
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (times.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Row(
                        mainAxisAlignment: times.length == 1 ? MainAxisAlignment.start : MainAxisAlignment.spaceBetween,
                        children: [
                          for (final t in times)
                            Text(
                              t,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withValues(alpha: 0.68),
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                  if (next != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.11),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.schedule_rounded, size: 16, color: Color(0xFF6EE7B7)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Liều tiếp theo ',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.78)),
                                  ),
                                  TextSpan(
                                    text: next.key,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      fontFeatures: [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' · ${next.value.map((s) => s.name).join(', ')}',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.88)),
                                  ),
                                ],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, height: 1.3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (total > 0 && taken == total) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.11),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF6EE7B7)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${view.callName} đã uống đủ thuốc hôm nay',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white, height: 1.25),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _barColor(String status) => switch (status) {
    'TAKEN' => const Color(0xFF6EE7B7),
    'MISSED' => const Color(0xFFFDA4AF),
    'NOT_TAKEN' => const Color(0xFFFCD34D),
    'DUE' => Colors.white,
    _ => Colors.white24,
  };
}

/// "Cần bạn xem": doses nobody confirmed and problems the parent reported. Hidden when all is well.
class _NeedsYou extends ConsumerWidget {
  const _NeedsYou({
    required this.groupId,
    required this.elderUserId,
    required this.view,
    required this.alerts,
    required this.onMark,
  });

  final int groupId;
  final int elderUserId;
  final DayView view;
  final List<AlertItem> alerts;
  final void Function(String time, List<DaySlot> slots) onMark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missed = <String, List<DaySlot>>{
      for (final e in view.byTime.entries)
        if (e.value.any((s) => s.status == 'MISSED' && s.canMark)) e.key: e.value.where((s) => s.status == 'MISSED').toList(),
    };
    // A "chưa xác nhận" alert for a dose already shown above would say the same thing twice.
    final today = ymd(view.date);
    final others = alerts
        .where((a) => !(a.kind == 'NOT_CONFIRMED' &&
            a.elderUserId == elderUserId &&
            a.scheduledDate == today &&
            missed.containsKey(a.scheduledTime)))
        .toList();
    final count = missed.length + others.length;
    if (count == 0) return const SizedBox.shrink();

    Future<void> resolve(AlertItem a) async {
      try {
        await resolveAlert(ref, groupId, a.id);
      } catch (e) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeNetworkError(e))));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel('Cần bạn xem · $count', color: AppColors.danger),
        for (final e in missed.entries)
          _AttentionCard(
            strong: true,
            title: 'Chưa xác nhận liều ${e.key}',
            badge: 'Quá ${_minutesSince(view.date, e.key)} phút',
            subtitle: e.value.map((s) => [s.name, s.dosage].whereType<String>().join(' ')).join(', '),
            actions: [
              if (view.phone != null)
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () => callNumber(view.phone!),
                    icon: const Icon(Icons.call_rounded, size: 17),
                    label: Text('Gọi ${_short(view.callName)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              if (view.phone != null) const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 3,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: () => onMark(e.key, e.value.where((s) => s.canMark).toList()),
                  child: const Text('Đánh dấu đã uống', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
        for (final a in others)
          _AttentionCard(
            icon: a.icon,
            title: a.sentence,
            subtitle: 'Lúc ${hhmmOf(a.createdAt)} ngày ${a.createdAt.day}/${a.createdAt.month}',
            trailing: TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => resolve(a),
              child: const Text('Đã xử lý'),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }

  static String _short(String callName) {
    final w = callName.trim().split(RegExp(r'\s+'));
    return w.isEmpty ? callName : w.first.toLowerCase();
  }

  static int _minutesSince(DateTime date, String hhmm) {
    final p = hhmm.split(':');
    final due = DateTime(date.year, date.month, date.day, int.parse(p[0]), int.parse(p[1]));
    return DateTime.now().difference(due).inMinutes.clamp(0, 24 * 60);
  }
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({
    required this.title,
    required this.subtitle,
    this.badge,
    this.icon,
    this.actions,
    this.trailing,
    this.strong = false,
  });

  final String title;
  final String subtitle;
  final String? badge;
  final IconData? icon;
  final List<Widget>? actions;
  final Widget? trailing;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      gradient: strong ? AppColors.dangerCardGradient : null,
      borderColor: strong ? AppColors.danger.withValues(alpha: 0.25) : AppColors.hairline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (strong) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
                  ),
                ),
                const SizedBox(width: 10),
              ] else if (icon != null) ...[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: AppColors.dangerSoft, shape: BoxShape.circle),
                  child: Icon(icon, color: AppColors.danger, size: 20),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: AppColors.dangerSoft,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              badge!,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.danger,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(subtitle, style: text.bodySmall?.copyWith(color: AppColors.inkSub)),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          if (actions != null) ...[
            const SizedBox(height: 12),
            Row(children: actions!),
          ],
        ],
      ),
    );
  }
}

/// One alarm time of the day: "07:30 · Amlodipin, Vitamin B · status".
class _TimeRow extends StatelessWidget {
  const _TimeRow({required this.time, required this.slots, required this.onTap});

  final String time;
  final List<DaySlot> slots;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // The worst status of the time decides the label: one unconfirmed medicine makes the row red.
    const order = ['MISSED', 'NOT_TAKEN', 'DUE', 'UPCOMING', 'SKIPPED', 'TAKEN'];
    final status = order.firstWhere((o) => slots.any((s) => s.status == o), orElse: () => slots.first.status);
    final (_, label, color, soft) = statusStyle(status);
    final isMissed = status == 'MISSED';
    final rowRadius = BorderRadius.circular(16);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: isMissed ? AppColors.dangerSoft.withValues(alpha: 0.7) : Colors.transparent,
        borderRadius: rowRadius,
        child: InkWell(
          borderRadius: rowRadius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  child: Text(
                    time,
                    style: text.titleSmall?.copyWith(
                      color: isMissed ? AppColors.danger : AppColors.ink,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    slots.map((s) => s.name).join(', '),
                    style: text.bodyLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (status == 'TAKEN')
                  Semantics(
                    label: label,
                    excludeSemantics: true,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(color: AppColors.okSoft, shape: BoxShape.circle),
                      child: Icon(Icons.check_rounded, size: 16, color: AppColors.ok),
                    ),
                  )
                else if (status == 'UPCOMING')
                  Text('Sắp tới', style: text.labelMedium?.copyWith(color: AppColors.muted, fontWeight: FontWeight.w500))
                else
                  StatusPill(label: label, color: color, background: soft),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({required this.exercise});
  final DayExercise exercise;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final e = exercise;
    final (_, label, color) = e.look;
    final bg = switch (e.status) {
      'MISSED' => AppColors.warnSoft,
      'DUE' => AppColors.primarySoft,
      _ => AppColors.okSoft,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              e.time,
              style: text.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Icon(Icons.directions_walk, size: 18, color: AppColors.ok),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${e.title}${e.durationMin == null ? '' : ' ${e.durationMin} phút'}',
              style: text.bodyLarge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (e.status == 'DONE')
            Semantics(
              label: label,
              excludeSemantics: true,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: AppColors.okSoft, shape: BoxShape.circle),
                child: Icon(Icons.check_rounded, size: 16, color: AppColors.ok),
              ),
            )
          else if (e.status == 'UPCOMING')
            Text('Sắp tới', style: text.labelMedium?.copyWith(color: AppColors.muted, fontWeight: FontWeight.w500))
          else
            StatusPill(label: label, color: color, background: bg),
        ],
      ),
    );
  }
}

/// One elder's day: progress, timeline with mark / undo, exercises. Used by "Hôm nay" and the calendar.
class DayDetails extends StatelessWidget {
  const DayDetails({super.key, required this.view, required this.onMark, required this.onUndo});

  final DayView view;
  final void Function(String time, List<DaySlot> slots) onMark;
  final ValueChanged<DaySlot> onUndo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = view.counts;
    final total = c['total'] ?? 0;
    final taken = c['taken'] ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(view.callName, style: text.titleLarge)),
                  if (view.phone != null)
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: () => callNumber(view.phone!),
                      icon: const Icon(Icons.phone, size: 18),
                      label: const Text('Gọi'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                label: 'Đã uống $taken trên $total lần',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : taken / total,
                    minHeight: 10,
                    color: AppColors.ok,
                    backgroundColor: AppColors.okSoft,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text('Đã uống $taken/$total', style: text.titleMedium),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  if ((c['missed'] ?? 0) > 0) _Count('MISSED', c['missed']!),
                  if ((c['notTaken'] ?? 0) > 0) _Count('NOT_TAKEN', c['notTaken']!),
                  if ((c['due'] ?? 0) > 0) _Count('DUE', c['due']!),
                  if ((c['upcoming'] ?? 0) > 0) _Count('UPCOMING', c['upcoming']!),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                view.missedLast7Days == 0
                    ? '7 ngày qua: không có lần nào bị bỏ lỡ'
                    : '7 ngày qua: ${view.missedLast7Days} lần chưa có xác nhận',
                style: text.bodyMedium?.copyWith(color: view.missedLast7Days == 0 ? AppColors.muted : AppColors.danger),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (view.slots.isEmpty) const _Message(icon: Icons.event_available, text: 'Không có lịch uống thuốc ngày này.'),
        for (final e in view.byTime.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
            child: Row(
              children: [
                Icon(Icons.access_time, color: AppColors.primary, size: 18),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text(e.key, style: text.titleMedium)),
                if (e.value.where((s) => s.canMark).length > 1)
                  TextButton(
                    style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: () => onMark(e.key, e.value.where((s) => s.canMark).toList()),
                    child: const Text('Đánh dấu cả giờ này'),
                  ),
              ],
            ),
          ),
          for (final s in e.value) SlotCard(slot: s, onMark: () => onMark(s.time, [s]), onUndo: () => onUndo(s)),
        ],
        if (view.exercises.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
            child: Text('Tập thể dục', style: text.titleMedium),
          ),
          for (final e in view.exercises)
            SoftCard(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: AppColors.okSoft, borderRadius: BorderRadius.circular(AppRadius.sm)),
                  child: Icon(Icons.directions_walk, color: AppColors.ok),
                ),
                title: Text('${e.time} · ${e.title}${e.durationMin == null ? '' : ' (${e.durationMin} phút)'}'),
                subtitle: Row(
                  children: [
                    Icon(e.look.$1, size: 16, color: e.look.$3),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        e.loggedAt == null ? e.look.$2 : '${e.look.$2} lúc ${hhmmOf(e.loggedAt!)}',
                        style: TextStyle(color: e.look.$3),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(
          'Ảnh và mô tả chỉ để tham khảo. Nếu nghi ngờ, đối chiếu vỏ thuốc và hỏi dược sĩ, bác sĩ.',
          style: text.bodySmall?.copyWith(color: AppColors.muted),
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.status, this.n);
  final String status;
  final int n;

  @override
  Widget build(BuildContext context) {
    final (icon, label, color, _) = statusStyle(status);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: AppSpacing.xs),
        Text('$label: $n', style: TextStyle(color: color)),
      ],
    );
  }
}

class SlotCard extends StatelessWidget {
  const SlotCard({super.key, required this.slot, required this.onMark, required this.onUndo});

  final DaySlot slot;
  final VoidCallback onMark;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (_, label, color, soft) = statusStyle(slot.status);
    final details = [slot.answeredBy, slot.checkText].whereType<String>().join(' · ');
    return SoftCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              slot.imageUrl == null ? const NoMedPhoto(size: 56) : RemoteMedPhoto(url: slot.imageUrl!, size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(slot.name, style: text.titleSmall),
                    if (slot.dosage != null || slot.description != null)
                      Text([slot.dosage, slot.description].whereType<String>().join(' · '), style: text.bodySmall),
                    const SizedBox(height: 6),
                    StatusPill(label: label, color: color, background: soft),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(details, style: text.bodySmall?.copyWith(color: AppColors.muted)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (slot.canMark || slot.canUndo) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: slot.canMark
                  ? OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: onMark,
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Đánh dấu'),
                    )
                  : TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: onUndo,
                      icon: const Icon(Icons.undo, size: 18),
                      label: const Text('Hoàn tác'),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry});
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      children: [
        Icon(icon, size: 40, color: AppColors.muted),
        const SizedBox(height: AppSpacing.sm),
        Text(text, textAlign: TextAlign.center),
        if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Thử lại')),
      ],
    ),
  );
}
