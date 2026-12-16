import 'dart:async';

import '../../../core/network/api_error.dart';
import '../domain/auth_user.dart';
import 'auth_repository.dart';

/// Lets you try the login and register screens without the backend.
///   • Any valid email + password logs in.
///   • Password "wrongpass1" shows the "incorrect password" error.
///   • Registering taken@example.com shows the "already registered" error.
///   • Email offline@example.com shows the no-internet error.
///   • Password "temppass1" logs in as if an admin had reset the password.
///   • Change password: any current password except "wrongpass1" works.
class DemoAuthRepository implements AuthRepository {
  final _expired = StreamController<void>.broadcast();
  AuthUser? _user;

  @override
  Stream<void> get sessionExpired => _expired.stream;

  @override
  Future<AuthUser?> restoreSession() async => _user;

  @override
  Future<AuthUser> logIn({required String email, required String password}) async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    _throwIfOffline(email);
    if (password == 'wrongpass1') throw const ApiError('Incorrect email or password.');
    return _user = AuthUser(
      id: 'demo-user',
      email: email.trim(),
      fullName: 'Demo User',
      mustChangePassword: password == 'temppass1',
    );
  }

  @override
  Future<AuthUser> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    _throwIfOffline(email);
    if (email.trim().toLowerCase() == 'taken@example.com') {
      throw const ApiError('That email is already registered.',
          fields: {'email': 'That email is already registered. Try logging in.'});
    }
    return _user = AuthUser(id: 'demo-user', email: email.trim(), fullName: fullName.trim());
  }

  @override
  Future<AuthUser> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (currentPassword == 'wrongpass1') {
      throw const ApiError('Your current password is not right.',
          fields: {'currentPassword': 'This is not your current password.'});
    }
    final user = _user ?? const AuthUser(id: 'demo-user', email: 'demo@example.com', fullName: 'Demo User');
    return _user = AuthUser(
        id: user.id, email: user.email, fullName: user.fullName, role: user.role);
  }

  @override
  Future<AuthUser> continueAsGuest() async => _user = AuthUser.guest;

  @override
  Future<void> logOut() async {
    _user = null;
  }

  void _throwIfOffline(String email) {
    if (email.trim().toLowerCase() == 'offline@example.com') {
      throw const ApiError(
        'No internet connection. Connect once to log in — after that the app works offline.',
        isOffline: true,
      );
    }
  }
}
