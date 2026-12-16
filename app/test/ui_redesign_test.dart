// Tests for the December 2026 UI update: five tabs, dark mode, Reading
// settings, Profile, and the new search / filter controls.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pill_reminder/app.dart';
import 'package:pill_reminder/core/notifications/notification_service.dart';
import 'package:pill_reminder/core/notifications/reminder_planner.dart';
import 'package:pill_reminder/core/settings/app_settings.dart';
import 'package:pill_reminder/core/theme/app_tokens.dart';
import 'package:pill_reminder/core/widgets/app_widgets.dart';
import 'package:pill_reminder/features/auth/data/demo_auth_repository.dart';
import 'package:pill_reminder/features/dashboard/data/demo_dashboard_repository.dart';
import 'package:pill_reminder/features/facilities/bloc/nearby_cubit.dart';
import 'package:pill_reminder/features/facilities/data/demo_facility_repository.dart';
import 'package:pill_reminder/features/facilities/data/location_service.dart';
import 'package:pill_reminder/features/facilities/data/facility_repository.dart';
import 'package:pill_reminder/features/facilities/domain/facility.dart';
import 'package:pill_reminder/features/medications/data/demo_medication_repository.dart';
import 'package:pill_reminder/features/profile/bloc/personal_profile_cubit.dart';
import 'package:pill_reminder/features/profile/data/profile_repository.dart';

class _NoReminders implements ReminderPlatform {
  @override
  Stream<DoseNotificationTap> get taps => const Stream.empty();
  @override
  DoseNotificationTap? takeLaunchTap() => null;
  @override
  Future<ReminderPermission> permission() async => ReminderPermission.granted;
  @override
  Future<bool> requestNotifications() async => true;
  @override
  Future<void> requestExactAlarms() async {}
  @override
  Future<void> requestBackgroundRun() async {}
  @override
  Future<void> openAppDetails() async {}
  @override
  Future<String?> deviceMaker() async => null;
  @override
  Future<void> openSettings() async {}
  @override
  Future<void> replaceAll(List<PlannedReminder> reminders, {required bool exact}) async {}
  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> cancelAll() async {}
  @override
  Future<void> scheduleTest({required bool exact, Duration delay = const Duration(seconds: 10)}) async {}
}

class _Here implements LocationService {
  @override
  Future<LocationResult> current() async => const LocationFound(1.5535, 110.3593);
  @override
  Future<void> openLocationSettings() async {}
  @override
  Future<void> openAppSettings() async {}
  @override
  double distanceBetween(double a, double b, double c, double d) => 0;
}

Facility _place(String name, {String? address}) => Facility(
      id: name,
      name: name,
      type: FacilityType.pharmacy,
      ownership: Ownership.private,
      is24Hours: false,
      latitude: 1.55,
      longitude: 110.35,
      distanceMeters: 100,
      source: 'osm',
      address: address,
    );

