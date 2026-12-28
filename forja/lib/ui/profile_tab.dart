import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../logic/plan.dart';
import '../logic/training.dart';
import '../state/drive_backup.dart';
import '../state/store.dart';
import '../state/updater.dart';
import '../version.dart';
import 'common.dart';

/// Copia de seguridad: guardar en el teléfono, compartir y restaurar.
class Backup {
  static String fileName() => 'forja-copia-${todayIso()}.json';

  /// Guarda la copia donde el usuario elija (Descargas, Drive…).
  static Future<void> saveToPhone(BuildContext context, Store store) async {
    try {
      final json = await store.exportJson();
      final uri = await FilePicker.saveFile(fileName: fileName(), bytes: Uint8List.fromList(utf8.encode(json)), mimeType: 'application/json');
      if (context.mounted) toast(context, uri == null ? 'No se guardó la copia' : '💾 Copia guardada');
    } catch (_) {
      if (context.mounted) toast(context, 'No se pudo guardar la copia');
    }
  }

  /// Comparte la copia (WhatsApp, correo, Drive…).
  static Future<void> share(BuildContext context, Store store) async {
    try {
      final json = await store.exportJson();
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/${fileName()}');
      await f.writeAsString(json, flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'application/json')], title: 'Copia de Forja'));
    } catch (_) {
      if (context.mounted) toast(context, 'No se pudo compartir la copia');
    }
  }

  /// Restaura una copia de Forja o de Mi Rutina (la versión web).
  static Future<bool> restore(BuildContext context, Store store) async {
    final files = await FilePicker.pickFiles(dialogTitle: 'Elige la copia');
    if (files.isEmpty) return false;
    String text;
    try {
      text = utf8.decode(await files.first.readAsBytes());
    } catch (_) {
      if (context.mounted) toast(context, 'El archivo no es una copia válida');
      return false;
    }
    if (!context.mounted) return false;
    return restoreText(context, store, text);
  }

  /// Pide confirmación y aplica una copia (de un archivo o de Drive).
  static Future<bool> restoreText(BuildContext context, Store store, String text) async {
    final b = Store.parseBackup(text);
    if (b == null) {
      if (context.mounted) toast(context, 'El archivo no es una copia válida');
      return false;
    }
    if (!context.mounted) return false;
    final when = b.created != null && b.created!.length >= 10 ? fmtDate(b.created!.substring(0, 10)) : null;
    final n = (b.state['history'] as List?)?.length ?? 0;
    final ok = await confirm(
      context,
      '¿Restaurar esta copia${when != null ? ' del $when' : ''}? Tiene $n entrenamientos${b.photos != null ? ' y ${b.photos!.length} fotos' : ''}.${store.profile != null ? ' Reemplazará los datos actuales de este teléfono.' : ''}',
      ok: 'Restaurar',
    );
    if (!ok) return false;
    final failed = await store.restore(b);
    if (context.mounted) toast(context, failed > 0 ? '✅ Copia restaurada ($failed fotos no se pudieron leer)' : '✅ Copia restaurada');
    return true;
  }
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, required this.store, required this.onEditProfile});
  final Store store;
  final VoidCallback onEditProfile;

  @override
  Widget build(BuildContext context) {
    final p = store.profile!;
    final lb = store.lastBackup;
    String num(double v) => fmtNum(v, v % 1 == 0 ? 0 : 1);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 110),
      children: [
        Panel(
          onTap: onEditProfile,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: kGrad),
                child: Text(p.nombre.isNotEmpty ? p.nombre[0].toUpperCase() : '💪', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.nombre.isNotEmpty ? p.nombre : 'Tu perfil', style: kH3),
                  Text('${p.sexo == 'hombre' ? 'Hombre' : 'Mujer'} · ${num(p.edad)} años · ${num(p.altura)} cm · ${num(p.peso)} kg', style: kMutedSmall),
                ]),
              ),
              Icon(Icons.edit_outlined, color: kMuted),
            ]),
            SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              Tag(kLabels['objetivo']![p.objetivo] ?? p.objetivo),
              Tag(kLabels['nivel']![p.nivel]!, color: kCyan),
              Tag('${p.dias} días', color: kCyan),
              Tag('${p.duracion >= 75 ? '75+' : p.duracion} min', color: kCyan),
              Tag(p.placesText(kLabels['lugar']!), color: kCyan),
              if (p.lesiones.isNotEmpty) Tag('Cuidado: ${p.lesiones.join(', ')}', color: kWarn),
            ]),
          ]),
        ),
        SoftButton(icon: Icons.edit_outlined, label: 'Editar perfil y plan', onPressed: onEditProfile),
        SectionTitle('💾 Copia de seguridad'),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            RichB(
                'Tus datos (perfil, entrenamientos, pesos, medidas y fotos) se guardan <b>solo en este teléfono</b>. Si lo cambias o desinstalas la app, se pierden.'),
            SizedBox(height: 6),
            const RichB('Guarda una copia en <b>Google Drive</b>, en tu correo o envíatela por <b>WhatsApp</b>. Sirve también en la versión web de Mi Rutina.'),
            SizedBox(height: 8),
            Text(lb != null ? '✓ Última copia: ${fmtDate(tsIso(lb))}' : '⚠️ Aún no has hecho ninguna copia.',
                style: TextStyle(color: lb != null ? kOk : kWarn, fontWeight: FontWeight.w600, fontSize: 13.5)),
            SizedBox(height: 12),
            GradButton(icon: Icons.save_alt, label: 'Guardar copia en el teléfono', onPressed: () => Backup.saveToPhone(context, store)),
            SizedBox(height: 8),
            const SizedBox(height: 4),
            DriveCard(store: store),
            const SizedBox(height: 12),
            Text('Otras formas', style: kMutedSmall),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: SoftButton(icon: Icons.share, label: 'Compartir', onPressed: () => Backup.share(context, store))),
              SizedBox(width: 8),
              Expanded(child: SoftButton(icon: Icons.folder_open, label: 'Restaurar', onPressed: () => Backup.restore(context, store))),
            ]),
          ]),
        ),
        SectionTitle('🎨 Apariencia'),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Seg<String>(
              options: const [('auto', 'Automático'), ('light', 'Claro'), ('dark', 'Oscuro')],
              value: store.themeMode,
              onChanged: (v) => store.setPref('theme', v),
            ),
            const SizedBox(height: 8),
            Text('Automático sigue el modo del teléfono.', style: kMutedSmall),
          ]),
        ),
        SectionTitle('🔄 Actualizaciones'),
        UpdateCard(),
        const SectionTitle('Tus datos'),
        SoftButton(
          danger: true,
          icon: Icons.delete_forever_outlined,
          label: 'Borrar todos mis datos',
          onPressed: () async {
            if (await confirm(context, '¿Seguro? Se borrará tu perfil, historial, pesos y fotos. No se puede deshacer.', ok: 'Borrar todo', danger: true)) {
              await store.resetAll();
            }
          },
        ),
        const SizedBox(height: 24),
        Text(
          'Forja da recomendaciones generales y no sustituye a un médico, nutricionista o entrenador. Si tienes una condición médica, consulta antes de empezar.\n\n'
          'Fotos de ejercicios: free-exercise-db (dominio público).\nVersión $kVersion',
          style: kMutedSmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Versión instalada y, si la hay, la nueva para descargar e instalar.
class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context) {
    final u = Updater.instance;
    return ListenableBuilder(
      listenable: u,
      builder: (context, _) {
        final info = u.available;
        return Panel(
          border: info != null ? kAccent.withValues(alpha: .6) : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (info == null) ...[
              Text('Tienes la versión $kVersion.', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                u.checking ? 'Buscando…' : (u.checked ? '✓ Es la más reciente.' : 'Forja revisa sola si hay una versión nueva cada vez que la abres.'),
                style: TextStyle(color: u.checked && !u.checking ? kOk : kMuted, fontSize: 13.5),
              ),
              const SizedBox(height: 12),
              SoftButton(icon: Icons.refresh, label: 'Buscar actualización', onPressed: u.checking ? null : () => u.check()),
            ] else ...[
              Text('Hay una versión nueva: ${info.version}', style: kH3),
              Text('Tienes la $kVersion. Tus datos se conservan al actualizar.', style: kMutedSmall),
              if (info.notes.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(info.notes, style: kSmall),
              ],
              const SizedBox(height: 12),
              if (u.downloading) ...[
                LinearProgressIndicator(value: u.progress, minHeight: 6, borderRadius: BorderRadius.circular(3)),
                const SizedBox(height: 6),
                Text(u.progress == null ? 'Descargando…' : 'Descargando… ${(u.progress! * 100).round()} %', style: kMutedSmall),
              ] else
                GradButton(
                  icon: Icons.system_update,
                  label: 'Actualizar (${(info.size / 1048576).round()} MB)',
                  onPressed: () async {
                    final msg = await u.install();
                    if (msg != null && context.mounted) toast(context, msg);
                  },
                ),
            ],
            if (u.error != null) ...[
              const SizedBox(height: 8),
              Text(u.error!, style: TextStyle(color: kWarn, fontSize: 13.5)),
            ],
          ]),
        );
      },
    );
  }
}

