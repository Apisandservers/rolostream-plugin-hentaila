import 'package:rolostream_core/rolostream_core.dart' as core;
import 'hentaila_plugin.dart' as raw;

/// Adaptador de [raw.HentailaPlugin] al contrato común de RoloStream.
/// Fuente marcada como adulta (18+).
class HentailaSource implements core.SourcePlugin {
  HentailaSource([raw.HentailaPlugin? plugin]) : _plugin = plugin ?? raw.HentailaPlugin();

  final raw.HentailaPlugin _plugin;

  @override
  String get id => 'hentaila';

  @override
  String get name => 'HentaiLA';

  @override
  String? get iconAsset => null;

  /// Bandera para que la UI sepa que esta fuente requiere +18.
  bool get isAdult => true;

  @override
  String slugFromUrl(String url) {
    final segs = Uri.tryParse(url)?.pathSegments.where((s) => s.isNotEmpty).toList() ?? [];
    // /media/<slug> o /media/<slug>/<num>
    if (segs.length >= 2 && segs[0] == 'media') return segs[1];
    return segs.isEmpty ? url : segs.last;
  }

  /// https://hentaila.com/media/ntr-kishi/2  →  (slug: "ntr-kishi", numero: 2)
  @override
  ({String slug, int numero})? parseEpisodeUrl(String url) {
    final segs = Uri.tryParse(url)?.pathSegments.where((s) => s.isNotEmpty).toList() ?? [];
    if (segs.length >= 3 && segs[0] == 'media') {
      final num = int.tryParse(segs[2]);
      if (num != null) return (slug: segs[1], numero: num);
    }
    return null;
  }

  @override
  Future<List<core.AnimeResult>> search(String query) async => [
        for (final a in await _plugin.search(query))
          core.AnimeResult(nombre: a.nombre, url: a.url, imagen: a.imagen),
      ];

  @override
  Future<core.AnimeDetail> getAnime(String slug) async {
    final d = await _plugin.getAnime(slug);
    return core.AnimeDetail(
      titulo: d.titulo,
      sinopsis: d.sinopsis,
      imagen: d.imagen,
      estado: d.estado,
      generos: d.generos,
      episodios: [
        for (final e in d.episodios)
          core.Episode(numero: e.numero, url: e.url, titulo: e.titulo),
      ],
    );
  }

  @override
  Future<List<core.VideoServer>> getServers(String slug, int numero) async => [
        for (final s in await _plugin.getServers(slug, numero))
          core.VideoServer(nombre: s.nombre, url: s.url),
      ];

  @override
  Future<List<core.RecentEpisode>> getLatestEpisodes() async => [
        for (final e in await _plugin.getLatestEpisodes())
          core.RecentEpisode(titulo: e.titulo, url: e.url, imagen: e.imagen, fecha: e.fecha),
      ];

  @override
  Future<List<core.RecentSerie>> getRecentSeries() async => [
        for (final s in await _plugin.getRecentSeries())
          core.RecentSerie(titulo: s.titulo, url: s.url, imagen: s.imagen),
      ];

  @override
  Future<List<core.AiringAnime>> getAiringAnimes({int page = 1}) async => [
        for (final a in await _plugin.getAiringAnimes(page: page))
          core.AiringAnime(
              titulo: a.titulo, url: a.url, imagen: a.imagen, tipo: a.tipo, anio: a.anio),
      ];

  @override
  Future<List<core.FilterAnime>> getAnimesByFilter({
    String genero = 'false',
    String fecha = 'false',
    String letra = 'false',
    String categoria = 'false',
    int page = 1,
  }) async =>
      [
        for (final a in await _plugin.getAnimesByFilter(
          genero: genero,
          fecha: fecha,
          letra: letra,
          categoria: categoria,
          page: page,
        ))
          core.FilterAnime(
              titulo: a.titulo, url: a.url, imagen: a.imagen, tipo: a.tipo, anio: a.anio),
      ];

  @override
  core.FilterOptions get filterOptions => _filterOptions;
}

// ============================================================
// FILTROS (sacados del JSON de /catalogo: genresIdsMap)
// ============================================================

const _generos = <core.FilterOption>[
  core.FilterOption('3d', '3D'),
  core.FilterOption('ahegao', 'Ahegao'),
  core.FilterOption('anal', 'Anal'),
  core.FilterOption('casadas', 'Casadas'),
  core.FilterOption('chikan', 'Chikan'),
  core.FilterOption('ecchi', 'Ecchi'),
  core.FilterOption('enfermeras', 'Enfermeras'),
  core.FilterOption('escolares', 'Escolares'),
  core.FilterOption('futanari', 'Futanari'),
  core.FilterOption('gore', 'Gore'),
  core.FilterOption('hardcore', 'Hardcore'),
  core.FilterOption('harem', 'Harem'),
  core.FilterOption('incesto', 'Incesto'),
  core.FilterOption('juegos-sexuales', 'Juegos Sexuales'),
  core.FilterOption('suspenso', 'Suspenso'),
  core.FilterOption('milfs', 'Milfs'),
  core.FilterOption('maids', 'Maids'),
  core.FilterOption('netorare', 'Netorare'),
  core.FilterOption('ninfomania', 'Ninfomania'),
  core.FilterOption('ninjas', 'Ninjas'),
  core.FilterOption('orgias', 'Orgias'),
  core.FilterOption('romance', 'Romance'),
  core.FilterOption('shota', 'Shota'),
  core.FilterOption('softcore', 'Softcore'),
  core.FilterOption('succubus', 'Succubus'),
  core.FilterOption('teacher', 'Teacher'),
  core.FilterOption('tentaculos', 'Tentáculos'),
  core.FilterOption('tetonas', 'Tetonas'),
  core.FilterOption('vanilla', 'Vanilla'),
  core.FilterOption('violacion', 'Violación'),
  core.FilterOption('virgenes', 'Vírgenes'),
  core.FilterOption('yaoi', 'Yaoi'),
  core.FilterOption('yuri', 'Yuri'),
  core.FilterOption('bondage', 'Bondage'),
  core.FilterOption('elfas', 'Elfas'),
  core.FilterOption('petit', 'Petit'),
  core.FilterOption('threesome', 'Threesome'),
  core.FilterOption('paizuri', 'Paizuri'),
  core.FilterOption('gal', 'Gal'),
  core.FilterOption('oyakodon', 'Oyakodon'),
];

final _anios = <core.FilterOption>[
  for (var y = 2026; y >= 1990; y--) core.FilterOption('$y', '$y'),
];

final _letras = <core.FilterOption>[
  const core.FilterOption('#', '#'),
  for (final c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('')) core.FilterOption(c, c),
];

const _categorias = <core.FilterOption>[
  core.FilterOption('ova', 'OVA'),
  core.FilterOption('tv', 'TV'),
  core.FilterOption('movie', 'Película'),
  core.FilterOption('ona', 'ONA'),
  core.FilterOption('special', 'Especial'),
];

final _filterOptions = core.FilterOptions(
  generos: _generos,
  anios: _anios,
  letras: _letras,
  categorias: _categorias,
);