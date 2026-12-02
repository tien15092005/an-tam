// Renders the real app screens with sample data to PNGs (tool/shots/), for looking at the UI
// without a phone. Not part of the test suite: run it with
//   flutter test tool/screens_test.dart --update-goldens
import 'dart:io';

import 'package:app/core/config/server_config.dart';
import 'package:app/core/theme/app_theme.dart';
import 'package:app/core/theme/tokens.dart';
import 'package:app/features/auth/elder_pair_screen.dart';
import 'package:app/features/auth/login_screen.dart';
import 'package:app/features/auth/welcome_screen.dart';
import 'package:app/features/care/care_api.dart';
import 'package:app/features/caregiver/caregiver_shell.dart';
import 'package:app/features/caregiver/today_api.dart';
import 'package:app/features/elder/alarm_screen.dart';
import 'package:app/features/elder/elder_home_screen.dart';
import 'package:app/features/elder/issue_question_screen.dart';
import 'package:app/features/elder/readiness_screen.dart';
import 'package:app/features/groups/groups_api.dart';
import 'package:app/features/medications/medications_api.dart';
import 'package:app/domain/schedule_expander.dart';
import 'package:app/reminder/alarm_channel.dart';
import 'package:app/reminder/elder_schedule.dart';
import 'package:app/reminder/schedule_sync.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime.now();
final _today = DateTime(_now.year, _now.month, _now.day);
final _dueMinute = DateTime(_now.year, _now.month, _now.day, _now.hour, _now.minute);
String _hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

Future<void> _loadFonts() async {
  final bvp = FontLoader('BeVietnamPro');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    bvp.addFont(rootBundle.load('assets/fonts/BeVietnamPro-$w.ttf'));
  }
  await bvp.load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? 'C:/dev/flutter';
  final icons = FontLoader('MaterialIcons')
    ..addFont(File('$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf')
        .readAsBytes()
        .then((b) => ByteData.view(b.buffer)));
  await icons.load();
}

const _group = GroupDetail(1, 'Nhà mình', GroupRole.owner, [
  GroupMember(userId: 1, displayName: 'Trần Quang Tiến', role: GroupRole.owner, phone: '0900000001'),
  GroupMember(userId: 2, displayName: 'Trần Thị Lan', role: GroupRole.member, phone: '0900000002'),
  GroupMember(userId: 10, displayName: 'Bà Hoa', role: GroupRole.elder, phone: '0900000010', birthYear: 1950),
]);

const _me = Me(1, 'CAREGIVER', 'Trần Quang Tiến', [GroupSummary(1, 'Nhà mình', GroupRole.owner)]);

DayView _dayView() {
  String at(int minutes) => _hm(_dueMinute.add(Duration(minutes: minutes)));
  final t1 = at(-180), t2 = at(-75), t3 = at(120), t4 = at(240);
  return DayView.fromJson({
    'date': ymd(_today),
    'callName': 'Mẹ',
    'phone': '0900000010',
    'slots': [
      {'scheduledTime': t1, 'medicationId': 1, 'name': 'Amlodipin 5mg', 'dosage': '1 viên', 'status': 'TAKEN', 'doseLogId': 3, 'canMark': false, 'canUndo': true},
      {'scheduledTime': t1, 'medicationId': 2, 'name': 'Metformin 500mg', 'dosage': '1 viên', 'status': 'TAKEN', 'doseLogId': 4, 'canMark': false, 'canUndo': true},
      {'scheduledTime': t2, 'medicationId': 3, 'name': 'Vitamin D3', 'dosage': '1 viên', 'status': 'MISSED', 'canMark': true, 'canUndo': false},
      {'scheduledTime': t3, 'medicationId': 2, 'name': 'Metformin 500mg', 'dosage': '1 viên', 'status': 'UPCOMING', 'canMark': false, 'canUndo': false},
      {'scheduledTime': t4, 'medicationId': 4, 'name': 'Atorvastatin 20mg', 'dosage': '1 viên', 'status': 'UPCOMING', 'canMark': false, 'canUndo': false},
    ],
    'counts': {'total': 5, 'taken': 2, 'notTaken': 0, 'missed': 1, 'due': 0, 'upcoming': 2},
    'missedLast7Days': 1,
    'openAlerts': 0,
    'exercises': [
      {'title': 'Đi bộ công viên', 'time': at(180), 'durationMin': 20, 'status': 'UPCOMING'},
    ],
  });
}

List<Medication> _meds() {
  Medication m(int id, String name, String strength, List<String> times, {String? shape, String? color}) => Medication(
        id: id,
        seriesId: 's$id',
        elderUserId: 10,
        name: name,
        strength: strength,
        dosage: '1 viên',
        shape: shape,
        color: color,
        times: times,
        daysOfWeek: const [1, 2, 3, 4, 5, 6, 7],
        startDate: _today.subtract(const Duration(days: 20)),
        createdAt: _today.subtract(const Duration(days: 20)),
      );
  return [
    m(1, 'Amlodipin', '5mg', ['07:00'], shape: 'tròn', color: 'trắng'),
    m(2, 'Metformin', '500mg', ['07:00', '19:00'], shape: 'dài', color: 'trắng'),
    m(3, 'Vitamin D3', '1000 IU', ['12:00'], shape: 'nang mềm', color: 'vàng'),
    m(4, 'Atorvastatin', '20mg', ['21:00'], shape: 'bầu dục', color: 'hồng'),
  ];
}

