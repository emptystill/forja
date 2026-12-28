import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../logic/models.dart';
import '../logic/training.dart';
import '../state/store.dart';
import 'common.dart';
import 'media.dart';
import 'rest_timer.dart';

class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key, required this.store});
  final Store store;

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  Store get store => widget.store;
  Timer? _clock;
  WorkoutResult? _result;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable().catchError((_) {});
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _result == null) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  String _clockText(int ms) {
    final m = ms ~/ 60000;
    return m >= 60 ? '${m ~/ 60} h ${m % 60} min' : '$m:${((ms ~/ 1000) % 60).toString().padLeft(2, '0')}';
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  int? _partnerIdx(PlanDay day, PlanExercise e) {
    final g = e.group;
    if (g == null) return null;
    final i = day.exercises.indexWhere((o) => o != e && o.group != null && o.group![0] == g[0]);
    return i < 0 ? null : i;
  }

  void _toggle(PlanDay day, int idx, int i, bool deload) {
    final e = day.exercises[idx];
    final sets = store.sessionSets(e, deload);
    final st = sets[i];
    final kind = kindOf(e);
    if (st['done'] == true) {
      st['done'] = false;
      store.setSessionSets(e, sets);
      store.changed();
      setState(() {});
      return;
    }
    final reps = st['reps'];
    if (kind != SetKind.rounds && !(reps is num && reps > 0)) {
      toast(context, kind == SetKind.time ? 'Anota los segundos' : 'Anota las repeticiones');
      return;
    }
    if (hasLoad(e) && st['kg'] == '') {
      toast(context, 'Anota el peso (pon 0 si fue sin peso)');
      return;
    }
    st['done'] = true;
    HapticFeedback.mediumImpact();
    store.setSessionSets(e, sets);
    store.touchSession();
    final kg = st['kg'];
    if (hasLoad(e) && kg is num && kg > 0) store.setLoad(e.ex.id, kg.toDouble());
    final allDone = sets.every((x) => x['done'] == true);
    if (allDone) {
      final d = (store.session!['day'] as num).toInt();
      final done = store.doneOf(d)..add(e.slot);
      final m = (store.s['done'] as Map? ?? {}).cast<String, dynamic>();
      m['$d'] = done.toList();
      store.s['done'] = m;
    }
    final pIdx = _partnerIdx(day, e);
    bool pending(int? k) => k != null && store.sessionSets(day.exercises[k], deload).any((x) => x['done'] != true);
    var newIdx = idx;
    if (e.group != null && e.group!.endsWith('1') && pending(pIdx)) {
      newIdx = pIdx!;
      toast(context, 'Sin descanso → ${day.exercises[pIdx].ex.name}');
    } else {
      if (e.restSec > 0 && !(allDone && idx == day.exercises.length - 1)) RestTimer.instance.start(e.restSec);
      if (e.group != null && e.group!.endsWith('2') && pending(pIdx)) {
        newIdx = pIdx!;
      } else if (allDone) {
        var next = -1;
        for (var k = idx + 1; k < day.exercises.length; k++) {
          if (store.sessionSets(day.exercises[k], deload).any((x) => x['done'] != true)) {
            next = k;
            break;
          }
        }
        if (next >= 0) {
          newIdx = next;
          toast(context, 'Siguiente: ${day.exercises[next].ex.name}');
        } else {
          toast(context, '¡Última serie hecha! Toca 🏁 Terminar');
        }
      }
    }
    if (newIdx != idx) {
      store.setSessionIdx(newIdx);
      _top();
    } else {
      store.changed();
    }
    setState(() {});
  }

  Future<void> _finish(PlanDay day) async {
    final (done, _) = store.sessionCount(day);
    if (done == 0 && !await confirm(context, 'No has marcado ninguna serie. ¿Terminar igualmente?')) return;
    RestTimer.instance.stop();
    final r = store.finishSession();
    WakelockPlus.disable().catchError((_) {});
    HapticFeedback.heavyImpact();
    setState(() => _result = r);
    _top();
  }

  @override
  Widget build(BuildContext context) {
    if (_result != null) return _done(_result!);
    final ses = store.session;
    if (ses == null) return Scaffold(appBar: AppBar());
    final plan = store.currentPlan();
    final sd = (ses['day'] as num).toInt();
    if (sd >= plan.days.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        store.discardSession();
        if (mounted) Navigator.pop(context);
      });
      return Scaffold(appBar: AppBar());
    }
    final day = plan.days[sd];
    final deload = plan.phase.deload;
    final idx = ((ses['idx'] as num?) ?? 0).toInt().clamp(0, day.exercises.length - 1);
    final e = day.exercises[idx];
    final x = e.ex;
    final kind = kindOf(e);
    final load = hasLoad(e);
    final sets = store.sessionSets(e, deload);
    final sug = suggest(e, deload, store.logOf(x.id), store.loadOf(x.id));
    final (cDone, cTotal) = store.sessionCount(day);
    final pIdx = _partnerIdx(day, e);
    final last = idx == day.exercises.length - 1;
    final startTs = (ses['startTs'] as num).toInt();
    final barbell = isBarbell(x);
    final firstOpen = sets.firstWhere((q) => q['done'] != true, orElse: () => sets.isEmpty ? {} : sets.last);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) store.save();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Salir (se guarda el progreso)',
            onPressed: () => Navigator.pop(context, 'Progreso guardado. Puedes continuar cuando quieras.'),
          ),
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ejercicio ${idx + 1} de ${day.exercises.length} · $cDone/$cTotal series', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: LinearProgressIndicator(value: cTotal == 0 ? 0 : cDone / cTotal, minHeight: 6, color: kCyan, backgroundColor: kSurface2),
            ),
          ]),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Text(_clockText(DateTime.now().millisecondsSinceEpoch - startTs),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const RestTimerBar(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Row(children: [
                Expanded(
                  child: SoftButton(
                    icon: Icons.chevron_left,
                    label: 'Anterior',
                    onPressed: idx == 0
                        ? null
                        : () {
                            store.setSessionIdx(idx - 1);
                            _top();
                            setState(() {});
                          },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: last
                      ? GradButton(label: '🏁 Terminar', onPressed: () => _finish(day))
                      : GradButton(
                          label: 'Siguiente',
                          trailing: Icons.chevron_right,
                          onPressed: () {
                            store.setSessionIdx(idx + 1);
                            _top();
                            setState(() {});
                          },
                        ),
                ),
              ]),
            ),
          ]),
        ),
        body: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (e.role == 'principal') const Tag('⭐ Ejercicio principal', color: kWarn),
              if (e.group != null) Tag('Superserie ${e.group}'),
            ]),
            const SizedBox(height: 6),
            Text(x.name, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final m in x.muscles.split(', ')) Tag(cap(m), color: kCyan)]),
            const SizedBox(height: 12),
            ExerciseMedia(key: ValueKey(x.id), id: x.id, img: x.img, pattern: e.pattern),
            const SizedBox(height: 10),
            Text(
              [
                '${e.sets} ${e.unit}',
                '${e.reps}${kind == SetKind.reps ? ' reps' : ''}',
                if (e.rest != '—' && !e.rest.startsWith('sin')) 'Descanso ${e.rest}',
                if (e.rir != null) 'RIR ${e.rir}',
              ].join(' · '),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            if (pIdx != null) ...[
              const SizedBox(height: 10),
              RichB('🔁 Superserie: haz una serie de este y pasa a <b>${day.exercises[pIdx].ex.name}</b> sin descansar; descansa después de los dos.',
                  style: const TextStyle(color: kAccent, fontSize: 13.5, height: 1.4)),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (sug.up ? kOk : kInfo).withValues(alpha: .1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: (sug.up ? kOk : kInfo).withValues(alpha: .35)),
              ),
              child: RichB('💡 ${sug.text}'),
            ),
            if (load) Padding(padding: const EdgeInsets.only(top: 8), child: RichB('⚖️ ${loadHint(x)}', style: kMutedSmall)),
            const SizedBox(height: 12),
            for (var i = 0; i < sets.length; i++)
              _SetRow(
                key: ValueKey('${e.slot}-$i'),
                n: i,
                rounds: kind == SetKind.rounds,
                load: load,
                dumbbell: x.eq == 'mancuernas',
                unit: kind == SetKind.time ? 'seg' : 'reps',
                roundText: e.reps,
                data: sets[i],
                onChanged: (field, v) {
                  sets[i][field] = v;
                  if (field == 'kg') {
                    for (var j = i + 1; j < sets.length; j++) {
                      if (sets[j]['done'] != true) sets[j]['kg'] = v;
                    }
                  }
                  store.setSessionSets(e, sets);
                  store.save();
                  if (field == 'kg') setState(() {});
                },
                onToggle: () => _toggle(day, idx, i, deload),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  final l = sets.isEmpty ? null : sets.last;
                  sets.add({'kg': l?['kg'] ?? '', 'reps': l?['reps'] ?? '', 'done': false});
                  store.setSessionSets(e, sets);
                  store.changed();
                  setState(() {});
                },
                icon: const Icon(Icons.add),
                label: const Text('Añadir serie'),
              ),
            ),
            if (barbell) _Plates(store: store, kg: firstOpen['kg']),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Fold(
                title: const Text('Cómo hacerlo', style: TextStyle(fontWeight: FontWeight.w700)),
                children: [
                  for (var i = 0; i < x.how.length; i++) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${i + 1}. ${x.how[i]}', style: kSmall)),
                  RichB('⚠️ <b>Error común:</b> ${x.err}', style: const TextStyle(color: kWarn, fontSize: 13.5, height: 1.4)),
                  TextButton.icon(onPressed: () => openUrl(x.videoUrl), icon: const Icon(Icons.play_circle_outline), label: const Text('Ver video')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _done(WorkoutResult r) {
    final plan = store.profile == null ? null : store.currentPlan();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
          children: [
            const _Confetti(),
            const Center(child: Text('🏆', style: TextStyle(fontSize: 72))),
            const SizedBox(height: 8),
            const Text('¡Entrenamiento terminado!', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            Text(r.dayName, textAlign: TextAlign.center, style: kMutedSmall),
            const SizedBox(height: 18),
            StatGrid([
              Stat(k: 'Duración', v: '${r.minutes}', unit: 'min'),
              Stat(k: 'Series', v: '${r.sets}', unit: '/ ${r.totalSets}'),
            ]),
            if (r.volume > 0)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Peso total movido', style: kMutedSmall),
                  Text('${fmtNum(r.volume)} kg', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                  const Text('Suma de kilos × repeticiones de todas las series', style: kMutedSmall),
                ]),
              ),
            if (r.prs.isNotEmpty)
              Panel(
                border: kWarn.withValues(alpha: .5),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('🔥 Récords de hoy', style: kH3), const SizedBox(height: 8), Bullets(r.prs)]),
              ),
            if (r.cycleMsg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(r.cycleMsg, textAlign: TextAlign.center, style: kSmall)),
            if (plan != null)
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                child: Fold(
                  title: const Text('🧘 Ahora estira 5 minutos', style: TextStyle(fontWeight: FontWeight.w700)),
                  children: [
                    Text(plan.cooldown.general, style: kMutedSmall),
                    const SizedBox(height: 10),
                    for (final m in plan.cooldown.forType(r.dayType)) MoveTile(m, exById: store.db.byId),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            GradButton(label: 'Listo', onPressed: () => Navigator.pop(context)),
            const SizedBox(height: 8),
            SoftButton(label: '📈 Ver mi progreso', onPressed: () => Navigator.pop(context, '@progreso')),
          ],
        ),
      ),
    );
  }
}

