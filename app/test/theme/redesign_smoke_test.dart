import 'package:app/core/theme/app_surfaces.dart';
import 'package:app/core/theme/app_theme.dart';
import 'package:app/core/theme/tokens.dart';
import 'package:app/features/auth/elder_pair_screen.dart';
import 'package:app/features/auth/login_screen.dart';
import 'package:app/features/auth/welcome_screen.dart';
import 'package:app/features/caregiver/today_api.dart';
import 'package:app/features/caregiver/today_tab.dart';
import 'package:app/features/elder/alarm_screen.dart';
import 'package:app/features/elder/issue_question_screen.dart';
import 'package:app/features/groups/groups_api.dart';
import 'package:app/reminder/elder_schedule.dart';
import 'package:app/reminder/schedule_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Samsung Galaxy A05 logical viewport: 720×1600 @ 2.0x DPR = 360×800dp.
const _galaxyA05 = Size(360, 800);

void main() {
  tearDown(() {
    AppColors.dark = false;
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'Dark' : 'Light';

    testWidgets('WelcomeScreen & FloatingGlassDock lay out cleanly on Galaxy A05 ($mode)', (tester) async {
      AppColors.dark = dark;
      tester.view.physicalSize = _galaxyA05;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var tab = 0;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.build(UiDensity.caregiver),
            home: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                body: Stack(
                  children: [
                    const WelcomeScreen(),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: FloatingGlassDock(
                        selectedIndex: tab,
                        onSelected: (i) => setState(() => tab = i),
                        items: const [
                          DockItem(label: 'Hôm nay', icon: Icons.calendar_today_rounded, badge: 2),
                          DockItem(label: 'Thuốc', icon: Icons.medication_outlined),
                          DockItem(label: 'Gia đình', icon: Icons.people_outline_rounded),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('An Tâm'), findsOneWidget);
      expect(find.text('Tôi là bố / mẹ'), findsOneWidget);
      expect(find.text('Tôi là người con'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.medication_outlined));
      await tester.pumpAndSettle();
      expect(tab, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LoginScreen & DayDetails lay out with zero overflow on Galaxy A05 ($mode)', (tester) async {
      AppColors.dark = dark;
      tester.view.physicalSize = _galaxyA05;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(theme: AppTheme.build(UiDensity.caregiver), home: const LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final view = DayView.fromJson({
        'date': '2026-11-30',
        'callName': 'Bố',
        'phone': '0900000000',
        'slots': [
          {'scheduledTime': '08:00', 'medicationId': 1, 'name': 'Metformin 500mg', 'dosage': '1 viên', 'status': 'MISSED', 'canMark': true, 'canUndo': false},
          {'scheduledTime': '20:00', 'medicationId': 2, 'name': 'Atorvastatin 20mg', 'status': 'TAKEN', 'doseLogId': 9, 'canMark': false, 'canUndo': true},
        ],
        'counts': {'total': 2, 'taken': 1, 'notTaken': 0, 'missed': 1, 'due': 0, 'upcoming': 0},
        'missedLast7Days': 1,
        'openAlerts': 1,
        'exercises': [
          {'title': 'Đi bộ công viên', 'time': '16:30', 'durationMin': 20, 'status': 'UPCOMING'},
        ],
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.build(UiDensity.caregiver),
            home: Scaffold(
              body: AmbientScaffoldBg(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [DayDetails(view: view, onMark: (_, _) {}, onUndo: (_) {})],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Đánh dấu'), findsOneWidget);
      expect(find.text('Hoàn tác'), findsOneWidget);
      expect(find.text('Gọi'), findsOneWidget);
    });

    testWidgets('ElderPairScreen & IssueQuestionScreen lay out with zero overflow on Galaxy A05 ($mode)', (tester) async {
      AppColors.dark = dark;
      tester.view.physicalSize = _galaxyA05;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(theme: AppTheme.build(UiDensity.elder), home: const ElderPairScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      for (final taken in [true, false]) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('issue-$taken'),
            overrides: [
              meProvider.overrideWith((_) async => const Me(1, 'ELDER', 'Bố', [])),
              elderScheduleProvider.overrideWith(() => _FakeElderScheduleNotifier()),
            ],
            child: MaterialApp(
              theme: AppTheme.build(UiDensity.elder),
              home: IssueQuestionScreen(args: QuestionArgs(const ['evt-1'], taken: taken)),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        if (taken) {
          expect(find.byKey(const Key('noProblem')), findsOneWidget);
        }
        expect(find.text('Thuốc trông lạ'), findsOneWidget);
        expect(find.text('Tôi thấy mệt'), findsOneWidget);
      }

      // Unmount so IssueQuestionScreen timers are cancelled cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}

class _FakeElderScheduleNotifier extends ElderScheduleNotifier {
  @override
  Future<ElderSchedule> build() async => const ElderSchedule(callName: 'Bố', version: 1, meds: []);
}