ElderSchedule _elderSchedule() {
  ElderMed m(int id, String name, String strength, String desc, List<TimeOfDose> times) => ElderMed(
        id: id,
        name: name,
        strength: strength,
        dosage: '1 viên',
        description: desc,
        times: times,
        daysMask: 127,
        startDate: _today.subtract(const Duration(days: 20)),
        createdAt: _today.subtract(const Duration(days: 20)),
      );
  final earlier = _dueMinute.subtract(const Duration(hours: 3));
  final later = _dueMinute.add(const Duration(hours: 4));
  return ElderSchedule(
    callName: 'Mẹ',
    version: 1,
    lastSynced: _now,
    meds: [
      m(1, 'Amlodipin', '5mg', 'viên tròn màu trắng', [TimeOfDose(earlier.hour, earlier.minute)]),
      m(2, 'Metformin', '500mg', 'viên dài màu trắng', [TimeOfDose(_dueMinute.hour, _dueMinute.minute)]),
      m(3, 'Vitamin D3', '1000 IU', 'viên nang mềm màu vàng', [TimeOfDose(_dueMinute.hour, _dueMinute.minute)]),
      m(4, 'Atorvastatin', '20mg', 'viên bầu dục màu hồng', [TimeOfDose(later.hour, later.minute)]),
    ],
    logs: {doseKey(1, earlier): 'TAKEN'},
  );
}

class _FakeSchedule extends ElderScheduleNotifier {
  @override
  Future<ElderSchedule> build() async => _elderSchedule();
  @override
  Future<void> refresh() async {}
  @override
  Future<void> reloadLocal() async {}
}

Future<void> _shot(WidgetTester tester, String name, Widget home,
    {required bool dark, UiDensity density = UiDensity.caregiver, List<Override> overrides = const []}) async {
  AppColors.dark = dark;
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        meProvider.overrideWith((_) async => _me),
        accountEventsProvider.overrideWith((_) async => const []),
        readinessProvider.overrideWith((_) async => AlarmReadiness.fromMap(const {
              'notifications': true,
              'exactAlarms': true,
              'fullScreen': true,
              'batteryUnrestricted': true,
              'vietnameseVoice': true,
              'microphone': true,
            })),
        ...overrides,
      ],
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.build(density), home: home),
    ),
  );
  // flutter_test swaps elevation shadows for solid black outlines by default; draw real ones for the shot.
  debugDisableShadows = false;
  try {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name-${dark ? 'dark' : 'light'}.png'));
  } finally {
    debugDisableShadows = true;
  }
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // ignore: invalid_use_of_visible_for_testing_member (tool/ is not test/, but this only runs under flutter test)
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('vn.antam/alarm'),
      (call) async => switch (call.method) {
        'ringingIds' => [alarmIdForMinute(_dueMinute)],
        'ringingId' => alarmIdForMinute(_dueMinute),
        'ringingAttempt' => 1,
        _ => null,
      },
    );
    await _loadFonts();
  });

  final caregiver = [
    groupDetailProvider.overrideWith((_, _) async => _group),
    openAlertsProvider.overrideWith((_, _) async => const <AlertItem>[]),
    dayViewProvider.overrideWith((_, _) async => _dayView()),
    medicationsProvider.overrideWith((_, _) async => _meds()),
  ];
  final elder = [elderScheduleProvider.overrideWith(_FakeSchedule.new)];

  for (final dark in [false, true]) {
    testWidgets('screens ${dark ? 'dark' : 'light'}', (tester) async {
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await _shot(tester, '01-welcome', const WelcomeScreen(), dark: dark);
      await _shot(tester, '02-login', const LoginScreen(), dark: dark);
      await _shot(tester, '03-con-hom-nay', const CaregiverShell(groupId: 1), dark: dark, overrides: caregiver);
      await _shot(tester, '04-con-thuoc', const CaregiverShell(groupId: 1, initialTab: 1), dark: dark, overrides: caregiver);
      await _shot(tester, '05-con-gia-dinh', const CaregiverShell(groupId: 1, initialTab: 2), dark: dark, overrides: caregiver);
      await _shot(tester, '06-me-ghep-may', const ElderPairScreen(), dark: dark, density: UiDensity.elder);
      await _shot(
        tester,
        '07-me-trang-chu',
        const ElderHomeScreen(me: Me(10, 'ELDER', 'Bà Hoa', [GroupSummary(1, 'Nhà mình', GroupRole.elder)])),
        dark: dark,
        density: UiDensity.elder,
        overrides: elder,
      );
      await _shot(tester, '08-me-bao-thuc', const AlarmScreen(), dark: dark, density: UiDensity.elder, overrides: elder);
      await _shot(
        tester,
        '09-me-hoi-lai',
        IssueQuestionScreen(args: QuestionArgs(const ['evt-1'], taken: true)),
        dark: dark,
        density: UiDensity.elder,
        overrides: elder,
      );
    });
  }
}