Future<void> _wait(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  group('Settings', () {
    test('every change is saved and read back', () async {
      final store = MemorySettingsStore();
      final cubit = SettingsCubit(store);
      await cubit.setDarkMode(true);
      await cubit.setTextSize(TextSizeOption.extraLarge);
      await cubit.setHighContrast(true);

      final again = SettingsCubit(store);
      await again.load();
      expect(again.state.darkMode, isTrue);
      expect(again.state.textSize, TextSizeOption.extraLarge);
      expect(again.state.highContrast, isTrue);
      expect(again.state.reduceMotion, isFalse);
    });

    test('resetting reading settings keeps dark mode', () async {
      final cubit = SettingsCubit(MemorySettingsStore());
      await cubit.setDarkMode(true);
      await cubit.setReduceMotion(true);
      await cubit.setTextSize(TextSizeOption.large);
      await cubit.resetReading();
      expect(cubit.state, const AppSettings(darkMode: true));
      expect(cubit.state.hasReadingChanges, isFalse);
    });

    testWidgets('a larger text size never makes the phone’s own large text smaller',
        (tester) async {
      Future<double> scaled(double phone, TextSizeOption option) async {
        late double result;
        await tester.pumpWidget(MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(phone)),
          child: ReadingSettingsScope(
            settings: AppSettings(textSize: option),
            child: Builder(builder: (context) {
              result = MediaQuery.textScalerOf(context).scale(10);
              return const SizedBox();
            }),
          ),
        ));
        return result;
      }

      expect(await scaled(1.0, TextSizeOption.standard), 10);
      expect(await scaled(1.0, TextSizeOption.extraLarge), closeTo(13, 0.001));
      expect(await scaled(1.5, TextSizeOption.large), closeTo(15, 0.001)); // phone wins
    });
  });

  test('display name and photo can be added, changed and removed', () async {
    final store = MemorySettingsStore();
    final cubit = PersonalProfileCubit(
      store: store,
      userId: 'u1',
      copyPhoto: (path) async => 'saved/$path',
    );
    await Future<void>.delayed(Duration.zero);

    expect(await cubit.setDisplayName('   '), isNotNull);
    expect(await cubit.setDisplayName('  Auntie   Mei '), isNull);
    expect(cubit.state.displayName, 'Auntie Mei');

    await cubit.setPhoto('a.jpg');
    expect(cubit.state.photoPath, 'saved/a.jpg');

    // Another account on the same phone has its own profile.
    final other = PersonalProfileCubit(store: store, userId: 'u2');
    await Future<void>.delayed(Duration.zero);
    expect(other.state.displayName, isNull);

    await cubit.removeDisplayName();
    expect(cubit.state.displayName, isNull);
    expect(cubit.state.photoPath, 'saved/a.jpg');
  });

  test('Nearby search matches the name or the address', () {
    final state = NearbyState(
      result: NearbyFacilities(
        facilities: [
          _place('Farmasi Harmoni', address: 'Jalan Padungan'),
          _place('Klinik Dr. Lim', address: 'Jalan Tabuan'),
        ],
        fetchedAt: DateTime(2026),
      ),
    );
    expect(state.copyWith(query: 'harmoni').visible.map((f) => f.name), ['Farmasi Harmoni']);
    expect(state.copyWith(query: 'tabuan').visible.map((f) => f.name), ['Klinik Dr. Lim']);
    expect(state.copyWith(query: '').visible, hasLength(2));
  });

  group('Whole app (demo data)', () {
    late DemoDashboardRepository dashboard;

    Future<void> pumpApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      dashboard = DemoDashboardRepository();
      await tester.pumpWidget(PillReminderApp(
        authRepository: DemoAuthRepository(),
        dashboardRepository: dashboard,
        medicationRepository: DemoMedicationRepository(dashboard),
        reminderPlatform: _NoReminders(),
        facilityRepository: DemoFacilityRepository(),
        locationService: _Here(),
        profileRepository: DemoProfileRepository(),
      ));
      await _wait(tester);
    }

    Future<void> finish(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await dashboard.dispose();
    }

    testWidgets('dark mode on the login screen changes the whole theme', (tester) async {
      await pumpApp(tester);
      BuildContext ctx() => tester.element(find.text('Log in').first);
      expect(Theme.of(ctx()).brightness, Brightness.light);

      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await _wait(tester);
      expect(Theme.of(ctx()).brightness, Brightness.dark);
      expect(ctx().colors.background, AppPalette.dark.background);

      await finish(tester);
    });

    testWidgets('guest sees five tabs, filters, search and the profile', (tester) async {
      await pumpApp(tester);
      await tester.ensureVisible(find.text('Continue without an account'));
      await tester.tap(find.text('Continue without an account'));
      await _wait(tester);
      await tester.tap(find.text('Continue as guest'));
      await _wait(tester);
      await _wait(tester);

      for (final label in ['Today', 'Meds', 'History', 'Nearby', 'Profile']) {
        expect(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
            findsOneWidget);
      }

      // Today: Logged filter with nothing logged yet.
      await tester.scrollUntilVisible(find.textContaining('Logged ('), 300,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.textContaining('Logged ('));
      await _wait(tester);
      await tester.scrollUntilVisible(find.text('No doses logged yet'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('No doses logged yet'), findsOneWidget);

      // Meds: live search.
      await tester.tap(find.text('Meds'));
      await _wait(tester);
      expect(find.text('4 medications'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Search by name or form'), 'metf');
      await _wait(tester);
      expect(find.text('Metformin'), findsOneWidget);
      expect(find.text('Amlodipine'), findsNothing);

      // Profile: add a display name.
      await tester.tap(find.text('Profile'));
      await _wait(tester);
      expect(find.text('My profile'), findsOneWidget);
      await tester.tap(find.text('Add display name'));
      await _wait(tester);
      await tester.enterText(find.byType(TextField).last, 'Mei');
      await tester.tap(find.text('Save'));
      await _wait(tester);
      expect(find.text('Mei'), findsWidgets);

      await finish(tester);
    });

    // "Forgot password?" without email: the admin gives a temporary password
    // (demo: temppass1), and the app asks for a new one before anything else.
    testWidgets('forgot password: steps, then a temporary password must be changed', (tester) async {
      await pumpApp(tester);
      await tester.ensureVisible(find.text('Forgot password?'));
      await tester.tap(find.text('Forgot password?'));
      await _wait(tester);
      expect(find.textContaining('Contact the Pill Reminder admin'), findsOneWidget);
      await tester.ensureVisible(find.text('Back to log in'));
      await tester.tap(find.text('Back to log in'));
      await _wait(tester);

      await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'jon@uts.edu.my');
      await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'temppass1');
      await tester.ensureVisible(find.widgetWithText(GradientButton, 'Log in'));
      await tester.tap(find.widgetWithText(GradientButton, 'Log in'));
      await _wait(tester);
      expect(find.text('Choose a new password'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      await tester.enterText(find.widgetWithText(TextFormField, 'Temporary password'), 'temppass1');
      await tester.enterText(find.widgetWithText(TextFormField, 'New password'), 'mynewpass1');
      await tester.enterText(find.widgetWithText(TextFormField, 'Confirm new password'), 'mynewpass2');
      await tester.ensureVisible(find.text('Save new password'));
      await tester.tap(find.text('Save new password'));
      await _wait(tester);
      expect(find.text('Passwords don’t match.'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Confirm new password'), 'mynewpass1');
      await tester.ensureVisible(find.text('Save new password'));
      await tester.tap(find.text('Save new password'));
      await _wait(tester);
      await _wait(tester);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Password changed · other devices were logged out'), findsOneWidget);

      await finish(tester);
    });

    testWidgets('Profile → Change password checks the current password', (tester) async {
      await pumpApp(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'jon@uts.edu.my');
      await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'goodpass1');
      await tester.ensureVisible(find.widgetWithText(GradientButton, 'Log in'));
      await tester.tap(find.widgetWithText(GradientButton, 'Log in'));
      await _wait(tester);
      await _wait(tester);

      await tester.tap(find.text('Profile'));
      await _wait(tester);
      await tester.scrollUntilVisible(find.text('Change password'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Change password'));
      await tester.pump();
      await tester.tap(find.text('Change password'));
      await _wait(tester);

      await tester.enterText(find.widgetWithText(TextFormField, 'Current password'), 'wrongpass1');
      await tester.enterText(find.widgetWithText(TextFormField, 'New password'), 'mynewpass1');
      await tester.enterText(find.widgetWithText(TextFormField, 'Confirm new password'), 'mynewpass1');
      await tester.ensureVisible(find.text('Save new password'));
      await tester.tap(find.text('Save new password'));
      await _wait(tester);
      expect(find.text('This is not your current password.'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Current password'), 'goodpass1');
      await tester.pump(); // the old server error clears on the next frame
      await tester.ensureVisible(find.text('Save new password'));
      await tester.tap(find.text('Save new password'));
      await _wait(tester);
      expect(find.byType(NavigationBar), findsOneWidget); // back on the Profile tab
      await tester.pump(const Duration(milliseconds: 500)); // the message slides in
      expect(find.text('Password changed · other devices were logged out'), findsOneWidget);

      await finish(tester);
    });
  });
}
