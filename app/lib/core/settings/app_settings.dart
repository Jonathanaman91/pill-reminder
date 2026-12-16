import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The three text sizes in Reading settings. "Standard" follows the phone;
/// the others only ever make text bigger, never smaller than the phone's.
enum TextSizeOption {
  standard('Standard', 1.0),
  large('Large', 1.15),
  extraLarge('Extra large', 1.3);

  const TextSizeOption(this.label, this.factor);
  final String label;
  final double factor;
}

/// Appearance and reading choices. Saved on the phone as soon as they change.
final class AppSettings extends Equatable {
  const AppSettings({
    this.darkMode = false,
    this.textSize = TextSizeOption.standard,
    this.highContrast = false,
    this.reduceMotion = false,
  });

  final bool darkMode;
  final TextSizeOption textSize;
  final bool highContrast;
  final bool reduceMotion;

  /// True when any reading setting differs from the default.
  bool get hasReadingChanges =>
      textSize != TextSizeOption.standard || highContrast || reduceMotion;

  AppSettings copyWith({
    bool? darkMode,
    TextSizeOption? textSize,
    bool? highContrast,
    bool? reduceMotion,
  }) =>
      AppSettings(
        darkMode: darkMode ?? this.darkMode,
        textSize: textSize ?? this.textSize,
        highContrast: highContrast ?? this.highContrast,
        reduceMotion: reduceMotion ?? this.reduceMotion,
      );

  @override
  List<Object?> get props => [darkMode, textSize, highContrast, reduceMotion];
}

/// Where the settings and the personal profile (display name, photo) live.
/// Small key/value pairs, so they don't need the SQLite database.
abstract interface class SettingsStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

class PrefsSettingsStore implements SettingsStore {
  final _prefs = SharedPreferencesAsync();

  @override
  Future<String?> read(String key) => _prefs.getString(key);

  @override
  Future<void> write(String key, String? value) =>
      value == null ? _prefs.remove(key) : _prefs.setString(key, value);
}

/// Keeps everything in memory: used by tests and in demo mode, where
/// changes last until the app restarts.
class MemorySettingsStore implements SettingsStore {
  final _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String? value) async =>
      value == null ? _values.remove(key) : _values[key] = value;
}

/// ViewModel for Appearance and Reading settings. Each change is saved at once.
class SettingsCubit extends Cubit<AppSettings> {
  SettingsCubit(this._store) : super(const AppSettings());

  final SettingsStore _store;

  static const _dark = 'settings.dark_mode';
  static const _size = 'settings.text_size';
  static const _contrast = 'settings.high_contrast';
  static const _motion = 'settings.reduce_motion';

  Future<void> load() async {
    try {
      final size = await _store.read(_size);
      emit(AppSettings(
        darkMode: await _store.read(_dark) == '1',
        textSize: TextSizeOption.values
            .firstWhere((o) => o.name == size, orElse: () => TextSizeOption.standard),
        highContrast: await _store.read(_contrast) == '1',
        reduceMotion: await _store.read(_motion) == '1',
      ));
    } catch (_) {
      // Unreadable settings: keep the defaults rather than block start-up.
    }
  }

  Future<void> _save(AppSettings next) async {
    emit(next);
    try {
      await _store.write(_dark, next.darkMode ? '1' : null);
      await _store.write(_size, next.textSize == TextSizeOption.standard ? null : next.textSize.name);
      await _store.write(_contrast, next.highContrast ? '1' : null);
      await _store.write(_motion, next.reduceMotion ? '1' : null);
    } catch (_) {
      // The choice still applies for this session.
    }
  }

  Future<void> setDarkMode(bool on) => _save(state.copyWith(darkMode: on));
  Future<void> setTextSize(TextSizeOption size) => _save(state.copyWith(textSize: size));
  Future<void> setHighContrast(bool on) => _save(state.copyWith(highContrast: on));
  Future<void> setReduceMotion(bool on) => _save(state.copyWith(reduceMotion: on));

  /// Text size, contrast and motion back to normal. Dark mode is kept,
  /// because it lives under Appearance, not Reading settings.
  Future<void> resetReading() =>
      _save(AppSettings(darkMode: state.darkMode));
}

/// Applies the reading settings below MaterialApp: a minimum text size
/// (the phone's own larger size always wins) and reduced motion.
class ReadingSettingsScope extends StatelessWidget {
  const ReadingSettingsScope({super.key, required this.settings, required this.child});

  final AppSettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final phone = media.textScaler;
    final min = settings.textSize.factor;
    return MediaQuery(
      data: media.copyWith(
        textScaler: min == 1.0 ? phone : _AtLeastScaler(phone, min),
        disableAnimations: media.disableAnimations || settings.reduceMotion,
        highContrast: media.highContrast || settings.highContrast,
      ),
      child: child,
    );
  }
}

class _AtLeastScaler extends TextScaler {
  const _AtLeastScaler(this.phone, this.minFactor);

  final TextScaler phone;
  final double minFactor;

  @override
  double scale(double fontSize) => math.max(phone.scale(fontSize), fontSize * minFactor);

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => math.max(phone.textScaleFactor, minFactor);

  @override
  bool operator ==(Object other) =>
      other is _AtLeastScaler && other.phone == phone && other.minFactor == minFactor;

  @override
  int get hashCode => Object.hash(phone, minFactor);
}
