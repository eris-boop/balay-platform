import 'package:flutter_test/flutter_test.dart';
import 'package:kikoday/data/bot_engine.dart';
import 'package:kikoday/main.dart';
import 'package:kikoday/models/app_models.dart';
import 'package:kikoday/services/app_updater.dart';
import 'package:kikoday/services/call_service.dart';
import 'package:kikoday/services/run_service.dart';
import 'package:kikoday/services/rust_core.dart';
import 'package:kikoday/state/app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('BotEngine parses @balay commands cleanly', () {
    final coach = CoachProfile.byId(CoachId.kiko);
    final mealReply = BotEngine.processLocal(
      rawInput: '@balay aku sudah makan nasi goreng',
      coach: coach,
      isGroup: false,
      userName: 'Rendy',
      mealCountToday: 1,
      mealTarget: 3,
      totalCaloriesToday: 400,
      waterGlasses: 4,
      waterTarget: 8,
      notes: const [],
      mealSchedule: const [],
      runs: const [],
    );
    expect(mealReply.mealToLog, isNotNull);
    expect(mealReply.card?.kind, MessageCardKind.mealLogged);
  });

  testWidgets(
    'Balay shows clean online-only Login without local mode or AI vendor jargon',
    (tester) async {
      final store = AppStore();
      await store.load();

      await tester.pumpWidget(BalayApp(storeOverride: store, skipSplash: true));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('balay'), findsOneWidget);
      expect(find.text('Halo lagi!'), findsOneWidget);
      // Must NEVER show local demo mode or Lucif AI branding on Login!
      expect(find.textContaining('Lucif'), findsNothing);
      expect(find.textContaining('Lokal'), findsNothing);
      expect(find.textContaining('tanpa login'), findsNothing);
    },
  );

  test(
    'CalendarEvent recurring day rules and MealLog macros work properly',
    () {
      // 2026-12-21 is a Monday (weekday == 1)
      const monFri = CalendarEvent(
        id: 'e1',
        title: 'Baca buku',
        eventDate: '2026-12-21',
        repeatDays: '1,2,3,4,5',
        completedDates: ['2026-12-21'],
      );
      expect(monFri.isRecurring, isTrue);
      expect(monFri.repeatLabel, 'Sen–Jum');
      expect(monFri.occursOnDate('2026-12-21'), isTrue); // Monday
      expect(monFri.occursOnDate('2026-12-25'), isTrue); // Friday
      expect(monFri.occursOnDate('2026-12-26'), isFalse); // Saturday
      expect(monFri.occursOnDate('2026-12-20'), isFalse); // Before start date
      expect(monFri.isCompletedOn('2026-12-21'), isTrue);
      expect(monFri.isCompletedOn('2026-12-22'), isFalse);

      const onlyMon = CalendarEvent(
        id: 'e2',
        title: 'Rapat',
        eventDate: '2026-12-21',
        repeatDays: '1',
      );
      expect(onlyMon.repeatLabel, 'Sen');

      final meal = MealLog(
        id: 'm1',
        type: MealType.siang,
        name: 'Nasi ayam + es teh',
        calories: 680,
        carbsG: 78,
        proteinG: 32,
        fatG: 20,
        fiberG: 4,
        aiTip: 'Kurangi gula di es teh ya!',
        loggedAt: DateTime(2026, 12, 19, 12, 30),
      );
      final round = MealLog.fromJson(meal.toJson());
      expect(round.calories, 680);
      expect(round.carbsG, 78);
      expect(round.proteinG, 32);
      expect(round.aiTip, contains('gula'));
    },
  );

  test('Sugar teaspoons, HabitItem and AppVersionInfo parse cleanly', () {
    final sweetDrink = MealLog(
      id: 'm2',
      type: MealType.camilan,
      name: 'Boba brown sugar',
      calories: 320,
      sugarG: 32,
      sodiumMg: 110,
      healthScore: 3,
      glycemicLevel: 'tinggi',
      loggedAt: DateTime(2026, 12, 19, 15, 0),
    );
    expect(sweetDrink.sugarTeaspoons, closeTo(7.6, 0.1));
    final rt = MealLog.fromJson(sweetDrink.toJson());
    expect(rt.sugarG, 32);
    expect(rt.sodiumMg, 110);
    expect(rt.glycemicLevel, 'tinggi');

    const h = HabitItem(
      id: 'h1',
      title: 'Tanpa minuman manis',
      iconKey: 'sugar',
      streak: 4,
      doneToday: true,
    );
    expect(h.streak, 4);
    expect(h.doneToday, isTrue);

    final v = AppVersionInfo.fromJson({
      'version': '6.1.0',
      'build': 7,
      'apkUrl': 'https://example.com/Balay-latest.apk',
      'apkSizeMb': 51.8,
      'changelog': ['Fitur baru'],
    });
    expect(v.version, '6.1.0');
    expect(v.build, 7);
    expect(v.changelog, contains('Fitur baru'));

    final callUrl = CallService.buildCallUrl(
      token: 'abc',
      callId: 42,
      role: 'caller',
      peerName: 'Dina',
    );
    expect(callUrl, contains('callId=42'));
    expect(callUrl, contains('role=caller'));
    expect(callUrl, contains('name=Dina'));

    final runSnap = RunSnapshot.fromMap({
      'runId': 'r1',
      'title': 'Lari Sore',
      'targetKm': 5.0,
      'targetMinutes': 30,
      'elapsedSeconds': 600,
      'distanceKm': 1.67,
      'calories': 103,
      'paceSecPerKm': 359,
      'progress': 0.33,
      'running': true,
      'paused': false,
    });
    expect(runSnap.running, isTrue);
    expect(runSnap.paceFormatted, '5:59');
    expect(runSnap.distanceKm, 1.67);

    const att = ChatActionCard(
      kind: MessageCardKind.attachment,
      title: 'dokumen.pdf',
      subtitle: 'File PDF',
      attachmentUrl: 'https://humble-lavenderblush-eagle-95.hostingersite.com/uploads/abc.pdf',
      attachmentName: 'dokumen.pdf',
      attachmentSizeBytes: 2 * 1024 * 1024,
      attachmentKind: 'file',
    );
    final attRt = ChatActionCard.fromJson(att.toJson());
    expect(attRt.kind, MessageCardKind.attachment);
    expect(attRt.formattedSize, '2.0 MB');
  });

  test('RustCore engine math, GPS filter, route simplify, nutrition & bot work', () {
    expect(RustCore.apiLevel, 13);
    expect(RustCore.sugarTeaspoons(21), closeTo(5.0, 0.05));
    expect(RustCore.sugarTeaspoons(32), closeTo(7.6, 0.1));
    expect(RustCore.sugarStatus(10, targetG: 25), 'aman');
    expect(RustCore.sugarStatus(20, targetG: 25), 'waspada');
    expect(RustCore.sugarStatus(30, targetG: 25), 'berlebih');

    final dist = RustCore.haversineMeters(-6.2000, 106.8000, -6.1991, 106.8000);
    expect(dist, inInclusiveRange(95.0, 105.0));
    expect(RustCore.estimateCalories(5000, isWalk: false), 310);
    expect(RustCore.estimateCalories(5000, isWalk: true), 230);
    expect(RustCore.estimateSteps(1000, isWalk: false), 1120);
    expect(RustCore.estimateSteps(1000, isWalk: true), 1320);
    expect(RustCore.paceSecPerKm(300, 1000, 0), 300);

    // Walk mode anti-teleport rejects 9 m/s spike while run mode allows it
    final walkSpike = RustCore.gpsStepDeltaM(
      prevLat: -6.2000, prevLng: 106.8000, prevMs: 1000,
      lat: -6.1998, lng: 106.8000, curMs: 3000, accuracyM: 5.0, isWalk: true,
    );
    expect(walkSpike, -1.0);
    final runOk = RustCore.gpsStepDeltaM(
      prevLat: -6.2000, prevLng: 106.8000, prevMs: 1000,
      lat: -6.1998, lng: 106.8000, curMs: 3000, accuracyM: 5.0, isWalk: false,
    );
    expect(runOk, greaterThan(15.0));

    final line = <List<double>>[
      [-6.2000, 106.8000],
      [-6.2005, 106.8000],
      [-6.2010, 106.8000],
      [-6.2015, 106.8000],
      [-6.2015, 106.8010],
    ];
    expect(RustCore.simplifyRoute(line, epsilonM: 3.0).length, 3);

    final boba = RustCore.analyzeNutrition('Nasi goreng + boba brown sugar');
    expect(boba.sugarG, greaterThanOrEqualTo(30));
    expect(boba.glycemicLevel, 'tinggi');
    expect(boba.sugarWarning, isNotEmpty);

    expect(RustCore.mentionsBot('halo @balay rekap'), isTrue);
    expect(RustCore.parseBotAction('@balay rekap hari ini').action, 'summary');
    expect(RustCore.parseBotAction('@balay minum 2 gelas air').waterGlasses, 2);
  });
}
