import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/m3u_playlist_loader.dart';
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/m3u_playlist.dart';

const _url = 'https://example.com/list.m3u';

class _M3uAuth extends AuthController {
  @override
  Future<AuthSession?> build() async =>
      const M3uSession(M3uSource(playlistUrl: _url));
}

void main() {
  test('the catalog reuses the playlist validated at sign-in', () async {
    var downloads = 0;
    final handoff = M3uPlaylistHandoff(
      load: (_) async {
        downloads++;
        return M3uPlaylist.parse(
          '#EXTM3U\n#EXTINF:-1,Nova\nhttps://example.com/live/nova.m3u8\n',
        );
      },
    );
    final catalog = Provider<CatalogRepository>(buildCatalogRepository);
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(_M3uAuth.new),
        m3uPlaylistHandoffProvider.overrideWithValue(handoff),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);

    await handoff.validate(_url);
    expect(await container.read(catalog).liveChannels(), hasLength(1));
    expect(downloads, 1);
  });
}
