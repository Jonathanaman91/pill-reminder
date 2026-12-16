import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/notifications/notification_service.dart';
import 'core/settings/app_settings.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_tokens.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/view/auth_gate.dart';
import 'features/dashboard/data/dashboard_repository.dart';
import 'features/facilities/data/facility_repository.dart';
import 'features/facilities/data/location_service.dart';
import 'features/medications/data/medication_repository.dart';
import 'features/medications/view/add_medication_screen.dart';
import 'features/profile/data/personal_profile_remote.dart';
import 'features/profile/data/profile_repository.dart';
import 'features/reminders/bloc/reminders_cubit.dart';

class PillReminderApp extends StatelessWidget {
  const PillReminderApp({
    super.key,
    required this.authRepository,
    required this.dashboardRepository,
    required this.medicationRepository,
    required this.reminderPlatform,
    required this.facilityRepository,
    required this.locationService,
    required this.profileRepository,
    this.settingsStore,
    this.profileStore,
    this.personalProfileRemote,
  });

  final AuthRepository authRepository;
  final DashboardRepository dashboardRepository;
  final MedicationRepository medicationRepository;
  final ReminderPlatform reminderPlatform;
  final FacilityRepository facilityRepository;
  final LocationService locationService;
  final ProfileRepository profileRepository;

  /// Appearance and reading settings (saved on the phone). Null = in memory.
  final SettingsStore? settingsStore;

  /// Display name and profile photo. Null = the same store as the settings.
  final SettingsStore? profileStore;

  /// Keeps the display name and photo in the account. Null = phone only (demo).
  final PersonalProfileRemote? personalProfileRemote;

  @override
  Widget build(BuildContext context) {
    final settings = settingsStore ?? MemorySettingsStore();
    // Everything placed above MaterialApp is available on every screen/route.
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<DashboardRepository>.value(value: dashboardRepository),
        RepositoryProvider<MedicationRepository>.value(value: medicationRepository),
        RepositoryProvider<FacilityRepository>.value(value: facilityRepository),
        RepositoryProvider<LocationService>.value(value: locationService),
        RepositoryProvider<ProfileRepository>.value(value: profileRepository),
        RepositoryProvider<SettingsStore>.value(value: profileStore ?? settings),
        RepositoryProvider<PersonalProfileRemote?>.value(value: personalProfileRemote),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => SettingsCubit(settings)..load()),
          BlocProvider(
            create: (_) => AuthBloc(repository: authRepository)..add(const AuthStarted()),
          ),
          BlocProvider(
            create: (_) => RemindersCubit(
              platform: reminderPlatform,
              repository: dashboardRepository,
            ),
          ),
        ],
        child: BlocBuilder<SettingsCubit, AppSettings>(
          builder: (context, s) {
            final phone = MediaQuery.maybeOf(context);
            final reduceMotion = s.reduceMotion || (phone?.disableAnimations ?? false);
            return MaterialApp(
              title: 'Pill Reminder',
              debugShowCheckedModeBanner: false,
              theme: buildAppTheme(
                palette: AppPalette.of(
                  dark: s.darkMode,
                  highContrast: s.highContrast || (phone?.highContrast ?? false),
                ),
                reduceMotion: reduceMotion,
              ),
              themeAnimationDuration:
                  reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
              builder: (context, child) =>
                  ReadingSettingsScope(settings: s, child: child ?? const SizedBox.shrink()),
              home: const AuthGate(),
              routes: {
                '/medications/new': (context) => const AddMedicationScreen(),
              },
            );
          },
        ),
      ),
    );
  }
}
