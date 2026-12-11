import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:html/parser.dart' as html_parser;

// ============================================================
// MODELOS
// ============================================================

class AnimeResult {
  final String nombre, url, imagen;
  AnimeResult({required this.nombre, required this.url, required this.imagen});
}

class Episode {
  final int numero;
  final String url, titulo;
  Episode({required this.numero, required this.url, required this.titulo});
}

class AnimeDetail {
  final String titulo, sinopsis, imagen, estado;
  final List<String> generos;
  final List<Episode> episodios;
  AnimeDetail({
    required this.titulo, required this.sinopsis, required this.imagen,
    required this.estado, required this.generos, required this.episodios,
  });
}

class VideoServer {
  final String nombre, url;
  VideoServer({required this.nombre, required this.url});
}

class RecentEpisode {
  final String titulo, url, imagen, fecha;
  RecentEpisode({required this.titulo, required this.url, required this.imagen, required this.fecha});
}

class RecentSerie {
  final String titulo, url, imagen;
  RecentSerie({required this.titulo, required this.url, required this.imagen});
}

class AiringAnime {
  final String titulo, url, imagen, tipo, anio;
  AiringAnime({required this.titulo, required this.url, required this.imagen, required this.tipo, required this.anio});
}

class FilterAnime {
  final String titulo, url, imagen, tipo, anio;
  FilterAnime({required this.titulo, required this.url, required this.imagen, required this.tipo, required this.anio});
}

// ============================================================
// PLUGIN
// ============================================================

class HentailaPlugin {
  static const String _baseUrl = 'https://hentaila.com';
  static const String _cdnUrl = 'https://cdn.hentaila.com';
  static const String _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/156.0.0.0 Safari/537.36';

  late final Dio _dio;
  late final CookieJar _cookieJar;

    HentailaPlugin() {
    _cookieJar = CookieJar();
    _dio = Dio(BaseOptions(
      headers: {
        // 🔥 FORZAR USER-AGENT DE ESCRITORIO PARA QUE CLOUDFLARE NO BLOQUEE
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/156.0.0.0 Safari/537.36',
        'Accept-Language': 'es-ES,es;q=0.9,en;q=0.8',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
        'Connection': 'keep-alive',
        'Upgrade-Insecure-Requests': '1',
        'Sec-Fetch-Dest': 'document',
        'Sec-Fetch-Mode': 'navigate',
        'Sec-Fetch-Site': 'none',
        'Sec-Fetch-User': '?1',
      },
      followRedirects: true,
      validateStatus: (s) => s != null && s < 500,
    ));
    _dio.interceptors.add(CookieManager(_cookieJar));
  }

  // ----------------------------------------------------------
  // HELPERS
  // ----------------------------------------------------------

  Map<String, dynamic>? _extractSveltekitData(String html) {
    final startIdx = html.indexOf('kit.start(app, element, {');
    if (startIdx == -1) return null;

    final sub = html.substring(startIdx);
    final dataStart = sub.indexOf('data: [null,');
    final dataEnd = sub.indexOf('form:', dataStart);

    if (dataStart == -1 || dataEnd == -1) return null;

    String rawJson = sub.substring(dataStart + 12, dataEnd).trim();
    if (rawJson.endsWith(',')) {
      rawJson = rawJson.substring(0, rawJson.length - 1);
    }

    String fixedJson = rawJson.replaceAllMapped(
      RegExp(r'([{,])\s*([a-zA-Z0-9_]+)\s*:'),
      (match) => '${match.group(1)}"${match.group(2)}":',
    );

    fixedJson = fixedJson.replaceAll(RegExp(r'\(function\(a\)\{.*?\}\(\{\}\)\)'), '');
    fixedJson = fixedJson.replaceAll('void 0', 'null');
    fixedJson = fixedJson.replaceAll(RegExp(r',\s*\]'), ']');
    fixedJson = fixedJson.replaceAll(RegExp(r',\s*\}'), '}');
    fixedJson = fixedJson.replaceAll(RegExp(r',\s*,'), ',');

    String cleanJson = fixedJson.trim();
    while (cleanJson.endsWith(']')) {
      cleanJson = cleanJson.substring(0, cleanJson.length - 1).trim();
    }

    final fullJsonStr = '[null, $cleanJson]';

    try {
      final decoded = jsonDecode(fullJsonStr) as List;
      for (var i = decoded.length - 1; i >= 0; i--) {
        final item = decoded[i];
        if (item is Map && item['type'] == 'data' && item['data'] is Map) {
          return item['data'] as Map<String, dynamic>;
        }
      }
    } catch (_) {}
    return null;
  }

