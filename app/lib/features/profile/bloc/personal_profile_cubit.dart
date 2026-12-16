import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/settings/app_settings.dart';
import '../data/personal_profile_remote.dart';

/// The name and picture the user wants to see in the app. Kept on the phone
/// first, and (for an account) in the account too, so every device signed
/// in to it shows the same ones. The account's full name doesn't change.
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
///
/// Offline-first: every change is saved on the phone at once and marked
/// "pending"; [sync] uploads it when the server can be reached, then
/// downloads whatever another device changed.
class PersonalProfileCubit extends Cubit<PersonalProfile> {
  PersonalProfileCubit({
    required SettingsStore store,
    required String userId,
    this.remote,
    this.copyPhoto,
    this.newPhotoPath,
  })  : _store = store,
        _nameKey = 'profile.$userId.display_name',
        _photoKey = 'profile.$userId.photo',
        _nameSyncKey = 'profile.$userId.display_name_sync',
        _photoSyncKey = 'profile.$userId.photo_sync',
        super(const PersonalProfile()) {
    _load();
  }

  final SettingsStore _store;
  final String _nameKey;
  final String _photoKey;

  /// null = never synced, "pending" = changed on this phone, "synced".
  final String _nameSyncKey;

  /// null = never synced, "pending" = changed on this phone, otherwise the
  /// server's photo version this phone has ("none" = no photo).
  final String _photoSyncKey;

  static const _pending = 'pending';
  static const _synced = 'synced';
  static const _noPhoto = 'none';

  /// The account on the server. Null for guests and in demo mode.
  final PersonalProfileRemote? remote;

  /// Copies a picked photo somewhere it stays. Tests pass their own.
  final Future<String> Function(String path)? copyPhoto;

  /// Where to save a photo downloaded from the account. Tests pass their own.
  final Future<String> Function()? newPhotoPath;

  Future<void> _load() async {
    try {
      final name = await _store.read(_nameKey);
      final photo = await _store.read(_photoKey);
      if (!isClosed) emit(PersonalProfile(displayName: name, photoPath: photo, loaded: true));
    } catch (_) {
      if (!isClosed) emit(const PersonalProfile(loaded: true));
    }
    await sync();
  }

  /// Returns a message when the name can't be used, otherwise saves it.
  Future<String?> setDisplayName(String text) async {
    final name = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return 'Type a name first.';
    if (name.length > 40) return 'Use 40 characters or fewer.';
    await _store.write(_nameKey, name);
    await _store.write(_nameSyncKey, _pending);
    emit(PersonalProfile(displayName: name, photoPath: state.photoPath, loaded: true));
    unawaited(sync());
    return null;
  }

  Future<void> removeDisplayName() async {
    await _store.write(_nameKey, null);
    await _store.write(_nameSyncKey, _pending);
    emit(PersonalProfile(photoPath: state.photoPath, loaded: true));
    unawaited(sync());
  }

  Future<void> setPhoto(String pickedPath) async {
    final saved = await (copyPhoto ?? _copyToAppFolder)(pickedPath);
    final old = state.photoPath;
    await _store.write(_photoKey, saved);
    await _store.write(_photoSyncKey, _pending);
    emit(PersonalProfile(displayName: state.displayName, photoPath: saved, loaded: true));
    if (old != null && old != saved) await _deleteQuietly(old);
    unawaited(sync());
  }

  Future<void> removePhoto() async {
    final old = state.photoPath;
    await _store.write(_photoKey, null);
    await _store.write(_photoSyncKey, _pending);
    emit(PersonalProfile(displayName: state.displayName, loaded: true));
    if (old != null) await _deleteQuietly(old);
    unawaited(sync());
  }

  Future<void>? _running;
  bool _again = false;

  /// Uploads this phone's changes, then takes the account's copy. Safe to
  /// call often: calls made while one runs are folded into one more run.
  /// Offline or a server error leaves the changes pending for next time.
  Future<void> sync() {
    final r = remote;
    if (r == null || isClosed) return Future.value();
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = () async {
      try {
        do {
          _again = false;
          await _syncOnce(r);
        } while (_again && !isClosed);
      } catch (e) {
        developer.log('Profile name/photo sync skipped: $e', name: 'PersonalProfileCubit');
      } finally {
        _running = null;
      }
    }();
  }

  Future<void> _syncOnce(PersonalProfileRemote r) async {
    // 1. Upload what changed here. A name or photo set before syncing
    //    existed (sync state null) counts as a change too.
    final nameSync = await _store.read(_nameSyncKey);
    final name = state.displayName;
    if (nameSync == _pending || (nameSync == null && name != null)) {
      await r.saveName(name);
      if (state.displayName == name) await _store.write(_nameSyncKey, _synced);
    }

    final photoSync = await _store.read(_photoSyncKey);
    final photo = state.photoPath;
    if (photoSync == _pending || (photoSync == null && photo != null)) {
      String? version;
      if (photo == null) {
        await r.deletePhoto();
      } else {
        version = await r.uploadPhoto(photo);
      }
      if (state.photoPath == photo) await _store.write(_photoSyncKey, version ?? _noPhoto);
    }

    // 2. Take what another device changed (unless this phone changed it
    //    again in the meantime).
    final server = await r.fetch();
    if (isClosed) return;

    if (await _store.read(_nameSyncKey) != _pending) {
      if (server.displayName != state.displayName) {
        await _store.write(_nameKey, server.displayName);
        if (!isClosed) {
          emit(PersonalProfile(
              displayName: server.displayName, photoPath: state.photoPath, loaded: true));
        }
      }
      await _store.write(_nameSyncKey, _synced);
    }

    final have = await _store.read(_photoSyncKey);
    final serverVersion = server.photoVersion ?? _noPhoto;
    if (have != _pending && have != serverVersion) {
      final old = state.photoPath;
      String? next;
      if (server.photoVersion != null) {
        next = await (newPhotoPath ?? _newPhotoFile)();
        await r.downloadPhoto(next);
      }
      // Changed here while downloading: keep the newer local choice.
      if (await _store.read(_photoSyncKey) == _pending || state.photoPath != old) {
        if (next != null) await _deleteQuietly(next);
        return;
      }
      await _store.write(_photoKey, next);
      await _store.write(_photoSyncKey, serverVersion);
      if (!isClosed) {
        emit(PersonalProfile(displayName: state.displayName, photoPath: next, loaded: true));
      }
      if (old != null && old != next) await _deleteQuietly(old);
    }
  }

  static Future<String> _newPhotoFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, 'profile_${DateTime.now().millisecondsSinceEpoch}.jpg');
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
