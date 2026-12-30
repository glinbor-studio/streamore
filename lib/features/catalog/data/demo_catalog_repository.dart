import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:streamora/features/catalog/domain/catalog_repository.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';

/// Loads the raw demo catalog JSON.
typedef DemoJsonLoader = Future<String> Function();

Future<String> _loadAsset() => rootBundle.loadString('assets/demo/demo.json');

DateTime? _addedAt(Map<String, dynamic> item) =>
    DateTime.tryParse(item['added']?.toString() ?? '');

/// [CatalogRepository] backed by the bundled `assets/demo/demo.json`.
class DemoCatalogRepository implements CatalogRepository {
  /// Creates the repository. `loader` is injectable for tests.
  new([this._loader = _loadAsset]);

  final DemoJsonLoader _loader;
  Map<String, dynamic>? _json;
  final Map<int, Map<String, dynamic>> _seriesJson = {};
  final Map<int, Map<String, dynamic>> _movieJson = {};

  Future<Map<String, dynamic>> _section(String name) async {
    _json ??= jsonDecode(await _loader()) as Map<String, dynamic>;
    return _json![name] as Map<String, dynamic>;
  }

  List<MediaCategory> _categories(Map<String, dynamic> section) => [
    for (final c in section['categories'] as List<dynamic>)
      MediaCategory(
        id: (c as Map<String, dynamic>)['id'] as int,
        name: c['name'] as String,
      ),
  ];

  @override
  Future<List<MediaCategory>> liveCategories() async =>
      _categories(await _section('live'));

  @override
  Future<List<LiveChannel>> liveChannels() async {
    final section = await _section('live');
    return [
      for (final i in section['items'] as List<dynamic>)
        LiveChannel(
          id: (i as Map<String, dynamic>)['id'] as int,
          title: i['name'] as String,
          categoryId: i['category'] as int?,
          categoryIds: [
            for (final id in i['categories'] as List<dynamic>? ?? const [])
              id as int,
          ],
          directUrl: i['url'] as String?,
          epgChannelId: 'demo-${i['id']}',
        ),
    ];
  }

