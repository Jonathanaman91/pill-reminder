// "Forgot password?" on the login screen: email → 6-digit code + new password
// → back on the login screen with the email filled in. Uses the demo
// repository, whose reset code is always 123456.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pill_reminder/core/settings/app_settings.dart';
import 'package:pill_reminder/core/theme/app_theme.dart';
import 'package:pill_reminder/core/validation/validators.dart';
import 'package:pill_reminder/features/auth/bloc/auth_bloc.dart';
import 'package:pill_reminder/features/auth/data/auth_repository.dart';
import 'package:pill_reminder/features/auth/data/demo_auth_repository.dart';
import 'package:pill_reminder/features/auth/view/login_screen.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final button = find.text(text);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await _settle(tester);
}

void main() {
  test('reset code must be 6 digits', () {
    expect(Validators.resetCode(''), 'Enter the 6-digit code.');
    expect(Validators.resetCode('12345'), isNotNull);
    expect(Validators.resetCode('12a456'), isNotNull);
    expect(Validators.resetCode(' 123456 '), isNull);
  });

  testWidgets('forgot password: email, code, new password, back to log in', (tester) async {
    final repo = DemoAuthRepository();
    await tester.pumpWidget(RepositoryProvider<AuthRepository>.value(
      value: repo,
      child: BlocProvider(
        create: (_) => AuthBloc(repository: repo),
        child: BlocProvider(
          create: (_) => SettingsCubit(MemorySettingsStore()),
          child: MaterialApp(theme: buildAppTheme(), home: const LoginScreen()),
        ),
      ),
    ));

    // The email typed on the login screen is carried over.
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'jon@uts.edu.my');
    await _tapText(tester, 'Forgot password?');
    expect(find.text('Forgot password'), findsOneWidget);
    expect(find.text('jon@uts.edu.my'), findsOneWidget);

    await _tapText(tester, 'Send reset code');
    expect(find.text('Choose a new password'), findsOneWidget);
    expect(find.textContaining('We sent a 6-digit code to jon@uts.edu.my'), findsOneWidget);

    // A wrong code shows the server's message under the code box.
    await tester.enterText(find.widgetWithText(TextFormField, 'Code from the email'), '000000');
    await tester.enterText(find.widgetWithText(TextFormField, 'New password'), 'newpass123');
    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm new password'), 'newpass123');
    await _tapText(tester, 'Save new password');
    expect(find.textContaining('That code is not right'), findsOneWidget);

    // Passwords that don't match are caught on the phone.
    await tester.enterText(find.widgetWithText(TextFormField, 'Code from the email'), '123456');
    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm new password'), 'other1234');
    await _tapText(tester, 'Save new password');
    expect(find.text('Passwords don’t match.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm new password'), 'newpass123');
    await _tapText(tester, 'Save new password');

    expect(find.text('Log in'), findsWidgets);
    expect(find.text('Password changed. Log in with your new password.'), findsOneWidget);
    expect(find.text('jon@uts.edu.my'), findsOneWidget);
  });

  testWidgets('back to log in from the email step changes nothing', (tester) async {
    final repo = DemoAuthRepository();
    await tester.pumpWidget(RepositoryProvider<AuthRepository>.value(
      value: repo,
      child: BlocProvider(
        create: (_) => AuthBloc(repository: repo),
        child: BlocProvider(
          create: (_) => SettingsCubit(MemorySettingsStore()),
          child: MaterialApp(theme: buildAppTheme(), home: const LoginScreen()),
        ),
      ),
    ));
    await _tapText(tester, 'Forgot password?');
    await _tapText(tester, 'Back to log in');
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });
}