class _SetRow extends StatefulWidget {
  const _SetRow({
    super.key,
    required this.n,
    required this.rounds,
    required this.load,
    required this.dumbbell,
    required this.unit,
    required this.roundText,
    required this.data,
    required this.onChanged,
    required this.onToggle,
  });
  final int n;
  final bool rounds, load, dumbbell;
  final String unit, roundText;
  final Map<String, dynamic> data;
  final void Function(String field, Object v) onChanged;
  final VoidCallback onToggle;

  @override
  State<_SetRow> createState() => _SetRowState();
}

class _SetRowState extends State<_SetRow> {
  late final _kg = TextEditingController(text: _t(widget.data['kg']));
  late final _reps = TextEditingController(text: _t(widget.data['reps']));
  final _kgFocus = FocusNode();

  static String _t(Object? v) => v is num ? (v % 1 == 0 ? v.toInt().toString() : v.toString().replaceAll('.', ',')) : '';

  @override
  void didUpdateWidget(_SetRow old) {
    super.didUpdateWidget(old);
    // Un peso nuevo en una serie anterior se copia aquí (si no estás escribiendo en este campo)
    final t = _t(widget.data['kg']);
    if (!_kgFocus.hasFocus && _kg.text != t) _kg.text = t;
  }

  @override
  void dispose() {
    _kg.dispose();
    _reps.dispose();
    _kgFocus.dispose();
    super.dispose();
  }

