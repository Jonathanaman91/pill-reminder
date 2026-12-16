import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

/// What the server knows about the user's display name and photo.
final class RemotePersonalProfile {
  const RemotePersonalProfile({this.displayName, this.photoVersion});

  final String? displayName;

  /// Changes every time the photo changes; null = no photo on the server.
  final String? photoVersion;
}

/// Keeps the display name and profile photo in the user's account, so every
/// phone or tablet signed in to it shows the same ones.
abstract interface class PersonalProfileRemote {
  Future<RemotePersonalProfile> fetch();

  /// Null removes the name.
  Future<void> saveName(String? name);

  /// Returns the new photo version.
  Future<String?> uploadPhoto(String path);

  Future<void> deletePhoto();

  /// Saves the account's photo into [targetPath].
  Future<void> downloadPhoto(String targetPath);
}

class ApiPersonalProfileRemote implements PersonalProfileRemote {
  ApiPersonalProfileRemote(this._dio);

  final Dio _dio;

  static RemotePersonalProfile _read(Map<String, dynamic>? body) {
    final profile = (body?['profile'] as Map<String, dynamic>?) ?? const {};
    return RemotePersonalProfile(
      displayName: profile['displayName'] as String?,
      photoVersion: profile['avatarUpdatedAt'] as String?,
    );
  }

  @override
  Future<RemotePersonalProfile> fetch() async =>
      _read((await _dio.get<Map<String, dynamic>>('/me/profile')).data);

  @override
  Future<void> saveName(String? name) =>
      _dio.put<void>('/me/display-name', data: {'displayName': name});

  @override
  Future<String?> uploadPhoto(String path) async {
    final ext = p.extension(path).toLowerCase();
    final type = switch (ext) {
      '.png' => DioMediaType('image', 'png'),
      '.webp' => DioMediaType('image', 'webp'),
      _ => DioMediaType('image', 'jpeg'),
    };
    final form = FormData.fromMap({
      'photo': await MultipartFile.fromFile(path, filename: 'profile$ext', contentType: type),
    });
    final res = await _dio.put<Map<String, dynamic>>(
      '/me/avatar',
      data: form,
      options: Options(contentType: Headers.multipartFormDataContentType),
    );
    return _read(res.data).photoVersion;
  }

  @override
  Future<void> deletePhoto() => _dio.delete<void>('/me/avatar');

  @override
  Future<void> downloadPhoto(String targetPath) => _dio.download('/me/avatar', targetPath);
}
