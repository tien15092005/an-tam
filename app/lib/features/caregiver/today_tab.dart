import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_surfaces.dart';
import '../../core/theme/section_label.dart';
import '../../core/theme/tokens.dart';
import '../care/care_api.dart';
import '../elder/call_children.dart' show callNumber;
import '../groups/code_dialog.dart' show confirm;
import '../groups/groups_api.dart';
import '../medications/med_photo.dart';
import 'today_api.dart';

part 'today_parts.dart';

/// "Hôm nay" (plan §10), super-minimal: one sentence on how the day goes, then only what needs you,
/// then the day as short rows. Refreshes itself every 30 seconds while open.
class TodayTab extends ConsumerStatefulWidget {
  const TodayTab({
    super.key,
    required this.group,
    required this.elderUserId,
    required this.onElderChanged,
    this.onOpenProfile,
  });

  final GroupDetail group;
  final int? elderUserId;
  final ValueChanged<int> onElderChanged;
  final VoidCallback? onOpenProfile;

  @override
  ConsumerState<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends ConsumerState<TodayTab> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _reload());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  ElderDay? get _day {
    final id = widget.elderUserId;
    if (id == null) return null;
    return (groupId: widget.group.id, elderUserId: id, date: ymd(DateTime.now()));
  }

  void _reload() {
    if (!mounted) return;
    ref.invalidate(openAlertsProvider(widget.group.id));
    final day = _day;
    if (day != null) ref.invalidate(dayViewProvider(day));
  }

  Future<void> _mark(ElderDay day, DayView view, String time, List<DaySlot> slots) =>
      markDoses(context, ref, day, view, time, slots, onDone: _reload);

  void _openTime(ElderDay day, DayView view, String time) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: Consumer(
          builder: (context, ref, _) {
            final v = ref.watch(dayViewProvider(day)).value ?? view;
            final slots = v.byTime[time] ?? const <DaySlot>[];
            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.lg),
              children: [
                Text('Liều $time', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                for (final s in slots)
                  SlotCard(
                    slot: s,
                    onMark: () => _mark(day, v, s.time, [s]),
                    onUndo: () => undoMark(context, ref, day, s, onDone: _reload),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _firstName(String? name) {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return 'bạn';
    final words = trimmed.split(RegExp(r'\s+'));
    return words.last;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final me = ref.watch(meProvider).value;
    final elders = widget.group.members.where((m) => m.role == GroupRole.elder).toList();
    final day = _day;
    final view = day == null ? null : ref.watch(dayViewProvider(day));
    final v = view?.value;
    final alerts = ref.watch(openAlertsProvider(widget.group.id)).value ?? const <AlertItem>[];

    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        if (day == null) return;
        try {
          await ref.read(dayViewProvider(day).future);
        } catch (_) {
          // The error is shown in the list.
        }
      },
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          104 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: widget.onOpenProfile,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                      child: Row(
                        children: [
                          InitialAvatar(
                            me?.displayName ?? widget.group.name,
                            size: 40,
                            userProfile: true,
                            showOnlineDot: true,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Chào ${_firstName(me?.displayName)}',
                                  style: text.titleSmall?.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.2),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  widget.group.name,
                                  style: text.bodySmall?.copyWith(fontSize: 11.5, color: AppColors.muted, height: 1.2),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (elders.length == 2) ...[
                const SizedBox(width: 8),
                _ElderPillSwitcher(
                  elders: elders,
                  selectedId: widget.elderUserId,
                  onChanged: widget.onElderChanged,
                  compact: true,
                ),
              ],
              if (v?.phone != null) ...[
                const SizedBox(width: 8),
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.hairline),
                    boxShadow: AppShadows.card,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: IconButton(
                      tooltip: 'Gọi ${v!.callName}',
                      padding: EdgeInsets.zero,
                      color: AppColors.primary,
                      onPressed: () => callNumber(v.phone!),
                      icon: const Icon(Icons.call_rounded, size: 20),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (elders.length > 2) ...[
            const SizedBox(height: AppSpacing.sm),
            _ElderPillSwitcher(
              elders: elders,
              selectedId: widget.elderUserId,
              onChanged: widget.onElderChanged,
              compact: false,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (elders.isEmpty)
            _EmptyFamily(owner: widget.group.iAmOwner)
          else if (view == null || (view.isLoading && v == null))
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (v == null)
            _Message(icon: Icons.cloud_off, text: describeNetworkError(view.error!), onRetry: _reload)
          else ...[
            _Hero(view: v),
            const SizedBox(height: AppSpacing.lg),
            _NeedsYou(
              groupId: widget.group.id,
              elderUserId: day!.elderUserId,
              view: v,
              alerts: alerts,
              onMark: (time, slots) => _mark(day, v, time, slots),
            ),
            const SectionLabel('Lịch hôm nay'),
            if (v.slots.isEmpty && v.exercises.isEmpty)
              const _Message(icon: Icons.event_available, text: 'Hôm nay không có lịch uống thuốc.')
            else
              SoftCard(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    for (final e in v.byTime.entries)
                      _TimeRow(time: e.key, slots: e.value, onTap: () => _openTime(day, v, e.key)),
                    for (final e in v.exercises) _ExerciseRow(exercise: e),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Text(
                v.missedLast7Days == 0
                    ? '7 ngày qua không có liều nào bị bỏ lỡ.'
                    : '7 ngày qua có ${v.missedLast7Days} liều chưa được xác nhận.',
                style: text.bodySmall?.copyWith(color: v.missedLast7Days == 0 ? AppColors.muted : AppColors.danger),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Asks first, then marks the doses taken for the elder; their phone stops ringing.
Future<void> markDoses(
  BuildContext context,
  WidgetRef ref,
  ElderDay day,
  DayView view,
  String time,
  List<DaySlot> slots, {
  required VoidCallback onDone,
}) async {
  final names = slots.map((s) => s.name).join(', ');
  final ok = await confirm(
    context,
    title: 'Đánh dấu đã uống?',
    message:
        'Chỉ đánh dấu khi bạn chắc chắn ${view.callName} đã uống $names (giờ $time). '
        'Điện thoại của ${view.callName} sẽ ngừng nhắc lần này.',
    action: 'Đã uống',
  );
  if (!ok || !context.mounted) return;
  await _run(
    context,
    () => ref.read(todayApiProvider).mark(day, time, slots.map((s) => s.medicationId).toList()),
    done: 'Đã đánh dấu. Máy của ${view.callName} sẽ ngừng nhắc khi nhận được.',
    onDone: onDone,
  );
}

Future<void> undoMark(BuildContext context, WidgetRef ref, ElderDay day, DaySlot s, {required VoidCallback onDone}) async {
  final ok = await confirm(
    context,
    title: 'Hoàn tác?',
    message: 'Bỏ đánh dấu "đã uống" cho ${s.name} lúc ${s.time}.',
    action: 'Hoàn tác',
  );
  if (!ok || !context.mounted) return;
  await _run(context, () => ref.read(todayApiProvider).undo(day, s.doseLogId!), done: 'Đã hoàn tác', onDone: onDone);
}

Future<void> _run(
  BuildContext context,
  Future<void> Function() action, {
  required String done,
  required VoidCallback onDone,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    onDone();
    messenger.showSnackBar(SnackBar(content: Text(done)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(describeNetworkError(e))));
  }
}
