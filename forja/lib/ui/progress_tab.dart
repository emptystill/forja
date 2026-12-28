import 'dart:math' as math;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/training.dart';
import '../state/store.dart';
import 'chart.dart';
import 'common.dart';

class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key, required this.store, required this.onBackup});
  final Store store;
  final VoidCallback onBackup;

  @override
  State<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<ProgressTab> {
  Store get store => widget.store;
  int calOffset = 0;
  final _kg = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final w = store.weights;
    final h = store.history;
    final first = w.isEmpty ? null : w.first, last = w.isEmpty ? null : w.last;
    final diff = first != null && last != null ? last.$2 - first.$2 : 0.0;
    int since(int days) => h.where((x) => x.date.isNotEmpty && DateTime.now().difference(dateOf(x.date)).inHours / 24 <= days).length;
    final perWeek = store.profile?.dias ?? 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      children: [
        ?_backupReminder(),
        _calendar(),
        ?_weekCard(),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Registrar peso de hoy', style: kH3),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _kg,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(hintText: last != null ? kgFmt(last.$2) : 'kg', suffixText: 'kg'),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 120,
                child: GradButton(
                  label: 'Guardar',
                  onPressed: () {
                    final kg = double.tryParse(_kg.text.replaceAll(',', '.'));
                    if (kg == null || kg < 30 || kg > 300) {
                      toast(context, 'Introduce un peso válido');
                      return;
                    }
                    store.logWeight(kg);
                    _kg.clear();
                    FocusScope.of(context).unfocus();
                    toast(context, 'Peso registrado. Tus calorías se han recalculado.');
                  },
                ),
              ),
            ]),
            const SizedBox(height: 8),
            const Text(
                'Pésate en ayunas, después de ir al baño. Fíjate en la tendencia de varias semanas, no en un día suelto: el peso varía 1–2 kg por agua y comida.',
                style: kMutedSmall),
          ]),
        ),
        StatGrid([
          Stat(k: 'Sesiones (7 días)', v: '${since(7)}', unit: '/ $perWeek'),
          Stat(k: 'Sesiones (30 días)', v: '${since(30)}'),
          Stat(k: 'Peso actual', v: last != null ? fmtNum(last.$2, 1) : '—', unit: 'kg'),
          Stat(
            k: 'Cambio total',
            v: w.length > 1 ? '${diff > 0 ? '+' : ''}${fmtNum(diff, 1)}' : '—',
            unit: 'kg',
            valueColor: diff > 0 ? kWarn : diff < 0 ? kOk : null,
          ),
        ]),
        const SectionTitle('💪 Tu fuerza'),
        _strength(),
        if (w.length > 1) ...[
          const SectionTitle('Peso corporal'),
          Panel(child: LineChart(points: [for (final x in w) (dateOf(x.$1).millisecondsSinceEpoch, x.$2)], unit: 'kg')),
        ],
        const SectionTitle('📏 Medidas'),
        _MeasuresCard(store: store),
        const SectionTitle('📸 Fotos de progreso'),
        _PhotosCard(store: store),
        const SectionTitle('🏅 Medallas'),
        _medals(),
        const SectionTitle('Historial de peso'),
        Panel(
          child: w.isEmpty
              ? const Text('Aún no hay registros.', style: kMutedSmall)
              : Column(children: [
                  for (var i = w.length - 1; i >= math.max(0, w.length - 20); i--)
                    _row(fmtDate(w[i].$1), '${fmtNum(w[i].$2, 1)} kg', i > 0 && w[i].$2 != w[i - 1].$2 ? w[i].$2 - w[i - 1].$2 : null),
                ]),
        ),
        const SectionTitle('Sesiones completadas'),
        Panel(
          child: h.isEmpty
              ? const Text('Cuando termines tu primera sesión aparecerá aquí.', style: kMutedSmall)
              : Column(children: [
                  for (final x in h.reversed.take(15))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        Expanded(child: Text(fmtDate(x.date), style: kSmall)),
                        Flexible(
                          flex: 2,
                          child: Text(
                            '${x.name} · ${x.sets != 0 ? '${x.sets} series${x.min != 0 ? ' · ${x.min} min' : ''}' : '${x.done}/${x.total}'}${x.week != null ? ' · C${x.block + 1}S${x.week}' : ''}',
                            textAlign: TextAlign.right,
                            style: kMutedSmall,
                          ),
                        ),
                      ]),
                    ),
                ]),
        ),
      ],
    );
  }

  Widget _row(String a, String b, double? d) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(a, style: kSmall)),
          Text.rich(TextSpan(children: [
            TextSpan(text: b, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (d != null) TextSpan(text: '  (${d > 0 ? '+' : ''}${fmtNum(d, 1)})', style: TextStyle(fontSize: 12, color: d > 0 ? kWarn : kOk)),
          ])),
        ]),
      );

  Widget? _backupReminder() {
    final lb = store.lastBackup;
    final days = lb != null ? daysSince(lb) : null;
    final snooze = (store.s['backupSnooze'] as num?)?.toInt();
    if (store.history.length < 3 || (days != null && days < 30) || (snooze != null && daysSince(snooze) < 14)) return null;
    return Panel(
      border: kWarn.withValues(alpha: .4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('💾 Haz una copia de seguridad', style: kH3),
        const SizedBox(height: 6),
        Text(
            '${lb != null ? 'Tu última copia es de hace $days días.' : 'Llevas ${store.history.length} entrenamientos registrados y aún no tienes copia.'} Si cambias de teléfono o se borran los datos, la necesitarás para no perder tu progreso.',
            style: kSmall),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: GradButton(label: '💾 Guardar copia', onPressed: widget.onBackup)),
          const SizedBox(width: 8),
          Expanded(child: SoftButton(label: 'Más tarde', onPressed: () => store.setPref('backupSnooze', DateTime.now().millisecondsSinceEpoch))),
        ]),
      ]),
    );
  }

  Widget _calendar() {
    final s = store.streak();
    final now = DateTime.now();
    final base = DateTime(now.year, now.month + calOffset, 1);
    final days = DateTime(base.year, base.month + 1, 0).day;
    final lead = (base.weekday + 6) % 7;
    final byDate = <String, List<String>>{};
    for (final x in store.history) {
      (byDate[x.date] ??= []).add(x.name);
    }
    final monthKey = '${base.year}-${base.month.toString().padLeft(2, '0')}';
    final monthSessions = store.history.where((x) => x.date.startsWith(monthKey)).toList();
    final mins = monthSessions.fold<int>(0, (a, x) => a + x.min);
    final today = todayIso();
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('🔥', style: TextStyle(fontSize: 40, color: s.streak > 0 ? null : const Color(0x66FFFFFF))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s.streak} ${s.streak == 1 ? 'semana' : 'semanas'}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              Text('${s.streak > 0 ? 'seguidas cumpliendo tu meta' : 'Cumple tu meta esta semana para empezar tu racha'} · récord: ${s.best}', style: kMutedSmall),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text('Esta semana: ${s.thisWeek} de ${s.goal} sesiones ${s.thisWeek >= s.goal ? '✅' : ''}', style: kSmall)),
          for (var i = 0; i < s.goal; i++)
            Container(
              width: 12,
              height: 12,
              margin: const EdgeInsets.only(left: 5),
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: i < s.thisWeek ? kGrad : null, color: i < s.thisWeek ? null : kSurface2),
            ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          IconButton(onPressed: () => setState(() => calOffset--), icon: const Icon(Icons.chevron_left), tooltip: 'Mes anterior'),
          Expanded(child: Text('${cap(kMonthNames[base.month - 1])} de ${base.year}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700))),
          IconButton(onPressed: calOffset >= 0 ? null : () => setState(() => calOffset++), icon: const Icon(Icons.chevron_right), tooltip: 'Mes siguiente'),
        ]),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (final d in const ['L', 'M', 'X', 'J', 'V', 'S', 'D']) Center(child: Text(d, style: kMutedSmall)),
            for (var i = 0; i < lead; i++) const SizedBox.shrink(),
            for (var d = 1; d <= days; d++)
              Builder(builder: (context) {
                final iso = '$monthKey-${d.toString().padLeft(2, '0')}';
                final on = byDate[iso] != null;
                final cell = Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: on ? kGradBtn : null,
                    borderRadius: BorderRadius.circular(10),
                    border: iso == today ? Border.all(color: kCyan, width: 1.5) : null,
                  ),
                  child: Text('$d', style: TextStyle(fontWeight: on ? FontWeight.w800 : FontWeight.w500, color: on ? Colors.white : kMuted)),
                );
                return on ? Tooltip(message: byDate[iso]!.join(', '), triggerMode: TooltipTriggerMode.tap, child: cell) : cell;
              }),
          ],
        ),
        const SizedBox(height: 8),
        Center(
          child: Text('${monthSessions.length} ${monthSessions.length == 1 ? 'sesión' : 'sesiones'} este mes${mins > 0 ? ' · $mins min entrenando' : ''}', style: kMutedSmall),
        ),
      ]),
    );
  }

  Widget? _weekCard() {
    final h = store.history;
    if (h.isEmpty) return null;
    final goal = store.profile?.dias ?? 3;
    final mon = mondayOf(DateTime.now());
    final prev = DateTime(mon.year, mon.month, mon.day - 7);
    final lg = store.log, ws = store.weights;
    final cur = weekStats(mon, h, lg, ws), last = weekStats(prev, h, lg, ws);
    Widget col(WeekStats w, String title) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: kMutedSmall),
            Text.rich(TextSpan(children: [
              TextSpan(text: '${w.n}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              TextSpan(text: ' / $goal sesiones', style: const TextStyle(color: kMuted, fontSize: 12)),
            ])),
            const SizedBox(height: 6),
            for (final (k, v) in [
              ('Series', w.sets != 0 ? '${w.sets}' : '—'),
              ('Peso movido', w.vol != 0 ? (w.vol >= 1000 ? '${fmtNum(w.vol / 1000, 1)} t' : '${fmtNum(w.vol)} kg') : '—'),
              ('Tiempo', w.min != 0 ? (w.min >= 60 ? '${w.min ~/ 60} h ${w.min % 60} min' : '${w.min} min') : '—'),
              ('Récords', w.prs != 0 ? '🔥 ${w.prs}' : '—'),
              ('Peso corporal', w.dw == null ? '—' : '${w.dw! > 0 ? '+' : ''}${fmtNum(w.dw!, 1)} kg'),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [Expanded(child: Text(k, style: kMutedSmall)), Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))]),
              ),
          ]),
        );
    final msg = last.n >= goal
        ? '✅ La semana pasada cumpliste todas tus sesiones. ¡Sigue así!'
        : last.n > 0
            ? 'La semana pasada hiciste ${last.n} de $goal sesiones. Esta semana puedes completarlas.'
            : '';
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('📊 Resumen semanal', style: kH3),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [col(last, 'Semana pasada'), const SizedBox(width: 16), col(cur, 'Esta semana')]),
        if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg, style: kMutedSmall)),
      ]),
    );
  }

  Widget _strength() {
    final lg = store.log;
    final ids = lg.keys.where((k) => lg[k]!.isNotEmpty).toList();
    if (ids.isEmpty) {
      return const Panel(
          child: RichB('Entrena con <b>Empezar entrenamiento</b> en la pestaña Rutina y anota tus series: aquí verás tus gráficas de fuerza y tus récords.',
              style: kMutedSmall));
    }
    ids.sort((a, b) => lg[b]!.last.ts.compareTo(lg[a]!.last.ts));
    final pref = store.s['progEx'] as String?;
    final id = ids.contains(pref) ? pref! : ids.first;
    final ex = store.db.byId[id];
    final name = ex?.name ?? id;
    final h = lg[id]!;
    final loaded = h.any((s) => s.sets.any((x) => x.kg > 0));
    final timeLike = ex?.time == true;
    List<(int, double)> pts;
    String unit, what;
    if (loaded) {
      pts = [for (final s in h) (s.ts, s.sets.fold<double>(0, (a, x) => math.max(a, e1rm(x.kg, x.reps))))];
      unit = 'kg';
      what = '1RM estimado';
    } else if (timeLike) {
      pts = [for (final s in h) (s.ts, s.sets.fold<int>(0, (a, x) => math.max(a, x.reps)).toDouble())];
      unit = 's';
      what = 'Mejor serie (segundos)';
    } else {
      pts = [for (final s in h) (s.ts, s.sets.fold<int>(0, (a, x) => a + x.reps).toDouble())];
      unit = 'reps';
      what = 'Repeticiones totales';
    }
    LoggedSet? best;
    String bestDate = '';
    for (final s in h) {
      for (final x in s.sets) {
        if (best == null || x.kg > best.kg || (x.kg == best.kg && x.reps > best.reps)) {
          best = x;
          bestDate = s.date;
        }
      }
    }
    final top1 = pts.fold<double>(0, (a, p) => math.max(a, p.$2));
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        DropdownButtonFormField<String>(
          initialValue: id,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Ejercicio'),
          dropdownColor: kSurface2,
          items: [for (final k in ids) DropdownMenuItem(value: k, child: Text(store.db.byId[k]?.name ?? k, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => store.setPref('progEx', v),
        ),
        const SizedBox(height: 12),
        StatGrid(loaded && best != null
            ? [
                Stat(k: 'Peso máximo', v: kgFmt(best.kg), unit: 'kg × ${best.reps}', sub: Text(fmtDate(bestDate), style: kMutedSmall)),
                Stat(k: '1RM estimado', v: kgFmt((top1 * 2).round() / 2), unit: 'kg', sub: const Text('Lo máximo para 1 repetición', style: kMutedSmall)),
              ]
            : [Stat(k: 'Mejor marca', v: kgFmt(top1), unit: unit), Stat(k: 'Sesiones', v: '${h.length}')]),
        Text(what, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        LineChart(key: ValueKey(id), points: pts, unit: unit),
        const SizedBox(height: 8),
        for (final s in h.reversed.take(6))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(child: Text(fmtDate(s.date), style: kSmall)),
              Flexible(flex: 2, child: Text(setsText(s.sets, time: timeLike), textAlign: TextAlign.right, style: kMutedSmall)),
            ]),
          ),
        if (loaded)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('El 1RM estimado (fórmula de Epley) resume cada sesión en un número: sube si levantas más peso o más repeticiones con el mismo peso. ($name)',
                style: kMutedSmall),
          ),
      ]),
    );
  }

  Widget _medals() {
    final list = store.medals();
    final n = list.where((m) => m.ok).length;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$n de ${list.length} conseguidas', style: kMutedSmall),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: .95,
          children: [
            for (final m in list)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: m.ok ? kAccent.withValues(alpha: .14) : kSurface2,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: m.ok ? kAccent.withValues(alpha: .5) : kBorder),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Opacity(opacity: m.ok ? 1 : .35, child: Text(m.icon, style: const TextStyle(fontSize: 26))),
                  const SizedBox(height: 4),
                  Text(m.name, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 11, height: 1.2, color: m.ok ? kText : kMuted)),
                  if (!m.ok) ...[
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(value: math.min(1, m.cur / m.goal).toDouble(), minHeight: 4, color: kAccent, backgroundColor: const Color(0x1AFFFFFF)),
                    ),
                  ],
                ]),
              ),
          ],
        ),
      ]),
    );
  }
}

