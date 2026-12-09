import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_surfaces.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../domain/voice_intent.dart';
import '../../reminder/alarm_channel.dart';
import '../../reminder/elder_schedule.dart';
import '../../reminder/outbox.dart';
import '../../reminder/schedule_sync.dart';
import '../medications/med_photo.dart';
import 'voice_button.dart';

export '../../reminder/alarm_channel.dart' show doseMinuteOf;

part 'alarm_cards.dart';

/// What the question screen needs: the reports started by the answer, and which answer it was.
class QuestionArgs {
  const QuestionArgs(this.eventIds, {required this.taken});
  final List<String> eventIds;
  final bool taken;
}

/// Full-screen alarm over the lock screen (plan §9): every medicine due, with photo and description,
/// from the copy saved on the phone (works offline). Ends by an answer or a 10-minute snooze; unanswered,
/// the phone goes quiet after 2 minutes and rings again twice, 10 minutes apart (AlarmService).
class AlarmScreen extends ConsumerStatefulWidget {
  const AlarmScreen({super.key});

  @override
  ConsumerState<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends ConsumerState<AlarmScreen> {
  List<int> _ids = const [];

  /// Which ring this is (1 at the dose time, up to [maxAlarmAttempts]); snoozing is not offered on the last.
  int _attempt = 1;
  Timer? _poll;
  Timer? _sync;
  bool _busy = false;
  bool _goingToQuestion = false;
  final _pages = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _loadIds();
    // A new alarm can join while this screen is open; pick it up without the elder doing anything.
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _loadIds());
    // A caregiver may mark the dose for the elder (plan §9): when the phone is online it learns this
    // from the server and stops. Offline it simply keeps ringing until the elder answers.
    _sync = Timer.periodic(const Duration(seconds: 20), (_) => _checkMarkedByCaregiver());
  }

  Future<void> _checkMarkedByCaregiver() async {
    if (_busy || _ids.isEmpty) return;
    try {
      await ref.read(elderScheduleProvider.notifier).refresh();
    } catch (_) {
      return;
    }
    final s = ref.read(elderScheduleProvider).value;
    if (!mounted || _busy || s == null) return;
    final minutes = _ids.map(doseMinuteOf).whereType<DateTime>().toSet();
    final answered =
        minutes.isNotEmpty &&
        minutes.every((m) {
          final meds = s.medsAt(m);
          final ex = s.exercisesAt(m);
          return (meds.isNotEmpty || ex.isNotEmpty) &&
              meds.every((x) => s.logs.containsKey(doseKey(x.id, m))) &&
              ex.every((e) => s.exercisesDone.contains(exerciseKey(e.id, m)));
        });
    if (!answered) {
      await _stopIfAlreadyAnswered();
      return;
    }
    setState(() => _busy = true);
    await AlarmChannel.stopRinging();
    await AlarmChannel.clearLockScreenFlags();
    await AlarmChannel.speak('Con đã ghi nhận ${s.callName} uống thuốc rồi ạ.');
    if (mounted) context.go('/');
  }

  Future<void> _loadIds() async {
    final ids = await AlarmChannel.ringingIds();
    final attempt = await AlarmChannel.ringingAttempt();
    if (!mounted || _busy) return;
    if (ids.isEmpty && _ids.isNotEmpty) {
      // Stopped elsewhere: a caregiver marked it, or nobody answered for 2 minutes and the phone went quiet.
      await AlarmChannel.clearLockScreenFlags();
      if (mounted) context.go('/');
      return;
    }
    if (ids.join(',') != _ids.join(',') || attempt != _attempt) {
      setState(() {
        _ids = ids;
        _attempt = attempt;
      });
    }
    _stopIfAlreadyAnswered();
  }

  /// A repeat ring for doses answered meanwhile, or for medications/exercises deleted or rescheduled: stop cleanly.
  Future<void> _stopIfAlreadyAnswered() async {
    final s = ref.read(elderScheduleProvider).value;
    if (s == null || !s.isLoaded || _ids.isEmpty || _busy) return;
    if (_ids.any((id) => doseMinuteOf(id) == null)) return; // an id without a dose minute: keep ringing to be safe
    if (_due(s).isNotEmpty || _exercisesDue(s).isNotEmpty) return;
    final minutes = _ids.map(doseMinuteOf).whereType<DateTime>().toSet();
    setState(() => _busy = true);
    await AlarmChannel.stopRinging();
    await AlarmChannel.clearLockScreenFlags();
    await AlarmChannel.answered([for (final m in minutes) alarmIdForMinute(m)]);
    if (mounted) context.go('/');
  }

  @override
  void dispose() {
    _poll?.cancel();
    _sync?.cancel();
    _pages.dispose();
    if (!_goingToQuestion) {
      AlarmChannel.clearLockScreenFlags();
    }
    super.dispose();
  }

  /// Exercises at the ringing minutes that the elder has not gone to yet (Phase 7).
  List<(DateTime, ElderExercise)> _exercisesDue(ElderSchedule? s) {
    if (s == null) return const [];
    final minutes = _ids.map(doseMinuteOf).whereType<DateTime>().toSet().toList()..sort();
    return [
      for (final m in minutes)
        for (final e in s.exercisesAt(m))
          if (!s.exercisesDone.contains(exerciseKey(e.id, m))) (m, e),
    ];
  }

  /// "TÔI ĐI TẬP ĐÂY" for an exercise-only alarm: record, stop, wish them well.
  Future<void> _goExercise({bool byVoice = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final s = ref.read(elderScheduleProvider).value;
    final due = _exercisesDue(s);
    await AlarmChannel.stopRinging();
    await AlarmChannel.clearLockScreenFlags();
    final outbox = ref.read(outboxProvider);
    for (final (minute, e) in due) {
      await outbox.reportExercise(exerciseId: e.id, day: minute, byVoice: byVoice);
    }
    await AlarmChannel.answered([
      for (final m in _ids.map(doseMinuteOf).whereType<DateTime>().toSet()) alarmIdForMinute(m),
    ]);
    await ref.read(elderScheduleProvider.notifier).reloadLocal();
    final who = s?.callName ?? '';
    await AlarmChannel.speak('Chúc ${who.isEmpty ? '' : '$who '}tập vui ạ.');
    if (mounted) context.go('/');
  }

  /// Exercise card button when medicines ring at the same minute: records it without stopping the alarm.
  Future<void> _markExercise(DateTime minute, ElderExercise e) async {
    await ref.read(outboxProvider).reportExercise(exerciseId: e.id, day: minute);
    await ref.read(elderScheduleProvider.notifier).reloadLocal();
  }

  /// Doses still to answer, grouped by their minute (two alarms can be ringing together).
  Map<DateTime, List<ElderMed>> _due(ElderSchedule? s) {
    final out = <DateTime, List<ElderMed>>{};
    if (s == null) return out;
    final minutes = _ids.map(doseMinuteOf).whereType<DateTime>().toSet().toList()..sort();
    for (final minute in minutes) {
      final meds = [
        for (final m in s.medsAt(minute))
          if (!s.logs.containsKey(doseKey(m.id, minute))) m,
      ];
      if (meds.isNotEmpty) out[minute] = meds;
    }
    return out;
  }

  Future<void> _answer({required bool taken, bool byVoice = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final due = _due(ref.read(elderScheduleProvider).value);
    // Stop ringing only; keep lock-screen & screen-on flags alive while handing off to /alarm/question.
    await AlarmChannel.stopRinging();
    await AlarmChannel.answered([for (final m in _ids.map(doseMinuteOf).whereType<DateTime>().toSet()) alarmIdForMinute(m)]);
    final outbox = ref.read(outboxProvider);
    final eventIds = <String>[
      for (final e in due.entries)
        await outbox.startDoseReport(
          minute: e.key,
          medicationIds: e.value.map((m) => m.id).toList(),
          taken: taken,
          byVoice: byVoice,
        ),
    ];
    await ref.read(elderScheduleProvider.notifier).reloadLocal();
    if (!mounted) return;
    if (eventIds.isEmpty) {
      await AlarmChannel.clearLockScreenFlags();
      if (mounted) context.go('/');
    } else {
      _goingToQuestion = true;
      context.go('/alarm/question', extra: QuestionArgs(eventIds, taken: taken));
    }
  }

  Future<void> _snooze() async {
    if (_busy || _attempt >= maxAlarmAttempts) return;
    setState(() => _busy = true);
    final s = ref.read(elderScheduleProvider).value;
    final ids = _ids;
    await AlarmChannel.stopRinging();
    await AlarmChannel.clearLockScreenFlags();
    final at = DateTime.now().add(const Duration(minutes: 10));
    for (final id in ids.isEmpty ? [-1] : ids) {
      final minute = id < 0 ? null : doseMinuteOf(id);
      final meds = (s == null || minute == null) ? const <ElderMed>[] : s.medsAt(minute);
      final exercises = (s == null || minute == null) ? const <ElderExercise>[] : s.exercisesAt(minute);
      final onlyExercise = meds.isEmpty && exercises.isNotEmpty;
      await AlarmChannel.schedule(
        id: id >= scheduleIdBase ? id - followUpOffset : (id >= 0 ? id : DateTime.now().millisecondsSinceEpoch ~/ 1000 % 1000000),
        at: at,
        title: onlyExercise ? 'Nhắc lại: tập thể dục' : 'Nhắc lại: ${titleFor(meds)}',
        speech: onlyExercise
            ? exerciseSpeechFor(s?.callName ?? '', exercises)
            : speechFor(s?.callName ?? '', meds) +
                (exercises.isEmpty ? '' : exerciseSpeechFor(s?.callName ?? '', exercises, afterMeds: true)),
        attempt: _attempt + 1,
      );
    }
    if (mounted) context.go('/');
  }

  void _onVoice(String words) {
    final onlyExercise =
        _due(ref.read(elderScheduleProvider).value).isEmpty && _exercisesDue(ref.read(elderScheduleProvider).value).isNotEmpty;
    switch (classifyConfirm(words)) {
      case ConfirmIntent.taken when onlyExercise:
        _goExercise(byVoice: true);
      case ConfirmIntent.notTaken when onlyExercise:
        // Not a medicine: nothing to record; keep reminding until "đi tập" or a snooze.
        break;
      case ConfirmIntent.taken:
        _answer(taken: true, byVoice: true);
      case ConfirmIntent.notTaken:
        _answer(taken: false, byVoice: true);
      case ConfirmIntent.snooze when _attempt < maxAlarmAttempts:
        _snooze();
      case ConfirmIntent.snooze:
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Đây là lần nhắc cuối. Hãy bấm Đã uống hoặc Chưa uống được.')));
      case ConfirmIntent.unknown:
        // Not sure what was said: record nothing, keep reminding (plan §9).
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chưa nghe rõ. Hãy bấm nút trên màn hình.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(elderScheduleProvider, (_, _) => _stopIfAlreadyAnswered());
    final schedule = ref.watch(elderScheduleProvider).value;
    final due = _due(schedule);
    final medCards = [
      for (final e in due.entries)
        for (final m in e.value) (e.key, m),
    ];
    final exercises = _exercisesDue(schedule);
    final onlyExercise = medCards.isEmpty && exercises.isNotEmpty;
    final cards = <Widget>[
      for (final c in medCards) _MedCard(minute: c.$1, med: c.$2),
      for (final (minute, e) in exercises)
        _ExerciseCard(minute: minute, exercise: e, onGo: onlyExercise || _busy ? null : () => _markExercise(minute, e)),
    ];
    final name = schedule?.callName ?? '';
    final lastRing = _attempt >= maxAlarmAttempts;
    if (cards.isNotEmpty && _page > cards.length - 1) _page = cards.length - 1;
    return Theme(
      data: AppTheme.build(UiDensity.elder),
      child: Builder(
        builder: (context) {
          final text = Theme.of(context).textTheme;
          const primaryFill = Color(0xFF22C58B);
          const primaryInk = Color(0xFF05281C);
          final secondaryStyle = OutlinedButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.12),
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white.withValues(alpha: 0.45),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.22), width: 1.25),
            minimumSize: const Size(0, 72),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            textStyle: text.titleMedium?.copyWith(fontSize: 19.5, fontWeight: FontWeight.w600, height: 1.2),
          );
          final pagerButtonStyle = IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.14),
            foregroundColor: Colors.white,
            disabledBackgroundColor: Colors.white.withValues(alpha: 0.06),
            disabledForegroundColor: Colors.white.withValues(alpha: 0.3),
            fixedSize: const Size(52, 52),
          );
          return PopScope(
            canPop: false, // Back does not end the alarm; only an answer or a snooze does.
            child: Scaffold(
              backgroundColor: const Color(0xFF072B29),
              body: DecoratedBox(
                decoration: const BoxDecoration(gradient: AppColors.alarmSanctuary),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const IgnorePointer(
                      child: CustomPaint(
                        painter: BotanicalArcsPainter(
                          centerAlignment: Alignment(0, -0.15),
                          color: Color(0x28A7F3D0),
                          fillInner: true,
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.volume_up_rounded, color: Color(0xFFA7F3D0), size: 22),
                                      const SizedBox(width: AppSpacing.sm),
                                      Text(
                                        _attempt > 1 ? 'Nhắc lại lần $_attempt' : 'Đang đọc to...',
                                        style: text.bodyLarge?.copyWith(
                                          color: Colors.white.withValues(alpha: 0.94),
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          height: 1.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm + 4),
                                Semantics(
                                  header: true,
                                  child: Text(
                                    '${name.isEmpty ? '' : '$name ơi, '}${onlyExercise ? 'đến giờ tập thể dục' : 'đến giờ uống thuốc'}',
                                    textAlign: TextAlign.center,
                                    style: text.headlineSmall?.copyWith(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
                            child: Column(
                              children: [
                                Expanded(
                                  child: cards.isEmpty
                                      ? Center(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xl),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(alpha: 0.97),
                                              borderRadius: BorderRadius.circular(30),
                                            ),
                                            child: Text(
                                              'Uống thuốc theo lịch con dặn.',
                                              textAlign: TextAlign.center,
                                              style: text.titleMedium?.copyWith(
                                                color: const Color(0xFF171513),
                                                fontSize: 22,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        )
                                      : PageView(
                                          controller: _pages,
                                          onPageChanged: (i) => setState(() => _page = i),
                                          children: cards,
                                        ),
                                ),
                                if (cards.length > 1)
                                  Padding(
                                    padding: const EdgeInsets.only(top: AppSpacing.sm + 2),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        IconButton(
                                          tooltip: 'Thuốc trước',
                                          style: pagerButtonStyle,
                                          iconSize: 32,
                                          onPressed: _page == 0
                                              ? null
                                              : () => _pages.previousPage(
                                                  duration: const Duration(milliseconds: 250),
                                                  curve: Curves.easeOut,
                                                ),
                                          icon: const Icon(Icons.chevron_left_rounded),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                                          child: Text(
                                            '${_page + 1} trong ${cards.length}',
                                            style: text.bodyLarge?.copyWith(
                                              color: Colors.white.withValues(alpha: 0.92),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Thuốc tiếp theo',
                                          style: pagerButtonStyle,
                                          iconSize: 32,
                                          onPressed: _page >= cards.length - 1
                                              ? null
                                              : () => _pages.nextPage(
                                                  duration: const Duration(milliseconds: 250),
                                                  curve: Curves.easeOut,
                                                ),
                                          icon: const Icon(Icons.chevron_right_rounded),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (onlyExercise) ...[
                                  FilledButton.icon(
                                    key: const Key('goExercise'),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: primaryFill,
                                      foregroundColor: primaryInk,
                                      minimumSize: const Size.fromHeight(92),
                                      textStyle: text.headlineSmall?.copyWith(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        color: primaryInk,
                                      ),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                                    ),
                                    onPressed: _busy ? null : _goExercise,
                                    icon: const Icon(Icons.directions_walk_rounded, size: 36),
                                    label: const Text('TÔI ĐI TẬP ĐÂY'),
                                  ),
                                  if (!lastRing) ...[
                                    const SizedBox(height: AppSpacing.sm + 2),
                                    OutlinedButton(
                                      key: const Key('snooze'),
                                      style: secondaryStyle,
                                      onPressed: _busy ? null : _snooze,
                                      child: const Text('Nhắc lại sau 10 phút', textAlign: TextAlign.center),
                                    ),
                                  ],
                                ] else ...[
                                  FilledButton.icon(
                                    key: const Key('confirmTaken'),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: primaryFill,
                                      foregroundColor: primaryInk,
                                      minimumSize: const Size.fromHeight(92),
                                      textStyle: text.headlineSmall?.copyWith(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        color: primaryInk,
                                      ),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                                    ),
                                    onPressed: _busy ? null : () => _answer(taken: true),
                                    icon: const Icon(Icons.check_rounded, size: 36),
                                    label: Text(cards.length > 1 ? 'ĐÃ UỐNG HẾT' : 'ĐÃ UỐNG RỒI'),
                                  ),
                                  const SizedBox(height: AppSpacing.sm + 2),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          key: const Key('notTaken'),
                                          style: secondaryStyle,
                                          onPressed: _busy ? null : () => _answer(taken: false),
                                          child: const Text('Chưa uống được', textAlign: TextAlign.center),
                                        ),
                                      ),
                                      if (!lastRing) ...[
                                        const SizedBox(width: AppSpacing.sm + 2),
                                        Expanded(
                                          child: OutlinedButton(
                                            key: const Key('snooze'),
                                            style: secondaryStyle,
                                            onPressed: _busy ? null : _snooze,
                                            child: const Text('Nhắc lại sau 10 phút', textAlign: TextAlign.center),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                                if (lastRing)
                                  Padding(
                                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                                    child: Text(
                                      'Đây là lần nhắc cuối. Chưa trả lời thì các con sẽ được báo.',
                                      textAlign: TextAlign.center,
                                      style: text.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                                    ),
                                  ),
                                const SizedBox(height: AppSpacing.sm + 2),
                                Center(
                                  child: VoiceButton(onHeard: _onVoice, foreground: const Color(0xFFA7F3D0)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
