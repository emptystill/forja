import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../version.dart';

/// Una versión nueva publicada en GitHub Releases.
class UpdateInfo {
  const UpdateInfo({required this.version, required this.notes, required this.assetUrl, required this.size, this.sha256});
  final String version;
  final String notes;
  final String assetUrl;
  final int size;

  /// Huella SHA-256 que publica GitHub para el archivo.
  final String? sha256;
}

/// Busca, descarga e instala actualizaciones desde github.com/emptystill/forja.
///
/// Solo consulta la API pública de GitHub: no envía ningún dato tuyo.
class Updater extends ChangeNotifier {
  Updater._();
  static final instance = Updater._();

  static const repo = 'emptystill/forja';
  static const releasesUrl = 'https://github.com/$repo/releases/latest';
  static const _api = 'https://api.github.com/repos/$repo/releases/latest';
  static const _channel = MethodChannel('forja/update');

  bool checking = false;
  bool checked = false;
  UpdateInfo? available;
  double? progress; // descargando: 0–1 (null = tamaño desconocido)
  bool downloading = false;
  String? error;

  /// ¿Es [a] una versión más nueva que [b]? ("1.10.0" > "1.9.3"; acepta "forja-v1.0.1").
  static bool isNewer(String a, String b) {
    List<int> parse(String v) => v.replaceFirst(RegExp(r'^(forja-)?v'), '').split('+').first.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final x = parse(a), y = parse(b);
    for (var i = 0; i < 3; i++) {
      final xi = i < x.length ? x[i] : 0, yi = i < y.length ? y[i] : 0;
      if (xi != yi) return xi > yi;
    }
    return false;
  }

  /// Quita el formato Markdown más común de las notas.
  static String plainNotes(String md) => const LineSplitter()
      .convert(md)
      .map((l) => l
          .replaceAll(RegExp(r'^#+\s*'), '')
          .replaceAll('**', '')
          .replaceAll('`', '')
          .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m[1]!)
          .replaceFirst(RegExp(r'^\s*[-*]\s+'), '• '))
      .join('\n')
      .trim();

  /// Consulta GitHub. Con [quiet] no muestra errores (la comprobación al abrir la app).
  Future<void> check({bool quiet = false}) async {
    if (checking || downloading || !Platform.isAndroid) return;
    checking = true;
    error = null;
    notifyListeners();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(_api));
      req.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'Forja-App');
      final res = await req.close().timeout(const Duration(seconds: 20));
      final body = await res.transform(utf8.decoder).join();
      available = null;
      if (res.statusCode == 200) {
        final data = jsonDecode(body) as Map<String, dynamic>;
        final version = (data['tag_name'] as String? ?? '').replaceFirst(RegExp(r'^(forja-)?v'), '');
        if (data['draft'] != true && data['prerelease'] != true && isNewer(version, kVersion)) {
          for (final a in (data['assets'] as List? ?? const []).cast<Map<String, dynamic>>()) {
            final name = a['name'] as String? ?? '';
            if (!name.startsWith('Forja-') || !name.endsWith('.apk')) continue;
            final digest = a['digest'] as String?;
            available = UpdateInfo(
              version: version,
              notes: plainNotes(data['body'] as String? ?? ''),
              assetUrl: a['browser_download_url'] as String,
              size: (a['size'] as num?)?.toInt() ?? 0,
              sha256: digest != null && digest.startsWith('sha256:') ? digest.substring(7).toLowerCase() : null,
            );
            break;
          }
        }
      } else if (res.statusCode != 404) {
        throw HttpException('GitHub respondió ${res.statusCode}');
      }
      checked = true;
    } catch (_) {
      if (!quiet) error = 'No se pudo comprobar. Revisa tu conexión a internet.';
    } finally {
      client.close(force: true);
      checking = false;
      notifyListeners();
    }
  }

  /// Descarga el APK, comprueba su huella y abre el instalador de Android.
  /// Devuelve un mensaje para mostrar, o null si el instalador se abrió.
  Future<String?> install() async {
    final info = available;
    if (info == null || downloading) return null;
    if (await _channel.invokeMethod<bool>('canInstall') != true) {
      await _channel.invokeMethod('openInstallSettings');
      return 'Activa "Permitir de esta fuente" para Forja y vuelve a tocar Actualizar.';
    }
    downloading = true;
    progress = 0;
    error = null;
    notifyListeners();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final dir = Directory('${Directory.systemTemp.path}/forja-update');
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);
      final file = File('${dir.path}/Forja-${info.version}.apk');
      final req = await client.getUrl(Uri.parse(info.assetUrl));
      req.headers.set(HttpHeaders.userAgentHeader, 'Forja-App');
      final res = await req.close();
      if (res.statusCode != 200) throw HttpException('La descarga falló (${res.statusCode})');
      final total = res.contentLength > 0 ? res.contentLength : info.size;
      final sink = file.openWrite();
      final hashOut = AccumulatorSink<Digest>();
      final hasher = sha256.startChunkedConversion(hashOut);
      var received = 0, lastShown = 0.0;
      try {
        await for (final chunk in res) {
          hasher.add(chunk);
          sink.add(chunk);
          received += chunk.length;
          final p = total > 0 ? received / total : null;
          if (p == null || p - lastShown >= 0.01) {
            lastShown = p ?? 0;
            progress = p;
            notifyListeners();
          }
        }
      } finally {
        await sink.close();
        hasher.close();
      }
      if (total > 0 && received != total) throw const FileSystemException('La descarga quedó incompleta');
      if (info.sha256 != null && hashOut.events.single.toString() != info.sha256) {
        file.deleteSync();
        throw const FileSystemException('El archivo descargado no coincide con el publicado');
      }
      await _channel.invokeMethod('install', {'path': file.path});
      return null;
    } on PlatformException catch (e) {
      error = 'No se pudo abrir el instalador: ${e.message}';
      return error;
    } catch (e) {
      error = e is FileSystemException ? e.message : 'La descarga falló. Revisa tu conexión e inténtalo otra vez.';
      return error;
    } finally {
      client.close(force: true);
      downloading = false;
      progress = null;
      notifyListeners();
    }
  }
}

/// Guarda lo que produce el conversor de la huella (el de package:convert, sin añadir la dependencia).
class AccumulatorSink<T> implements Sink<T> {
  final events = <T>[];
  @override
  void add(T event) => events.add(event);
  @override
  void close() {}
}
