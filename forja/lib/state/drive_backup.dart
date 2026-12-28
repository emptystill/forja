import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../logic/training.dart';
import 'store.dart';

/// Una copia guardada en Drive.
class DriveFile {
  const DriveFile(this.id, this.name, this.created, this.size);
  final String id;
  final String name;
  final DateTime? created;
  final int size;
}

/// Copias de seguridad en Google Drive, en la carpeta "Forja - copias de seguridad".
///
/// Usa el permiso `drive.file`: Forja solo ve los archivos que ella misma crea,
/// nunca el resto de tu Drive. El estado (cuenta, carpeta, última copia) se guarda
/// en `s['drive']`, que no viaja dentro de las copias.
class DriveBackup extends ChangeNotifier {
  DriveBackup._();
  static final instance = DriveBackup._();

  static const _scopes = ['https://www.googleapis.com/auth/drive.file'];
  static const folderName = 'Forja - copias de seguridad';
  static const keep = 10; // copias que se conservan; las más viejas se borran

  bool busy = false;
  String? error;
  bool needsReconnect = false;
  bool _initialized = false;

  Map<String, dynamic>? _info(Store store) => (store.s['drive'] as Map?)?.cast<String, dynamic>();
  bool connected(Store store) => _info(store) != null;
  String? email(Store store) => _info(store)?['email'] as String?;
  int? lastTs(Store store) => (_info(store)?['last'] as num?)?.toInt();

  Future<void> _init() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize();
    _initialized = true;
  }

  /// Cliente de Drive con un token vigente. Con [interactive] puede mostrar la
  /// pantalla de Google (elegir cuenta y dar permiso); sin él, devuelve null si hace falta.
  Future<drive.DriveApi?> _api({required bool interactive}) async {
    await _init();
    final client = GoogleSignIn.instance.authorizationClient;
    final authz = interactive ? await client.authorizeScopes(_scopes) : await client.authorizationForScopes(_scopes);
    if (authz == null) return null;
    return drive.DriveApi(_Bearer(authz.accessToken));
  }

  Future<T?> _run<T>(Future<T?> Function() job) async {
    if (busy) return null;
    busy = true;
    error = null;
    notifyListeners();
    try {
      return await job();
    } on GoogleSignInException catch (e) {
      error = e.code == GoogleSignInExceptionCode.canceled ? null : 'Google no dio permiso (${e.code.name}).';
      return null;
    } on SocketException {
      error = 'Sin conexión a internet.';
      return null;
    } on drive.DetailedApiRequestError catch (e) {
      if (e.status == 401 || e.status == 403) needsReconnect = true;
      error = 'Drive respondió ${e.status}: ${e.message ?? ''}';
      return null;
    } catch (e) {
      error = 'No se pudo completar: $e';
      return null;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Conecta tu cuenta, crea la carpeta y sube la primera copia.
  Future<bool> connect(Store store) async {
    final ok = await _run<bool>(() async {
      final api = await _api(interactive: true);
      if (api == null) return false;
      final about = await api.about.get($fields: 'user(emailAddress)');
      final folder = await _folder(api);
      store.s['drive'] = {'email': about.user?.emailAddress ?? '', 'folder': folder, 'last': null};
      needsReconnect = false;
      await _upload(api, store);
      return true;
    });
    return ok == true;
  }

  /// Olvida la cuenta en este teléfono (las copias quedan en tu Drive).
  Future<void> disconnect(Store store) async {
    store.s.remove('drive');
    store.changed();
    needsReconnect = false;
    try {
      await _init();
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}
    notifyListeners();
  }

  /// Sube una copia ahora. Con [interactive] puede volver a pedir permiso si caducó.
  Future<bool> backupNow(Store store, {bool interactive = true}) async {
    if (!connected(store)) return false;
    final ok = await _run<bool>(() async {
      final api = await _api(interactive: interactive);
      if (api == null) {
        needsReconnect = true;
        return false;
      }
      needsReconnect = false;
      await _upload(api, store);
      return true;
    });
    return ok == true;
  }

  /// Copia automática: después de entrenar, o al abrir la app si la última tiene más de 3 días.
  Future<void> auto(Store store, {bool afterWorkout = false}) async {
    if (!connected(store) || !Platform.isAndroid) return;
    final last = lastTs(store);
    final old = last == null || DateTime.now().millisecondsSinceEpoch - last > const Duration(days: 3).inMilliseconds;
    if (afterWorkout || old) await backupNow(store, interactive: false);
  }

  /// Las copias que hay en la carpeta, de la más nueva a la más vieja.
  Future<List<DriveFile>?> list(Store store) => _run(() async {
        final api = await _api(interactive: true);
        if (api == null) return null;
        final folder = await _folder(api, store: store);
        final r = await api.files.list(
          q: "'$folder' in parents and trashed = false",
          orderBy: 'createdTime desc',
          $fields: 'files(id,name,createdTime,size)',
          pageSize: 50,
        );
        return [for (final f in r.files ?? const <drive.File>[]) DriveFile(f.id!, f.name ?? '', f.createdTime?.toLocal(), int.tryParse(f.size ?? '') ?? 0)];
      });

  /// Descarga el texto de una copia para restaurarla.
  Future<String?> download(DriveFile f) => _run(() async {
        final api = await _api(interactive: true);
        if (api == null) return null;
        final media = await api.files.get(f.id, downloadOptions: drive.DownloadOptions.fullMedia) as drive.Media;
        final bytes = <int>[];
        await for (final chunk in media.stream) {
          bytes.addAll(chunk);
        }
        return utf8.decode(bytes);
      });

  /// La carpeta de Forja (la crea si no existe, o si la borraste).
  Future<String> _folder(drive.DriveApi api, {Store? store}) async {
    final known = store == null ? null : _info(store)?['folder'] as String?;
    if (known != null) {
      try {
        final f = await api.files.get(known, $fields: 'id,trashed') as drive.File;
        if (f.trashed != true) return known;
      } catch (_) {}
    }
    final r = await api.files.list(
      q: "mimeType = 'application/vnd.google-apps.folder' and name = '$folderName' and trashed = false",
      $fields: 'files(id)',
    );
    final found = r.files?.firstOrNull?.id;
    final id = found ??
        (await api.files.create(drive.File(name: folderName, mimeType: 'application/vnd.google-apps.folder'), $fields: 'id')).id!;
    if (store != null && _info(store) != null) store.s['drive'] = {..._info(store)!, 'folder': id};
    return id;
  }

  Future<void> _upload(drive.DriveApi api, Store store) async {
    final folder = await _folder(api, store: store);
    final bytes = utf8.encode(await store.exportJson());
    final now = DateTime.now();
    final hhmm = '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    await api.files.create(
      drive.File(name: 'forja-copia-${todayIso()}-$hhmm.json', parents: [folder], mimeType: 'application/json'),
      uploadMedia: drive.Media(Stream.value(bytes), bytes.length, contentType: 'application/json'),
      $fields: 'id',
    );
    // Conserva solo las últimas copias
    final r = await api.files.list(q: "'$folder' in parents and trashed = false", orderBy: 'createdTime desc', $fields: 'files(id)', pageSize: 100);
    for (final old in (r.files ?? const <drive.File>[]).skip(keep)) {
      try {
        await api.files.delete(old.id!);
      } catch (_) {}
    }
    store.s['drive'] = {..._info(store)!, 'last': now.millisecondsSinceEpoch};
    store.changed();
  }
}

/// Cliente HTTP que añade el token de Google a cada petición.
class _Bearer extends http.BaseClient {
  _Bearer(this.token);
  final String token;
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $token';
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