  String _coverUrl(dynamic id) {
    if (id == null) return '';
    final s = id.toString();
    return s.isEmpty ? '' : '$_cdnUrl/covers/$s.jpg';
  }

  String _mapStatus(dynamic status) {
    switch (status) {
      case 1: return 'Finalizado';
      case 2: return 'En emisión';
      case 3: return 'Próximamente';
      default: return '';
    }
  }

  String _extractSlug(String input) {
    if (input.startsWith('http')) {
      final segs = Uri.parse(input).pathSegments.where((s) => s.isNotEmpty).toList();
      if (segs.length >= 2 && segs[0] == 'media') return segs[1];
      return segs.isEmpty ? input : segs.last;
    }
    return input.split('/').first;
  }

  // ----------------------------------------------------------
  // 1. BÚSQUEDA (Por HTML, mucho más seguro)
  // ----------------------------------------------------------
  Future<List<AnimeResult>> search(String query) async {
    if (query.trim().isEmpty) return [];
    try {
      final uri = Uri.parse('$_baseUrl/catalogo').replace(queryParameters: {'search': query});
      final res = await _dio.get<String>(uri.toString(), options: Options(responseType: ResponseType.plain));
      
      final document = html_parser.parse(res.data ?? '');
      final articles = document.querySelectorAll('article.group\\/item');
      final out = <AnimeResult>[];
      
      for (final article in articles) {
        final link = article.querySelector('a[href^="/media/"]');
        if (link == null) continue;
        final href = link.attributes['href'] ?? '';
        final h3 = article.querySelector('h3');
        final titulo = h3?.text.trim() ?? '';
        final img = article.querySelector('img[src*="/covers/"]');
        final imagen = img?.attributes['src'] ?? '';
        
        if (titulo.isNotEmpty && href.isNotEmpty) {
          out.add(AnimeResult(
            nombre: titulo,
            url: '$_baseUrl$href',
            imagen: imagen,
          ));
        }
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  // ----------------------------------------------------------
  // 2. DETALLE (Por JSON corregido)
  // ----------------------------------------------------------
  Future<AnimeDetail> getAnime(String slug) async {
    final cleanSlug = _extractSlug(slug);
    final res = await _dio.get<String>('$_baseUrl/media/$cleanSlug', options: Options(responseType: ResponseType.plain));
    final json = _extractSveltekitData(res.data ?? '');
    if (json == null) throw Exception('No se pudo extraer JSON de $cleanSlug');

    final media = json['media'] as Map<String, dynamic>? ?? {};
    final episodes = <Episode>[];
    final eps = media['episodes'] as List? ?? [];
    for (final e in eps) {
      final num = e['number'] as int? ?? 0;
      episodes.add(Episode(numero: num, url: '$_baseUrl/media/$cleanSlug/$num', titulo: 'Episodio $num'));
    }
    episodes.sort((a, b) => a.numero.compareTo(b.numero));

    final genres = <String>[];
    final g = media['genres'] as List? ?? [];
    for (final genre in g) {
      genres.add(genre['name'] as String? ?? '');
    }

    return AnimeDetail(
      titulo: media['title'] as String? ?? '',
      sinopsis: media['synopsis'] as String? ?? '',
      imagen: _coverUrl(media['id']),
      estado: _mapStatus(media['status']),
      generos: genres,
      episodios: episodes,
    );
  }

  // ----------------------------------------------------------
  // 3. SERVIDORES (Por JSON corregido)
  // ----------------------------------------------------------
    Future<List<VideoServer>> getServers(String slug, int numero) async {
    final cleanSlug = _extractSlug(slug);
    final res = await _dio.get<String>('$_baseUrl/media/$cleanSlug/$numero', options: Options(responseType: ResponseType.plain));
    final json = _extractSveltekitData(res.data ?? '');
    if (json == null) return [];

    final embeds = json['embeds'] as Map<String, dynamic>? ?? {};
    final servers = <VideoServer>[];
    final lang = embeds.containsKey('SUB') ? 'SUB' : 'DUB';
    final list = (embeds[lang] as List?) ?? [];

    for (final e in list) {
      final server = (e['server'] as String?)?.trim() ?? '';
      String url = e['url'] as String? ?? '';
      if (url.isEmpty || server.isEmpty) continue;

      // 🔥 ARREGLAR EL ENLACE DE VIP
      if (server.toLowerCase() == 'vip' && url.contains('cdn.dotanborito.net/play/')) {
        final id = url.split('/').last; // Extraemos el hash de 32 caracteres
        if (id.length == 32) {
          url = 'https://cdn.dotanborito.net/m3u8/$id'; // Armamos el enlace directo
        }
      }

      servers.add(VideoServer(nombre: server, url: url));
    }
    return servers;
  }

  // ----------------------------------------------------------
  // 4. EPISODIOS RECIENTES (HTML)
  // ----------------------------------------------------------
  Future<List<RecentEpisode>> getLatestEpisodes() async {
    final res = await _dio.get<String>('$_baseUrl/hub', options: Options(responseType: ResponseType.plain));
    final doc = html_parser.parse(res.data ?? '');
    final out = <RecentEpisode>[];

    for (final article in doc.querySelectorAll('article.group\\/item')) {
      final link = article.querySelector('a[href^="/media/"]');
      if (link == null) continue;
      final href = link.attributes['href'] ?? '';
      final img = article.querySelector('img[src*="/thumbnails/"]');
      final imagen = img?.attributes['src'] ?? '';
      final titleDiv = article.querySelector('div.text-2xs');
      final titulo = titleDiv?.text.trim() ?? '';
      final fechaSpan = article.querySelector('span.from-soft');
      final fecha = fechaSpan?.text.trim() ?? '';

      if (titulo.isNotEmpty && href.isNotEmpty) {
        out.add(RecentEpisode(titulo: titulo, url: '$_baseUrl$href', imagen: imagen, fecha: fecha));
      }
    }
    return out;
  }

  // ----------------------------------------------------------
  // 5. SERIES RECIENTES (HTML)
  // ----------------------------------------------------------
  Future<List<RecentSerie>> getRecentSeries() async {
    final res = await _dio.get<String>('$_baseUrl/hub', options: Options(responseType: ResponseType.plain));
    final doc = html_parser.parse(res.data ?? '');
    final out = <RecentSerie>[];

    for (final article in doc.querySelectorAll('article')) {
      final h1 = article.querySelector('h1');
      if (h1 == null) continue;
      final link = article.querySelector('a[href^="/media/"]');
      if (link == null) continue;
      final href = link.attributes['href'] ?? '';
      final img = article.querySelector('img[src*="/backdrops/"]');
      final imagen = img?.attributes['src'] ?? '';

      out.add(RecentSerie(titulo: h1.text.trim(), url: '$_baseUrl$href', imagen: imagen));
    }
    return out;
  }

  // ----------------------------------------------------------
  // 6. EN EMISIÓN (Por JSON corregido)
  // ----------------------------------------------------------
  Future<List<AiringAnime>> getAiringAnimes({int page = 1}) async {
    final uri = Uri.parse('$_baseUrl/catalogo').replace(queryParameters: {'status': '2', if (page > 1) 'page': page.toString()});
    final res = await _dio.get<String>(uri.toString(), options: Options(responseType: ResponseType.plain));
    final json = _extractSveltekitData(res.data ?? '');
    if (json == null) return [];

    final results = json['results'] as List? ?? [];
    return results.map((e) {
      final slug = e['slug'] as String? ?? '';
      final cat = e['category'] as Map<String, dynamic>?;
      return AiringAnime(
        titulo: e['title'] as String? ?? '',
        url: '$_baseUrl/media/$slug',
        imagen: _coverUrl(e['id']),
        tipo: cat?['name'] as String? ?? '',
        anio: '',
      );
    }).toList();
  }

  // ----------------------------------------------------------
  // 7. FILTROS (Por JSON corregido)
  // ----------------------------------------------------------
  Future<List<FilterAnime>> getAnimesByFilter({
    String genero = 'false',
    String fecha = 'false',
    String letra = 'false',
    String categoria = 'false',
    int page = 1,
  }) async {
    final uri = Uri.parse('$_baseUrl/catalogo').replace(queryParameters: {
      if (genero != 'false') 'genre': genero,
      if (fecha != 'false') 'minYear': fecha,
      if (fecha != 'false') 'maxYear': fecha,
      if (letra != 'false') 'letter': letra,
      if (categoria != 'false') 'category': categoria,
      if (page > 1) 'page': page.toString(),
    });
    final res = await _dio.get<String>(uri.toString(), options: Options(responseType: ResponseType.plain));
    final json = _extractSveltekitData(res.data ?? '');
    if (json == null) return [];

    final results = json['results'] as List? ?? [];
    return results.map((e) {
      final slug = e['slug'] as String? ?? '';
      final cat = e['category'] as Map<String, dynamic>?;
      return FilterAnime(
        titulo: e['title'] as String? ?? '',
        url: '$_baseUrl/media/$slug',
        imagen: _coverUrl(e['id']),
        tipo: cat?['name'] as String? ?? '',
        anio: '',
      );
    }).toList();
  }
}