  /// A synthetic guide around now, so Demo Mode (and the CI
  /// screenshots) show the programme line without a provider.
  @override
  Future<EpgGuide> liveGuide() async {
    final channels = await liveChannels();
    final now = clock.now();
    // Programmes run on the half hour for an hour, so the progress bar
    // sits mid-way whenever the demo is opened.
    final start = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute < 30 ? 0 : 30,
    );
    // A full day and a bit per category, titles rotating with a
    // per-channel offset, so the programme guide grid shows varied
    // blocks instead of the same four titles in every row. The
    // programme running now keeps the title the channel cards have
    // always shown.
    const slots = {
      1: [
        'Boletín en directo',
        'El tiempo',
        'Reportajes',
        'Boletín de la noche',
        'Entrevista en profundidad',
        'Economía hoy',
        'Cultura en directo',
        'Resumen del día',
      ],
      2: [
        'Partido en directo',
        'Resumen del partido',
        'Rueda de prensa',
        'Previa del próximo partido',
        'El vestuario',
        'Goles de la jornada',
        'Deporte base',
        'La tertulia deportiva',
      ],
      3: [
        'Cine en directo',
        'Cine de sobremesa',
        'Clásicos del cine',
        'Cine de madrugada',
        'Estreno de la semana',
        'Cine familiar',
        'Grandes directores',
        'Sesión golfa',
      ],
      4: [
        'Dibujos en directo',
        'Aventuras animadas',
        'Cuentos para dormir',
        'Dibujos de la mañana',
        'El taller de inventos',
        'Canciones infantiles',
        'La pandilla',
        'Cine de animación',
      ],
      5: [
        'Sesión en directo',
        'Grandes éxitos',
        'Concierto acústico',
        'Sesión de madrugada',
        'Videoclips',
        'La lista de la semana',
        'Directo en el estudio',
        'Clásicos del pop',
      ],
      6: [
        'Documental en directo',
        'Planeta salvaje',
        'Océanos',
        'El universo',
        'Historia viva',
        'Ciencia cercana',
        'Viajes imposibles',
        'Naturaleza extrema',
      ],
    };
    const fallback = [
      'En directo',
      'A continuación',
      'Más tarde',
      'De noche',
      'Magacín',
      'Especial',
      'Repetición',
      'Cierre de emisión',
    ];
    return EpgGuide({
      for (final channel in channels)
        if (channel.epgChannelId != null)
          channel.epgChannelId!: [
            for (var slot = -2; slot < 30; slot++)
              EpgProgramme(
                channelId: channel.epgChannelId!,
                title: () {
                  final titles = slots[channel.categoryId] ?? fallback;
                  if (slot == 0) return titles.first;
                  final offset = channel.id % titles.length;
                  return titles[(slot + offset) % titles.length];
                }(),
                start: start.add(Duration(hours: slot)),
                end: start.add(Duration(hours: slot + 1)),
                description:
                    'Programa de demostración de ${channel.title}, '
                    'generado por el modo demo.',
              ),
          ],
    });
  }

  @override
  Future<List<EpgProgramme>> channelGuide(LiveChannel channel) async =>
      (await liveGuide()).programmesFor([channel.epgChannelId]);

  @override
  Future<List<MediaCategory>> movieCategories() async =>
      _categories(await _section('movies'));

  @override
  Future<List<Movie>> movies() async {
    final section = await _section('movies');
    final result = <Movie>[];
    for (final raw in section['items'] as List<dynamic>) {
      final i = raw as Map<String, dynamic>;
      _movieJson[i['id'] as int] = i;
      result.add(
        Movie(
          id: i['id'] as int,
          title: i['title'] as String,
          categoryId: i['category'] as int?,
          year: i['year']?.toString(),
          addedAt: _addedAt(i),
          rating: (i['rating'] as num?)?.toDouble(),
          posterUrl: i['poster'] as String?,
          directUrl: i['url'] as String?,
          plot: i['plot'] as String?,
          genre: i['genre'] as String?,
        ),
      );
    }
    return result;
  }

  @override
  Future<MovieDetail> movieDetail(Movie movie) async {
    final i = _movieJson[movie.id];
    return MovieDetail(
      plot: i?['plot'] as String?,
      genre: i?['genre'] as String?,
      cast: i?['cast'] as String?,
      director: i?['director'] as String?,
      duration: i?['duration'] as String?,
    );
  }

  @override
  Future<List<MediaCategory>> seriesCategories() async =>
      _categories(await _section('series'));

  @override
  Future<List<Series>> series() async {
    final section = await _section('series');
    final result = <Series>[];
    for (final raw in section['items'] as List<dynamic>) {
      final i = raw as Map<String, dynamic>;
      _seriesJson[i['id'] as int] = i;
      result.add(
        Series(
          id: i['id'] as int,
          title: i['title'] as String,
          categoryId: i['category'] as int?,
          plot: i['plot'] as String?,
          genre: i['genre'] as String?,
          rating: (i['rating'] as num?)?.toDouble(),
          year: i['year']?.toString(),
          addedAt: _addedAt(i),
        ),
      );
    }
    return result;
  }

  @override
  Future<SeriesDetail> seriesDetail(Series series) async {
    final i = _seriesJson[series.id];
    final bySeason = <int, List<Episode>>{};
    for (final rawSeason in (i?['seasons'] as List<dynamic>?) ?? const []) {
      final s = rawSeason as Map<String, dynamic>;
      final number = s['number'] as int;
      bySeason[number] = [
        for (final rawEp in s['episodes'] as List<dynamic>)
          Episode(
            id: (rawEp as Map<String, dynamic>)['id'] as int,
            season: number,
            number: rawEp['number'] as int,
            title: rawEp['title'] as String,
            plot: rawEp['plot'] as String?,
            duration: rawEp['duration'] as String?,
            directUrl: rawEp['url'] as String?,
          ),
      ];
    }
    return SeriesDetail(series: series, episodesBySeason: bySeason);
  }

  @override
  String liveUrl(LiveChannel channel) => channel.directUrl ?? '';

  @override
  String movieUrl(Movie movie) => movie.directUrl ?? '';

  @override
  String episodeUrl(Episode episode) => episode.directUrl ?? '';
}
