import 'package:hentaila_plugin/hentaila_source.dart';
import 'hentaila_plugin.dart' as raw;

// Dentro de PluginRegistry([...]):
final PluginRegistry pluginRegistry = PluginRegistry([
  LatanimeSource(),
  AnimeAV1Source(),
  JKAnimeSource(),
  CuevaваSource(),
  PelisPlusHDSource(),
  AnimedLatinoSource(),
  TioAnimeSource(),
  HentailaSource(),   // ← AGREGAR AQUÍ
]);