import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../domain/auth_user.dart';

abstract interface class AuthRepository {
  /// Returns the saved user WITHOUT calling the server, so the app opens
  /// straight to the dashboard even with no signal.
  Future<AuthUser?> restoreSession();

  /// Throws [ApiError] with a readable message or per-field errors.
  Future<AuthUser> logIn({required String email, required String password});

  /// Throws [ApiError] with a readable message or per-field errors.
  Future<AuthUser> register({
    required String fullName,
    required String email,
    required String password,
  });

  /// "Forgot password", step 1: asks the server to email a 6-digit code and a
  /// reset link. Returns the server's message, which is the same whether or
  /// not the email has an account. Throws [ApiError].
  Future<String> requestPasswordReset({required String email});

  /// "Forgot password", step 2: saves [newPassword] if [code] from the email
  /// is right. Every session of the account is ended. Throws [ApiError].
  Future<String> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  });

  /// Starts guest mode: no account, everything stays on this phone.
  /// Remembered, so the app opens straight to the dashboard next time.
  Future<AuthUser> continueAsGuest();

  /// Ends the session on the server (best effort) and wipes this phone's data.
  /// For a guest this deletes everything they saved.
  Future<void> logOut();

  /// Fires when the server rejects the session (e.g. refresh token expired).
  Stream<void> get sessionExpired;
}

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({
    required Dio dio,
    required TokenStorage tokens,
    Future<void> Function()? clearLocalData,
  })  : _dio = dio,
        _tokens = tokens,
        _clearLocalData = clearLocalData;

  final Dio _dio;
  final TokenStorage _tokens;
  final Future<void> Function()? _clearLocalData;

  @override
  Stream<void> get sessionExpired => _tokens.sessionExpired;

  @override
  Future<AuthUser?> restoreSession() async {
    final refreshToken = await _tokens.readRefreshToken();
    final userJson = await _tokens.readUserJson();
    if (userJson == null) return null;
    try {
      final user = AuthUser.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
      // A guest has no tokens; an account without its refresh token can't sync.
      if (user.isGuest) return AuthUser.guest;
      return refreshToken == null ? null : user;
    } catch (_) {
      // Saved by an older version, or damaged: start again from the login screen.
      try {
        await _tokens.clear();
      } catch (_) {}
      return null;
    }
  }

  @override
  Future<AuthUser> logIn({required String email, required String password}) =>
      _authenticate('/auth/login', {'email': email.trim(), 'password': password});

  @override
  Future<AuthUser> register({
    required String fullName,
    required String email,
    required String password,
  }) =>
      _authenticate('/auth/register', {
        'fullName': fullName.trim(),
        'email': email.trim(),
        'password': password,
      });

  @override
  Future<String> requestPasswordReset({required String email}) =>
      _postForMessage('/auth/forgot-password', {'email': email.trim()});

  @override
  Future<String> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) =>
      _postForMessage('/auth/reset-password', {
        'email': email.trim(),
        'code': code.trim(),
        'newPassword': newPassword,
      });

  Future<String> _postForMessage(String path, Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(path, data: body);
      return res.data?['message'] as String? ?? 'Done.';
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<AuthUser> continueAsGuest() async {
    await _tokens.saveUserJson(jsonEncode(AuthUser.guest.toJson()));
    return AuthUser.guest;
  }

  /// Also used by a guest who creates an account or logs in: the medications
  /// already on this phone are kept and uploaded to the account at the next sync.
  Future<AuthUser> _authenticate(String path, Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(path, data: body);
      final data = res.data!;
      final user = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
      await _tokens.save(
        accessToken: data['accessToken'] as String,
        refreshToken: data['refreshToken'] as String,
      );
      await _tokens.saveUserJson(jsonEncode(user.toJson()));
      return user;
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<void> logOut() async {
    final refreshToken = await _tokens.readRefreshToken();
    if (refreshToken != null) {
      try {
        await _dio.post<void>(
          '/auth/logout',
          data: {'refreshToken': refreshToken},
          options: Options(sendTimeout: const Duration(seconds: 5)),
        );
      } on DioException {
        // Offline is fine: the server session simply expires on its own.
      }
    }
    await _tokens.clear();
    await _clearLocalData?.call();
  }
}