  Object _parse(String s) {
    final v = double.tryParse(s.replaceAll(',', '.'));
    if (v == null) return '';
    return v % 1 == 0 ? v.toInt() : v;
  }

  @override
  Widget build(BuildContext context) {
    final done = widget.data['done'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: done ? kOk.withValues(alpha: .1) : kSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: done ? kOk.withValues(alpha: .5) : kBorder),
      ),
      child: Row(children: [
        SizedBox(width: 70, child: Text('${widget.rounds ? 'Ronda' : 'Serie'} ${widget.n + 1}', style: const TextStyle(fontWeight: FontWeight.w700))),
        if (widget.load) ...[
          Expanded(
            child: TextField(
              controller: _kg,
              focusNode: _kgFocus,
              enabled: !done,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              decoration: InputDecoration(hintText: '—', suffixText: widget.dumbbell ? 'kg c/u' : 'kg'),
              onChanged: (s) => widget.onChanged('kg', _parse(s)),
            ),
          ),
          const SizedBox(width: 8),
        ],
        if (widget.rounds)
          Expanded(child: Text(widget.roundText, style: kMutedSmall))
        else
          Expanded(
            child: TextField(
              controller: _reps,
              enabled: !done,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              decoration: InputDecoration(hintText: '—', suffixText: widget.unit),
              onChanged: (s) {
                final v = int.tryParse(s);
                widget.onChanged('reps', v ?? '');
              },
            ),
          ),
        const SizedBox(width: 6),
        IconButton.filled(
          onPressed: () {
            FocusScope.of(context).unfocus();
            widget.onToggle();
          },
          style: IconButton.styleFrom(backgroundColor: done ? kOk : kSurface2, foregroundColor: done ? Colors.black : kText),
          icon: Icon(done ? Icons.check : Icons.circle_outlined),
          tooltip: done ? 'Desmarcar serie ${widget.n + 1}' : 'Marcar serie ${widget.n + 1}',
        ),
      ]),
    );
  }
}