class _MeasuresCard extends StatefulWidget {
  const _MeasuresCard({required this.store});
  final Store store;
  @override
  State<_MeasuresCard> createState() => _MeasuresCardState();
}

class _MeasuresCardState extends State<_MeasuresCard> {
  final _c = {for (final (k, _) in Store.kMeasures) k: TextEditingController()};

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final ms = store.measures;
    final last = ms.isEmpty ? <String, dynamic>{} : ms.last, first = ms.isEmpty ? <String, dynamic>{} : ms.first;
    final p = (store.s['profile'] as Map?) ?? {};
    num? val(String k) => (last[k] ?? p[k]) as num?;
    final avail = [for (final m in Store.kMeasures) if (ms.where((x) => x[m.$1] != null).length >= 2) m];
    final selKey = store.s['measSel'] as String?;
    final sel = avail.where((m) => m.$1 == selKey).firstOrNull ?? avail.firstOrNull;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 8,
            runSpacing: 10,
            children: [
            for (final (k, l) in Store.kMeasures)
              SizedBox(width: (box.maxWidth - 16) / 3, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$l (cm)', style: kMutedSmall),
                const SizedBox(height: 4),
                TextField(
                  controller: _c[k],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(hintText: val(k) == null ? '—' : fmtNum(val(k)!, 1)),
                ),
              ])),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text('En gris, tu última medida. Anota solo las que midas hoy.', style: kMutedSmall),
        const SizedBox(height: 10),
        GradButton(
          label: 'Guardar medidas de hoy',
          onPressed: () {
            final values = <String, double>{};
            for (final (k, _) in Store.kMeasures) {
              final v = double.tryParse(_c[k]!.text.replaceAll(',', '.'));
              if (v != null && v >= 10 && v <= 250) values[k] = v;
            }
            if (values.isEmpty) {
              toast(context, 'Anota al menos una medida');
              return;
            }
            store.saveMeasures(values);
            for (final c in _c.values) {
              c.clear();
            }
            FocusScope.of(context).unfocus();
            toast(context, '📏 Medidas guardadas');
          },
        ),
        const SizedBox(height: 10),
        const Text(
            'Mide cada 2–4 semanas, por la mañana y siempre en el mismo sitio. Brazo y muslo: en la parte más ancha. Cintura, cadera y cuello también actualizan tu % de grasa.',
            style: kMutedSmall),
        if (ms.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final (k, l) in Store.kMeasures)
            if (last[k] != null)
              Builder(builder: (context) {
                final d = first[k] != null && ms.length > 1 ? (last[k] as num) - (first[k] as num) : null;
                final from = ms.firstWhere((x) => x[k] != null)['date'] as String;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text(l, style: kSmall)),
                    Flexible(
                      flex: 3,
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: '${fmtNum(last[k] as num, 1)} cm', style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (d != null && d != 0)
                            TextSpan(text: '  (${d > 0 ? '+' : ''}${fmtNum(d, 1)} desde ${fmtDate(from)})', style: TextStyle(fontSize: 11.5, color: d > 0 ? kWarn : kOk)),
                        ]),
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ]),
                );
              }),
        ],
        if (sel != null) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: sel.$1,
            decoration: const InputDecoration(labelText: 'Gráfica'),
            dropdownColor: kSurface2,
            items: [for (final (k, l) in avail) DropdownMenuItem(value: k, child: Text(l))],
            onChanged: (v) => store.setPref('measSel', v),
          ),
          const SizedBox(height: 10),
          LineChart(
            key: ValueKey(sel.$1),
            points: [for (final x in ms) if (x[sel.$1] != null) (dateOf(x['date'] as String).millisecondsSinceEpoch, (x[sel.$1] as num).toDouble())],
            unit: 'cm',
          ),
        ],
      ]),
    );
  }
}

