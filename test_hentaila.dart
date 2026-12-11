import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import 'dart:convert';

// ============================================================
// LÓGICA DE EXTRACCIÓN BLINDADA
// ============================================================
Map<String, dynamic>? extraerJsonSvelte(String html) {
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
  } catch (e) {
    print("⚠️ Error parseando JSON: $e");
  }
  return null;
}

void main() async {
  print('--- INICIANDO PRUEBAS DE HENTAILA ---');
  
  final dio = Dio(BaseOptions(
    headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/156.0.0.0 Safari/537.36',
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    },
    validateStatus: (s) => s != null && s < 500,
  ));

  // 1. PRUEBA DE BÚSQUEDA (HTML PARSING)
  print('\n[1] Probando BÚSQUEDA ("shachiku")...');
  try {
    final res = await dio.get<String>('https://hentaila.com/catalogo?search=shachiku');
    final html = res.data ?? '';
    
    final document = html_parser.parse(html);
    final articles = document.querySelectorAll('article.group\\/item');
    
    print('✅ Búsqueda exitosa. Resultados: ${articles.length}');
    if (articles.isNotEmpty) {
      final first = articles.first;
      final title = first.querySelector('h3')?.text.trim();
      final link = first.querySelector('a[href^="/media/"]')?.attributes['href'];
      print(' - Título: $title');
      print(' - Link: $link');
    }
  } catch (e) {
    print('❌ Error en búsqueda: $e');
  }

  // 2. PRUEBA DE DETALLE DEL ANIME (Shachiku)
  print('\n[2] Probando DETALLE ("shachiku-cinderella")...');
  try {
    final res = await dio.get<String>('https://hentaila.com/media/shachiku-cinderella');
    final data = extraerJsonSvelte(res.data ?? '');
    if (data != null && data.containsKey('media')) {
      final media = data['media'];
      print('✅ Detalle exitoso:');
      print(' - Título: ${media['title']}');
      print(' - Episodios: ${(media['episodes'] as List).length}');
    } else {
      print('❌ No se pudo extraer la info del anime.');
    }
  } catch (e) {
    print('❌ Error de red en detalle: $e');
  }

  // 3. PRUEBA DE SERVIDORES (Shachiku)
  print('\n[3] Probando SERVIDORES ("shachiku-cinderella", ep 1)...');
  try {
    final res = await dio.get<String>('https://hentaila.com/media/shachiku-cinderella/1');
    final data = extraerJsonSvelte(res.data ?? '');
    if (data != null && data.containsKey('embeds')) {
      final embeds = data['embeds'];
      final servers = embeds['SUB'] as List? ?? [];
      print('✅ Servidores encontrados: ${servers.length}');
    } else {
      print('❌ No se encontraron servidores.');
    }
  } catch (e) {
    print('❌ Error de red en servidores: $e');
  }

  // 4. PRUEBA DE DETALLE ESPECÍFICO (Natsuzuma) - EL PROBLEMA
  print('\n[4] Probando DETALLE de "natsuzuma"...');
  try {
    final res = await dio.get<String>('https://hentaila.com/media/natsuzuma');
    final html = res.data ?? '';
    
    print('Tamaño del HTML: ${html.length}');
    print('¿Tiene kit.start? -> ${html.contains('kit.start')}');
    print('¿Tiene data: [null,? -> ${html.contains('data: [null,')}');
    print('¿Tiene form:? -> ${html.contains('form:')}');
    
    final startIdx = html.indexOf('kit.start(app, element, {');
    if (startIdx != -1) {
      final sub = html.substring(startIdx);
      final dataStart = sub.indexOf('data: [null,');
      if (dataStart != -1) {
        print('\n--- FRAGMENTO DEL JSON ---');
        print(sub.substring(dataStart, dataStart + 200));
      } else {
        print('\n--- FRAGMENTO DEL SCRIPT (sin data: [null,) ---');
        print(sub.substring(0, 300));
      }
    } else {
      print('❌ No se encontró kit.start. ¿El sitio bloqueó la petición?');
    }
  } catch (e) {
    print('❌ Error de red en natsuzuma: $e');
  }

  print('\n--- PRUEBAS TERMINADAS ---');
}