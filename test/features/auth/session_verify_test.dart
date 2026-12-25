import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_failure.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';

import 'fakes.dart';

const _credentials = Credentials(
  server: 'http://fake.test',
  username: 'user',
  password: 'pass',
);

ProviderContainer _container(Future<void> Function(Credentials) checker) {
  final container = ProviderContainer(
    overrides: [
      sessionRecheckDelayProvider.overrideWithValue(Duration.zero),
      authRepositoryProvider.overrideWithValue(
        XtreamAuthRepository(
          store: FakeCredentialStore()..stored = _credentials,
          checker: checker,
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('the stored session opens without waiting for the server', () async {
    final never = Completer<void>();
    final container = _container((_) => never.future);
    expect(
      await container.read(authControllerProvider.future),
      isA<XtreamSession>(),
    );
  });

  test('a rejected or expired account goes back to sign-in', () async {
    for (final type in [
      AuthFailureType.unauthorized,
      AuthFailureType.expiredAccount,
    ]) {
      final container = _container((_) async => throw AuthFailure(type));
      await container.read(authControllerProvider.future);
      await pumpEventQueue();
      expect(container.read(authControllerProvider).value, isNull);
      expect(container.read(authControllerProvider.notifier).rejection, type);
    }
  });

  test('a single rejection keeps the session', () async {
    var checks = 0;
    final container = _container((_) async {
      checks++;
      if (checks == 1) throw const AuthFailure(AuthFailureType.unauthorized);
    });
    await container.read(authControllerProvider.future);
    await pumpEventQueue();
    expect(checks, 2);
    expect(container.read(authControllerProvider).value, isA<XtreamSession>());
  });

  test('a network or provider failure keeps the session', () async {
    for (final type in [
      AuthFailureType.network,
      AuthFailureType.serverError,
      AuthFailureType.blockedNetwork,
      AuthFailureType.unknown,
    ]) {
      final container = _container((_) async => throw AuthFailure(type));
      await container.read(authControllerProvider.future);
      await pumpEventQueue();
      expect(
        container.read(authControllerProvider).value,
        isA<XtreamSession>(),
      );
    }
  });
}