class _PhotosCard extends StatelessWidget {
  const _PhotosCard({required this.store});
  final Store store;
  static const _poses = [('frente', 'Frente'), ('lado', 'Lado'), ('espalda', 'Espalda')];

  Future<void> _add(BuildContext context, String pose) async {
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: kSurface,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera), title: const Text('Hacer foto'), onTap: () => Navigator.pop(c, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library), title: const Text('Elegir de la galería'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        ]),
      ),
    );
    if (src == null) return;
    try {
      final f = await ImagePicker().pickImage(source: src, maxWidth: 1080, maxHeight: 1080, imageQuality: 80);
      if (f == null) return;
      await store.addPhoto(await f.readAsBytes(), pose);
      if (context.mounted) toast(context, '📸 Foto guardada');
    } catch (_) {
      if (context.mounted) toast(context, 'No se pudo guardar la foto');
    }
  }

  void _open(BuildContext context, Photo x) {
    final w = store.weightAt(x.date);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (c) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: Text('${fmtDate(x.date)} · ${_poses.firstWhere((q) => q.$1 == x.pose).$2}${w != null ? ' · ${fmtNum(w, 1)} kg' : ''}', style: const TextStyle(fontSize: 15)),
          actions: [
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Borrar',
              onPressed: () async {
                if (await confirm(c, '¿Borrar esta foto?', ok: 'Borrar', danger: true)) {
                  await store.deletePhoto(x.id);
                  if (c.mounted) {
                    Navigator.pop(c);
                    toast(context, 'Foto borrada');
                  }
                }
              },
            ),
          ],
        ),
        body: InteractiveViewer(child: Center(child: Image.file(x.file))),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final pose = store.s['photoPose'] as String? ?? 'frente';
    final list = store.photos.where((x) => x.pose == pose).toList();
    final cmp = ((store.s['photoCmp'] as Map?)?[pose] as List?)?.map((e) => (e as num?)?.toInt()).toList();
    final a = list.where((x) => x.id == cmp?.elementAtOrNull(0)).firstOrNull ?? list.firstOrNull;
    final b = list.where((x) => x.id == cmp?.elementAtOrNull(1)).firstOrNull ?? list.lastOrNull;

    Widget side(Photo x, int which) {
      final w = store.weightAt(x.date);
      return Expanded(
        child: Column(children: [
          GestureDetector(
            onTap: () => _open(context, x),
            child: ClipRRect(borderRadius: BorderRadius.circular(12), child: AspectRatio(aspectRatio: 3 / 4, child: Image.file(x.file, fit: BoxFit.cover, cacheWidth: 500))),
          ),
          const SizedBox(height: 6),
          if (list.length >= 2)
            DropdownButton<int>(
              value: x.id,
              isDense: true,
              isExpanded: true,
              dropdownColor: kSurface2,
              items: [for (final y in list) DropdownMenuItem(value: y.id, child: Text(fmtDate(y.date), style: const TextStyle(fontSize: 13)))],
              onChanged: (v) {
                final cur = [a!.id, b!.id];
                cur[which] = v!;
                final m = (store.s['photoCmp'] as Map? ?? {}).cast<String, dynamic>();
                m[pose] = cur;
                store.setPref('photoCmp', m);
              },
            )
          else
            Text(fmtDate(x.date), style: kMutedSmall),
          if (w != null) Text('${fmtNum(w, 1)} kg', style: kMutedSmall),
        ]),
      );
    }

    Widget compare;
    if (list.length >= 2 && a != null && b != null) {
      final days = dateOf(b.date).difference(dateOf(a.date)).inDays;
      final wa = store.weightAt(a.date), wb = store.weightAt(b.date);
      compare = Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [side(a, 0), const SizedBox(width: 10), side(b, 1)]),
        const SizedBox(height: 6),
        Text(
            '${days > 0 ? '$days días de diferencia' : 'Mismo día'}${wa != null && wb != null && wa != wb ? ' · ${wb > wa ? '+' : ''}${fmtNum(wb - wa, 1)} kg' : ''}',
            style: kMutedSmall),
      ]);
    } else if (list.length == 1) {
      compare = Column(children: [
        Row(children: [const Spacer(), side(list.first, 0), const Spacer()]),
        const Text('Añade otra foto dentro de 2–4 semanas para compararlas.', style: kMutedSmall, textAlign: TextAlign.center),
      ]);
    } else {
      compare = const Text('Aún no tienes fotos de este ángulo. Una foto cada 2–4 semanas muestra cambios que la báscula no ve.', style: kMutedSmall);
    }

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Seg<String>(
          options: [
            for (final (v, l) in _poses) (v, '$l${store.photos.any((x) => x.pose == v) ? ' ${store.photos.where((x) => x.pose == v).length}' : ''}'),
          ],
          value: pose,
          onChanged: (v) => store.setPref('photoPose', v),
        ),
        const SizedBox(height: 12),
        compare,
        const SizedBox(height: 12),
        GradButton(icon: Icons.photo_camera, label: 'Añadir foto (${_poses.firstWhere((x) => x.$1 == pose).$2.toLowerCase()})', onPressed: () => _add(context, pose)),
        if (list.length > 2) ...[
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            children: [
              for (final x in list.reversed)
                GestureDetector(
                  onTap: () => _open(context, x),
                  child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(x.file, fit: BoxFit.cover, cacheWidth: 240)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        const Text(
            'Consejo: misma luz, misma hora (por la mañana), misma ropa y misma distancia. Las fotos se quedan solo en tu teléfono y se incluyen en la copia de seguridad.',
            style: kMutedSmall),
      ]),
    );
  }
}