class _Plates extends StatelessWidget {
  const _Plates({required this.store, required this.kg});
  final Store store;
  final Object? kg;

  static final _colors = <double, Color>{25.0: Color(0xFFE11D48), 20.0: Color(0xFF2563EB), 15.0: Color(0xFFF59E0B), 10.0: Color(0xFF16A34A), 5.0: Color(0xFFF1F5F9), 2.5: Color(0xFF475569), 1.25: Color(0xFF94A3B8)};

  @override
  Widget build(BuildContext context) {
    final bar = store.barKg;
    final k = kg is num ? (kg as num).toDouble() : 0.0;
    Widget body;
    if (k <= 0) {
      body = const Text('🏋️ Anota el peso total y te digo qué discos poner en cada lado.', style: kSmall);
    } else if (k <= bar) {
      body = Text('🏋️ ${kgFmt(k)} kg: ${k == bar ? 'solo la barra, sin discos' : 'menos que la barra sola'}.', style: kSmall);
    } else {
      final (plates, rest) = platesFor(k, bar);
      body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RichB('🏋️ Para <b>${kgFmt(k)} kg</b>, en <b>cada lado</b>:'),
        const SizedBox(height: 8),
        Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final pl in plates)
            Container(
              width: 34,
              height: 22 + math.min(pl, 25) * 1.6,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: _colors[pl], borderRadius: BorderRadius.circular(6)),
              child: Text(kgFmt(pl), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: pl == 5 ? Colors.black : Colors.white)),
            ),
        ]),
        if (rest > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Sobran ${kgFmt(rest)} kg que no salen con discos normales: usa ${kgFmt(k - rest)} kg.', style: kMutedSmall),
          ),
      ]);
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        body,
        TextButton(onPressed: store.cycleBarKg, child: Text('Barra de ${kgFmt(bar)} kg ▾')),
      ]),
    );
  }
}

/// Confeti al terminar (se cae una vez).
class _Confetti extends StatefulWidget {
  const _Confetti();
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..forward();
  final _rnd = math.Random();
  late final _bits = List.generate(60, (i) => (_rnd.nextDouble(), _rnd.nextDouble() * .4, (_rnd.nextDouble() - .5) * 160, _rnd.nextDouble() * 6.28, i % 6));

  static const _cols = [Color(0xFFA855F7), Color(0xFF6366F1), Color(0xFF22D3EE), Color(0xFF34D399), Color(0xFFFBBF24), Color(0xFFFB7185)];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return const SizedBox.shrink();
    return SizedBox(
      height: 0,
      child: OverflowBox(
        maxHeight: 900,
        alignment: Alignment.topCenter,
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(size: const Size(double.infinity, 900), painter: _ConfettiPainter(_bits, _c.value)),
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.bits, this.t);
  final List<(double, double, double, double, int)> bits;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, delay, dx, r, col) in bits) {
      final k = ((t - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (k <= 0 || k >= 1) continue;
      canvas.save();
      canvas.translate(x * size.width + dx * k, -20 + k * size.height);
      canvas.rotate(r + k * 8);
      canvas.drawRect(const Rect.fromLTWH(-4, -2.5, 8, 5), Paint()..color = _ConfettiState._cols[col].withValues(alpha: 1 - k * .6));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