/// Copias automáticas en Google Drive.
class DriveCard extends StatelessWidget {
  const DriveCard({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final d = DriveBackup.instance;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) {
        final on = d.connected(store);
        final last = d.lastTs(store);
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: kSurface2, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.add_to_drive, color: kAccent),
              const SizedBox(width: 8),
              Expanded(child: Text('Google Drive', style: kH3)),
              if (d.busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            ]),
            const SizedBox(height: 6),
            if (!on) ...[
              RichB('Forja guarda una copia en tu Drive <b>después de cada entrenamiento</b>, con fotos incluidas. Solo ve su propia carpeta, nada más de tu Drive.'),
              const SizedBox(height: 10),
              SoftButton(icon: Icons.link, label: 'Conectar con Google Drive', onPressed: d.busy ? null : () => _connect(context)),
            ] else ...[
              Text(d.email(store)?.isNotEmpty == true ? 'Conectado: ${d.email(store)}' : 'Conectado', style: kSmall),
              Text(
                last != null ? '✓ Última copia en Drive: ${fmtDate(tsIso(last))} · ${_hhmm(last)}' : 'Aún no hay copias en Drive.',
                style: TextStyle(color: last != null ? kOk : kMuted, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              if (d.needsReconnect)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Google pide confirmar el permiso otra vez: toca "Guardar ahora".', style: TextStyle(color: kWarn, fontSize: 13)),
                ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: SoftButton(
                    icon: Icons.cloud_upload_outlined,
                    label: 'Guardar ahora',
                    onPressed: d.busy
                        ? null
                        : () async {
                            final ok = await d.backupNow(store);
                            if (context.mounted) toast(context, ok ? '☁️ Copia guardada en Drive' : (d.error ?? 'No se pudo guardar'));
                          },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: SoftButton(icon: Icons.cloud_download_outlined, label: 'Restaurar', onPressed: d.busy ? null : () => _restore(context))),
              ]),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: d.busy ? null : () => _disconnect(context), child: Text('Desconectar', style: TextStyle(color: kMuted))),
              ),
            ],
            if (d.error != null) Text(d.error!, style: TextStyle(color: kWarn, fontSize: 13)),
          ]),
        );
      },
    );
  }

  static String _hhmm(int ts) {
    final t = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _connect(BuildContext context) async {
    final ok = await DriveBackup.instance.connect(store);
    if (context.mounted && ok) toast(context, '☁️ Conectado. Ya hay una copia en tu Drive.');
  }

  Future<void> _disconnect(BuildContext context) async {
    if (!await confirm(context, '¿Desconectar Google Drive? Las copias que ya están en tu Drive no se borran.', ok: 'Desconectar')) return;
    await DriveBackup.instance.disconnect(store);
  }

  Future<void> _restore(BuildContext context) async {
    final files = await DriveBackup.instance.list(store);
    if (files == null || !context.mounted) return;
    if (files.isEmpty) {
      toast(context, 'Aún no hay copias en la carpeta de Drive');
      return;
    }
    final pick = await showModalBottomSheet<DriveFile>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Elige la copia', style: kH3)),
          for (final f in files)
            ListTile(
              leading: Icon(Icons.description_outlined, color: kAccent),
              title: Text(f.created != null ? '${fmtDate(isoOf(f.created!))} · ${_hhmm(f.created!.millisecondsSinceEpoch)}' : f.name),
              subtitle: Text('${(f.size / 1048576).toStringAsFixed(1)} MB', style: kMutedSmall),
              onTap: () => Navigator.pop(c, f),
            ),
        ]),
      ),
    );
    if (pick == null) return;
    final text = await DriveBackup.instance.download(pick);
    if (text == null || !context.mounted) return;
    await Backup.restoreText(context, store, text);
  }
}
