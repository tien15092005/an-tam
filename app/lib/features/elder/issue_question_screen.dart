import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_surfaces.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../domain/voice_intent.dart';
import '../../reminder/alarm_channel.dart';
import '../../reminder/outbox.dart';
import '../../reminder/schedule_sync.dart';
import '../groups/groups_api.dart';
import 'alarm_screen.dart' show QuestionArgs;
import 'call_children.dart';
import 'voice_button.dart';

/// After ĐÃ UỐNG RỒI / KHÔNG UỐNG ĐƯỢC: "có gặp vấn đề gì không?" (plan §9). The question is read up
/// to 3 times in 2 minutes; no answer is recorded as NO_RESPONSE and a confirmed dose stays confirmed.
class IssueQuestionScreen extends ConsumerStatefulWidget {
  const IssueQuestionScreen({super.key, required this.args});

  final QuestionArgs args;

  @override
  ConsumerState<IssueQuestionScreen> createState() => _IssueQuestionScreenState();
}

class _IssueQuestionScreenState extends ConsumerState<IssueQuestionScreen> {
  final List<Timer> _timers = [];
  bool _answered = false;
  IssueKind? _issue;

  String get _question {
    final name = ref.read(elderScheduleProvider).value?.callName ?? '';
    final who = name.isEmpty ? '' : '$name ';
    return widget.args.taken
        ? '${who}có gặp vấn đề gì không ạ? Không có gì thì bấm nút màu xanh.'
        : '${who}không uống được vì sao ạ? Bấm vào lý do.';
  }

  @override
  void initState() {
    super.initState();
    for (final s in const [0, 40, 80]) {
      _timers.add(
        Timer(Duration(seconds: s), () {
          if (!_answered) AlarmChannel.speak(_question).catchError((_) {});
        }),
      );
    }
    _timers.add(Timer(Outbox.questionTimeout, () => _finish(null, noResponse: true)));
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    AlarmChannel.clearLockScreenFlags();
    super.dispose();
  }

  Future<void> _goHome() async {
    await AlarmChannel.clearLockScreenFlags();
    if (mounted) context.go('/');
  }

  Future<void> _finish(IssueKind? issue, {bool noResponse = false}) async {
    if (_answered) return;
    setState(() {
      _answered = true;
      _issue = issue;
    });
    for (final t in _timers) {
      t.cancel();
    }
    AlarmChannel.stopSpeaking().catchError((_) {});
    final outbox = ref.read(outboxProvider);
    for (final id in widget.args.eventIds) {
      await outbox.finishDoseReport(id, issue: issue, noResponse: noResponse);
    }
    if (noResponse) {
      await _goHome();
      return;
    }
    final thanks = issue == null ? 'Cảm ơn ạ.' : 'Đã báo cho các con rồi ạ.';
    AlarmChannel.speak(thanks).catchError((_) {});
    // Simple answers return home by themselves; for "unwell" or "other" the call buttons stay up.
    if (issue != IssueKind.unwell && issue != IssueKind.otherIssue) {
      _timers.add(Timer(const Duration(seconds: 6), _goHome));
    }
  }

