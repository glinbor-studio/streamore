import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_failure.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/phone_sign_in.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/auth/presentation/login_screen.dart';

import 'fakes.dart';
import 'phone_sign_in_fakes.dart';

const _account = PhoneAccount.xtream(
  server: 'example.com:8080',
  username: 'usuario',
  password: 'password',
);

void main() {
  late FakePhoneSignIn phone;
  late FakeCredentialStore store;
  late AuthFailure? failure;
  late int edited;

  setUp(() {
    phone = FakePhoneSignIn();
    store = FakeCredentialStore();
    failure = null;
    edited = 0;
  });

  Future<void> pump(
    WidgetTester tester, {
    bool television = true,
    AuthSession? editing,
  }) async {
    // What a 1080p television reports.
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          televisionProvider.overrideWith((ref) => television),
          phoneSignInStarterProvider.overrideWithValue(phone.start),
          authRepositoryProvider.overrideWithValue(
            XtreamAuthRepository(
              store: store,
              checker: (_) async {
                if (failure != null) throw failure!;
              },
            ),
          ),
        ],
        child: MaterialApp(
          home: LoginScreen(
            editing: editing,
            onEdited: editing == null ? null : () async => edited++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openPhone(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('phone-sign-in')));
    await tester.tap(find.byKey(const Key('phone-sign-in')));
    await tester.pumpAndSettle();
  }

  testWidgets('is offered on a television only', (tester) async {
    await pump(tester, television: false);
    expect(find.byKey(const Key('phone-sign-in')), findsNothing);
    expect(phone.starts, 0);
  });

  testWidgets('shows the code, and the account signs in', (tester) async {
    await pump(tester);
    expect(phone.starts, 0);
    // First thing under the remote.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(phone.starts, 1);
    expect(phone.m3u, isNull);
    expect(find.byKey(const Key('phone-qr')), findsOneWidget);
    expect(find.text('192.168.1.20:41234'), findsOneWidget);
    expect(find.text('ABCD-EFGH-JKMN'), findsOneWidget);

    expect(await phone.send(_account), isNull);
    await tester.pumpAndSettle();
    expect(store.stored?.username, 'usuario');
    expect(find.byKey(const Key('phone-qr')), findsNothing);
    expect(phone.closes, 1);
  });

  testWidgets('tells the phone what is wrong and keeps the code', (
    tester,
  ) async {
    await pump(tester);
    await openPhone(tester);
    failure = const AuthFailure(AuthFailureType.unauthorized);
    expect(await phone.send(_account), 'Usuario o contraseña incorrectos.');
    await tester.pumpAndSettle();
    expect(find.textContaining('Corrígelo en el móvil'), findsOneWidget);
    expect(find.byKey(const Key('phone-qr')), findsOneWidget);
    expect(phone.closes, 0);
    expect(store.stored, isNull);
  });

  testWidgets('back returns to the form and closes the page', (tester) async {
    await pump(tester);
    await openPhone(tester);
    // The remote starts on the button that goes back.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('server')), findsOneWidget);
    expect(phone.closes, 1);
  });

  testWidgets('an expired code can be replaced with the remote', (
    tester,
  ) async {
    await pump(tester);
    await openPhone(tester);
    phone.expire();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('phone-qr')), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(phone.starts, 2);
    expect(find.byKey(const Key('phone-qr')), findsOneWidget);
  });

  testWidgets('without a network it explains it and can retry', (tester) async {
    phone.network = false;
    await pump(tester);
    await openPhone(tester);
    expect(find.textContaining('no está conectada'), findsOneWidget);
    phone.network = true;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('phone-qr')), findsOneWidget);
  });

  testWidgets('changes the details of an account of the same kind', (
    tester,
  ) async {
    await pump(
      tester,
      editing: const XtreamSession(
        Credentials(
          server: 'http://old.example.com',
          username: 'usuario',
          password: 'password',
        ),
      ),
    );
    await openPhone(tester);
    expect(phone.m3u, isFalse);
    expect(await phone.send(_account), isNull);
    await tester.pumpAndSettle();
    expect(edited, 1);
    expect(store.stored?.server, contains('example.com:8080'));
  });
}
