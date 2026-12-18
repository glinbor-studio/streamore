import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/tmdb_trending_source.dart';
import 'package:streamora/features/catalog/domain/trending.dart';

class _FixedAuth extends AuthController {
  new(this._session);

  final AuthSession? _session;

  @override
  Future<AuthSession?> build() async => _session;
}

const _provider = XtreamSession(
  Credentials(
    server: 'http://provider.example',
    username: 'user',
    password: 'pass',
  ),
);

Future<TrendingSource?> _sourceFor(AuthSession session, String token) async {
  final probe = Provider<TrendingSource?>(
    (ref) => buildTrendingSource(ref, token: token),
  );
  final container = ProviderContainer(
    overrides: [authControllerProvider.overrideWith(() => _FixedAuth(session))],
  );
  addTearDown(container.dispose);
  await container.read(authControllerProvider.future);
  final source = container.read(probe);
  return source;
}

void main() {
  test('a provider session with a token reads trends from TMDB', () async {
    expect(await _sourceFor(_provider, 'token'), isA<TmdbTrendingSource>());
  });

  test('without a token there is no trending source', () async {
    expect(await _sourceFor(_provider, ''), isNull);
  });

  test('Demo Mode has no trending source', () async {
    expect(await _sourceFor(const DemoSession(), 'token'), isNull);
  });
}
