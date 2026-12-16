import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/settings/app_settings.dart';

/// The name and picture the user wants to see in the app. Kept on this
/// phone only (the account's full name on the server doesn't change).
final class PersonalProfile extends Equatable {
  const PersonalProfile({this.displayName, this.photoPath, this.loaded = false});

  final String? displayName;
  final String? photoPath;
  final bool loaded;

  @override
  List<Object?> get props => [displayName, photoPath, loaded];
}

/// ViewModel for the Personal profile section: add, change and remove the
/// display name and the profile photo.
class PersonalProfileCubit extends Cubit<PersonalProfile> {
  PersonalProfileCubit({required SettingsStore store, required String userId, this.copyPhoto})
      : _store = store,
        _nameKey = 'profile.$userId.display_name',
        _photoKey = 'profile.$userId.photo',
        super(const PersonalProfile()) {
    _load();
  }

  final SettingsStore _store;
  final String _nameKey;
  final String _photoKey;

  /// Copies a picked photo somewhere it stays. Tests pass their own.
  final Future<String> Function(String path)? copyPhoto;

  Future<void> _load() async {
    try {
      final name = await _store.read(_nameKey);
      final photo = await _store.read(_photoKey);
      if (!isClosed) emit(PersonalProfile(displayName: name, photoPath: photo, loaded: true));
    } catch (_) {
      if (!isClosed) emit(const PersonalProfile(loaded: true));
    }
  }

  /// Returns a message when the name can't be used, otherwise saves it.
  Future<String?> setDisplayName(String text) async {
    final name = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return 'Type a name first.';
    if (name.length > 40) return 'Use 40 characters or fewer.';
    await _store.write(_nameKey, name);
    emit(PersonalProfile(displayName: name, photoPath: state.photoPath, loaded: true));
    return null;
  }

  Future<void> removeDisplayName() async {
    await _store.write(_nameKey, null);
    emit(PersonalProfile(photoPath: state.photoPath, loaded: true));
  }

  Future<void> setPhoto(String pickedPath) async {
    final saved = await (copyPhoto ?? _copyToAppFolder)(pickedPath);
    final old = state.photoPath;
    await _store.write(_photoKey, saved);
    emit(PersonalProfile(displayName: state.displayName, photoPath: saved, loaded: true));
    if (old != null && old != saved) await _deleteQuietly(old);
  }

  Future<void> removePhoto() async {
    final old = state.photoPath;
    await _store.write(_photoKey, null);
    emit(PersonalProfile(displayName: state.displayName, loaded: true));
    if (old != null) await _deleteQuietly(old);
  }

  static Future<String> _copyToAppFolder(String path) async {
    final dir = await getApplicationDocumentsDirectory();
    final target = p.join(dir.path,
        'profile_${DateTime.now().millisecondsSinceEpoch}${p.extension(path)}');
    await File(path).copy(target);
    return target;
  }

  static Future<void> _deleteQuietly(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}
