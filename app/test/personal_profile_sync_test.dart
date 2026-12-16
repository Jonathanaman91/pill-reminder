import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pill_reminder/core/settings/app_settings.dart';
import 'package:pill_reminder/features/profile/bloc/personal_profile_cubit.dart';
import 'package:pill_reminder/features/profile/data/personal_profile_remote.dart';

/// The account on the server, shared by the "phone" and the "tablet".
class _FakeAccount implements PersonalProfileRemote {
  String? name;
  List<int>? photo;
  int version = 0;
  bool offline = false;

  void _check() {
    if (offline) throw const SocketException('offline');
  }

  @override
  Future<RemotePersonalProfile> fetch() async {
    _check();
    return RemotePersonalProfile(displayName: name, photoVersion: photo == null ? null : 'v$version');
  }

  @override
  Future<void> saveName(String? value) async {
    _check();
    name = value;
  }

  @override
  Future<String?> uploadPhoto(String path) async {
    _check();
    photo = await File(path).readAsBytes();
    version++;
    return 'v$version';
  }

  @override
  Future<void> deletePhoto() async {
    _check();
    photo = null;
  }

  @override
  Future<void> downloadPhoto(String targetPath) async {
    _check();
    await File(targetPath).writeAsBytes(photo!);
  }
}

void main() {
  late Directory dir;
  var n = 0;
  Future<String> newPath() async => '${dir.path}/download_${n++}.jpg';
  Future<String> copy(String path) async {
    final target = '${dir.path}/picked_${n++}.jpg';
    await File(path).copy(target);
    return target;
  }

  PersonalProfileCubit device(SettingsStore store, PersonalProfileRemote? account) => PersonalProfileCubit(
    store: store,
    userId: 'u1',
    remote: account,
    copyPhoto: copy,
    newPhotoPath: newPath,
  );

  Future<void> settle(PersonalProfileCubit c) async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await c.sync();
    }
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pfp_sync');
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('a photo and name set on the phone appear on the tablet', () async {
    final account = _FakeAccount();
    final phone = device(MemorySettingsStore(), account);
    await settle(phone);

    final picked = File('${dir.path}/camera.jpg')..writeAsBytesSync([1, 2, 3]);
    await phone.setPhoto(picked.path);
    await phone.setDisplayName('Aunty May');
    await settle(phone);
    expect(account.photo, [1, 2, 3]);
    expect(account.name, 'Aunty May');

    final tablet = device(MemorySettingsStore(), account);
    await settle(tablet);
    expect(tablet.state.displayName, 'Aunty May');
    expect(tablet.state.photoPath, isNotNull);
    expect(File(tablet.state.photoPath!).readAsBytesSync(), [1, 2, 3]);

    // Removing it on the tablet removes it on the phone at its next sync.
    await tablet.removePhoto();
    await settle(tablet);
    expect(account.photo, isNull);
    await settle(phone);
    expect(phone.state.photoPath, isNull);
    expect(phone.state.displayName, 'Aunty May');
  });

  test('offline changes stay on the phone and upload later', () async {
    final account = _FakeAccount()..offline = true;
    final phone = device(MemorySettingsStore(), account);
    await settle(phone);

    final picked = File('${dir.path}/camera.jpg')..writeAsBytesSync([9]);
    await phone.setPhoto(picked.path);
    await phone.setDisplayName('Ben');
    await settle(phone);
    expect(phone.state.photoPath, isNotNull); // shown at once, offline
    expect(account.photo, isNull);

    account.offline = false;
    await settle(phone);
    expect(account.photo, [9]);
    expect(account.name, 'Ben');
  });

  test('a photo saved before syncing existed is uploaded, not lost', () async {
    final store = MemorySettingsStore();
    final old = File('${dir.path}/old.jpg')..writeAsBytesSync([7, 7]);
    await store.write('profile.u1.photo', old.path);
    final account = _FakeAccount();
    final phone = device(store, account);
    await settle(phone);
    expect(account.photo, [7, 7]);
    expect(phone.state.photoPath, old.path);
  });

  test('guests keep everything on the phone', () async {
    final guest = device(MemorySettingsStore(), null);
    await settle(guest);
    expect(await guest.setDisplayName('Guest Name'), isNull);
    expect(guest.state.displayName, 'Guest Name');
  });
}