  void _onVoice(String words) {
    final i = classifyIssue(words);
    final map = {
      IssueIntent.lost: IssueKind.lostMedicine,
      IssueIntent.outOf: IssueKind.outOfMedicine,
      IssueIntent.unsure: IssueKind.unsurePill,
      IssueIntent.unwell: IssueKind.unwell,
      IssueIntent.other: IssueKind.otherIssue,
    };
    if (i == IssueIntent.none && widget.args.taken) {
      _finish(null);
    } else if (map.containsKey(i)) {
      _finish(map[i]);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chưa nghe rõ. Hãy bấm vào câu trả lời.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final groupId = ref.watch(elderScheduleProvider).value?.groupId ?? ref.watch(meProvider).value?.groups.firstOrNull?.id;
    return Theme(
      data: AppTheme.build(UiDensity.elder),
      child: Builder(
        builder: (context) {
          final text = Theme.of(context).textTheme;
          return PopScope(
            canPop: false,
            child: Scaffold(
              body: AmbientScaffoldBg(
                child: SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: _answered ? _after(context, text, groupId) : _ask(context, text),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _ask(BuildContext context, TextTheme text) {
    final name = ref.read(elderScheduleProvider).value?.callName ?? '';
    final who = name.isEmpty ? '' : '${name.split(' ').first} ';
    final badgeColor = widget.args.taken ? AppColors.ok : AppColors.warn;
    final badgeBg = widget.args.taken ? AppColors.okSoft : AppColors.warnSoft;

    Widget tile(IssueKind kind, IconData icon, String label) {
      final danger = kind == IssueKind.unwell;
      final accent = danger ? AppColors.danger : AppColors.warn;
      return Semantics(
        button: true,
        label: label,
        child: SoftCard(
          radius: AppRadius.lg,
          color: danger ? AppColors.dangerSoft : AppColors.surface,
          borderColor: danger ? AppColors.danger.withValues(alpha: 0.35) : AppColors.hairline,
          borderWidth: danger ? 1.5 : 1.0,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 4, vertical: 12),
          onTap: () => _finish(kind),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: danger ? AppColors.danger.withValues(alpha: 0.14) : AppColors.warnSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 28, color: accent),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                label,
                textAlign: TextAlign.center,
                style: text.titleMedium?.copyWith(
                  fontSize: 20,
                  fontWeight: danger ? FontWeight.w700 : FontWeight.w600,
                  color: danger ? AppColors.danger : AppColors.ink,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return [
      Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: badgeColor.withValues(alpha: 0.28)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.args.taken ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                color: badgeColor,
                size: 22,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  widget.args.taken ? 'Đã ghi: đã uống' : 'Đã ghi: chưa uống được',
                  style: text.bodyLarge?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: badgeColor,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Semantics(
        header: true,
        child: Text(
          widget.args.taken ? '${who}có gặp vấn đề gì không ạ?' : 'Vì sao ${who}chưa uống được ạ?',
          style: text.headlineMedium?.copyWith(
            fontSize: 31,
            fontWeight: FontWeight.w700,
            height: 1.2,
            letterSpacing: -0.4,
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md + 4),
      if (widget.args.taken) ...[
        FilledButton(
          key: const Key('noProblem'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.ok,
            foregroundColor: AppColors.onAccent,
            minimumSize: const Size.fromHeight(92),
            textStyle: text.headlineSmall?.copyWith(fontSize: 28, fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          ),
          onPressed: () => _finish(null),
          child: const Text('Không có gì'),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: AppSpacing.sm + 4,
        crossAxisSpacing: AppSpacing.sm + 4,
        childAspectRatio: 0.95,
        children: [
          tile(IssueKind.lostMedicine, Icons.search_off_rounded, 'Mất thuốc'),
          tile(IssueKind.outOfMedicine, Icons.inventory_2_outlined, 'Hết thuốc'),
          tile(IssueKind.unsurePill, Icons.help_outline_rounded, 'Thuốc trông lạ'),
          tile(IssueKind.unwell, Icons.favorite_border_rounded, 'Tôi thấy mệt'),
        ],
      ),
      const SizedBox(height: AppSpacing.sm + 4),
      OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(68),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          side: BorderSide(color: AppColors.line, width: 1.25),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        onPressed: () => _finish(IssueKind.otherIssue),
        child: const Text('Vấn đề khác'),
      ),
      const SizedBox(height: AppSpacing.md),
      Center(
        child: VoiceButton(onHeard: _onVoice, foreground: AppColors.primary),
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        'Các con sẽ nhận được câu trả lời.',
        textAlign: TextAlign.center,
        style: text.bodyMedium?.copyWith(color: AppColors.muted),
      ),
    ];
  }

  List<Widget> _after(BuildContext context, TextTheme text, int? groupId) {
    final issue = _issue;
    final ok = issue == null;
    final accent = ok ? AppColors.ok : AppColors.primary;
    final soft = ok ? AppColors.okSoft : AppColors.primarySoft;
    return [
      const SizedBox(height: AppSpacing.md),
      Center(
        child: Container(
          width: 104,
          height: 104,
          decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
          child: Icon(
            ok ? Icons.check_circle_rounded : Icons.mark_email_read_rounded,
            size: 62,
            color: accent,
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Text(ok ? 'Cảm ơn ạ!' : 'Đã báo cho các con', style: text.headlineMedium, textAlign: TextAlign.center),
      const SizedBox(height: AppSpacing.lg),
      if (issue == IssueKind.unwell) UnwellHelp(groupId: groupId),
      if (issue == IssueKind.otherIssue) ...[
        Text('Gọi cho con để nói rõ hơn nhé.', style: text.bodyLarge, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.md),
        if (groupId != null) CallChildrenList(groupId: groupId),
      ],
      const SizedBox(height: AppSpacing.md),
      TextButton(
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(72)),
        onPressed: _goHome,
        child: const Text('Về trang chính'),
      ),
    ];
  }
}
