import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/models.dart';
import '../logic/plan.dart';
import '../logic/training.dart';
import '../state/store.dart';
import 'common.dart';
import 'media.dart';
import 'rest_timer.dart';
import 'workout_page.dart';

String schemeText(PlanExercise e) {
  final x = e.ex;
  final reps = x.time || e.pattern == 'metabolico'
      ? e.reps
      : e.reps.endsWith(' por lado')
          ? '${e.reps.replaceAll(' por lado', '')} reps por lado'
          : '${e.reps} reps';
  return '${e.sets} ${e.unit} · $reps';
}

String restText(PlanExercise e) => e.rest == '—'
    ? ''
    : e.rest.startsWith('sin descanso')
        ? 'Sin descanso → ${e.group!.replaceAll('1', '2')}'
        : 'Descanso ${e.rest}';

class TrainTab extends StatelessWidget {
  const TrainTab({super.key, required this.store, required this.onProgress});
  final Store store;
  final VoidCallback onProgress;

  @override
  Widget build(BuildContext context) {
    final p = store.profile!;
    final cycle = store.cycleInfo();
    final plan = store.planFor(cycle.cycle);
    final ph = plan.phase;
    var d = store.day;
    if (d >= plan.days.length) d = 0;
    final day = plan.days[d];
    final done = store.doneOf(d);
    final ses = store.session;
    final here = ses != null && (ses['day'] as num).toInt() == d;
    final sessionsLeft = (4 - cycle.week) * cycle.perWeek + (cycle.perWeek - cycle.doneThisWeek);

    // Ejercicios nuevos respecto al ciclo anterior (se marcan la primera semana)
    final isNew = <int>{};
    if (cycle.block > 0 && cycle.week == 1) {
      final prev = store.planFor(Cycle(week: 1, block: cycle.block - 1)).days;
      final pd = d < prev.length ? prev[d] : null;
      for (final e in day.exercises) {
        final pe = pd?.exercises.where((x) => x.slot == e.slot).firstOrNull;
        if (pe == null || pe.ex.id != e.ex.id) isNew.add(e.slot);
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      children: [
        ..._notices(context, plan),
        // Próxima sesión
        Panel(
          gradient: LinearGradient(
            colors: [const Color(0xFF6D4AFF).withValues(alpha: .35), const Color(0xFF22D3EE).withValues(alpha: .12)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: const Color(0x33A78BFA),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${p.nombre.isNotEmpty ? '${p.nombre}, hoy' : 'Hoy'} toca', style: kMutedSmall)),
              Tag(ph.name, color: ph.deload ? kWarn : kOk),
            ]),
            const SizedBox(height: 4),
            Text(day.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Día ${d + 1} · ${day.weekday} · ≈ ${estMinutes(day)} min · ${day.exercises.length} ejercicios', style: kMutedSmall),
            const SizedBox(height: 14),
            GradButton(
              big: true,
              icon: Icons.play_arrow_rounded,
              label: here ? 'Continuar entrenamiento (${store.sessionCount(day).$1}/${store.sessionCount(day).$2} series)' : 'Empezar entrenamiento',
              onPressed: () => _start(context, plan),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Switch(value: store.quick, onChanged: (_) {
                store.toggleQuick();
                toast(context, store.quick ? '⚡ Versión rápida activada' : 'Versión completa');
              }),
              const SizedBox(width: 6),
              const Expanded(child: Text('⚡ Versión rápida', style: TextStyle(fontWeight: FontWeight.w600))),
              if (here)
                TextButton(
                  onPressed: () async {
                    if (await confirm(context, '¿Descartar el entrenamiento en curso? Se perderán las series anotadas.', ok: 'Descartar', danger: true)) {
                      store.discardSession();
                    }
                  },
                  child: const Text('Descartar'),
                ),
            ]),
            if (store.quick)
              const Text('Solo lo esencial del día: menos ejercicios y series. Úsala cuando vayas con prisa; lo ideal es la versión completa.',
                  style: kMutedSmall),
          ]),
        ),
        // Ciclo
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Ciclo ${cycle.block + 1} · Semana ${cycle.week} de 4', style: const TextStyle(fontWeight: FontWeight.w700))),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz, color: kMuted),
                color: kSurface2,
                onSelected: (a) => _cycleAction(context, a, cycle),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'week', child: Text('⏭ Pasar a semana ${cycle.week == 4 ? '1 (ciclo nuevo)' : cycle.week + 1}')),
                  const PopupMenuItem(value: 'block', child: Text('🔀 Cambiar ejercicios ya')),
                ],
              ),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              for (var w = 1; w <= 4; w++)
                Expanded(
                  child: Container(
                    margin: EdgeInsets.only(right: w < 4 ? 6 : 0),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      gradient: w == cycle.week ? kGradBtn : null,
                      color: w == cycle.week ? null : (w < cycle.week ? kAccent.withValues(alpha: .18) : kSurface2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('S$w', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, color: w <= cycle.week ? Colors.white : kMuted)),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            Text(ph.desc, style: kSmall),
            const SizedBox(height: 6),
            RichB(
                'Sesiones esta semana: <b>${cycle.doneThisWeek}/${cycle.perWeek}</b> · Ejercicios nuevos en <b>$sessionsLeft</b> ${sessionsLeft == 1 ? 'sesión' : 'sesiones'}.',
                style: kMutedSmall),
          ]),
        ),
        // Días
        SizedBox(
          height: 58,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (var i = 0; i < plan.days.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      store.setDay(i);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: i == d ? kGradBtn : null,
                        color: i == d ? null : kSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: i == d ? Colors.transparent : kBorder),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('Día ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(plan.days[i].weekday, style: TextStyle(fontSize: 11.5, color: i == d ? Colors.white70 : kMuted)),
                      ]),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Fold(
            title: const Text('🔥 Calentamiento (8–10 min)', style: TextStyle(fontWeight: FontWeight.w700)),
            children: [
              Text(plan.warmup.general, style: kMutedSmall),
              const SizedBox(height: 10),
              for (final m in plan.warmup.forType(day.type)) MoveTile(m, exById: store.db.byId),
            ],
          ),
        ),
        for (var i = 0; i < day.exercises.length; i++)
          ExerciseTile(
            store: store,
            e: day.exercises[i],
            index: i,
            done: done.contains(day.exercises[i].slot),
            isNew: isNew.contains(day.exercises[i].slot),
            deload: ph.deload,
          ),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Fold(
            title: const Text('🧘 Vuelta a la calma (5 min)', style: TextStyle(fontWeight: FontWeight.w700)),
            children: [
              Text(plan.cooldown.general, style: kMutedSmall),
              const SizedBox(height: 10),
              for (final m in plan.cooldown.forType(day.type)) MoveTile(m, exById: store.db.byId),
            ],
          ),
        ),
        SoftButton(
          icon: Icons.check_circle_outline,
          label: 'Registrar sin el modo Entrenar (${done.length}/${day.exercises.length} hechos)',
          onPressed: () async {
            if (done.isEmpty && !await confirm(context, 'No has marcado ningún ejercicio. ¿Registrar la sesión igualmente?')) return;
            final msg = store.completeMarked();
            if (context.mounted) toast(context, msg);
          },
        ),
        const SizedBox(height: 6),
        const Text('Marca cada ejercicio con el círculo al terminarlo, o usa Empezar entrenamiento para anotar series y pesos.',
            style: kMutedSmall, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Panel(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlanInfoPage(store: store))),
          child: Row(children: [
            const Text('📘', style: TextStyle(fontSize: 26)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Sobre tu plan', style: kH3),
                Text('${plan.split.name} · ${plan.styleName}. Por qué, cardio, cómo progresar${plan.notes.isNotEmpty ? ' y ajustes' : ''}.', style: kMutedSmall),
              ]),
            ),
            const Icon(Icons.chevron_right, color: kMuted),
          ]),
        ),
      ],
    );
  }

  List<Widget> _notices(BuildContext context, Plan plan) {
    final out = <Widget>[];
    final s = store.session;
    if (s != null && ((s['lastTs'] ?? s['startTs']) as num).toInt() < dayStart()) {
      final sd = (s['day'] as num).toInt();
      final d = sd < plan.days.length ? plan.days[sd] : null;
      out.add(_notice(
        '⏸️ Entrenamiento sin terminar',
        'Empezaste ${d != null ? '<b>${d.name}</b>' : 'un entrenamiento'} el ${fmtDate(tsIso(((s['lastTs'] ?? s['startTs']) as num).toInt()))} y no tocaste <b>Terminar</b>. ¿Lo registro con esa fecha?',
        [
          GradButton(label: '✅ Registrar sesión', onPressed: () {
            final r = store.finishSession();
            toast(context, r.cycleMsg.isNotEmpty ? r.cycleMsg : '¡Sesión registrada! 💪');
          }),
          SoftButton(label: 'Descartar', onPressed: () async {
            if (await confirm(context, '¿Descartar el entrenamiento en curso? Se perderán las series anotadas.', ok: 'Descartar', danger: true)) store.discardSession();
          }),
        ],
      ));
    }
    for (final (pd, n, ts) in store.pendingMarks()) {
      final d = pd < plan.days.length ? plan.days[pd] : null;
      out.add(_notice(
        '📝 Sesión sin registrar',
        'El ${fmtDate(tsIso(ts))} marcaste <b>$n</b> ${n == 1 ? 'ejercicio' : 'ejercicios'} de ${d != null ? '<b>${d.name}</b>' : 'el Día ${pd + 1}'} pero no la registraste. Si la registras, contará para avanzar de semana.',
        [
          GradButton(label: '✅ Registrar sesión', onPressed: () => toast(context, store.completeMarked(dayIdx: pd, ts: ts))),
          SoftButton(label: 'Descartar', onPressed: () async {
            if (await confirm(context, '¿Descartar las marcas de esa sesión? No contará como entrenada.', ok: 'Descartar', danger: true)) store.dropMarks(pd);
          }),
        ],
      ));
    }
    final last = store.lastSessionTs;
    final gap = last != 0 ? daysSince(last) : 0;
    if (gap >= 10 && store.breakAck != last && out.isEmpty) {
      final c = store.cycleInfo();
      final long = gap >= 21;
      out.add(_notice(
        '👋 ¡Bienvenido de vuelta!',
        'Llevas <b>$gap días</b> sin entrenar. No pasa nada: tu plan te ha esperado y sigues en la semana ${c.week} del ciclo ${c.block + 1}. '
            '${long ? 'Tras una pausa larga, lo mejor es volver a empezar el ciclo desde la semana 1 y usar algo menos de peso (≈20 % menos) la primera semana.' : 'Esta primera sesión usa algo menos de peso (≈10 % menos) y no llegues al fallo. En 1–2 sesiones estarás como antes.'} Los pesos sugeridos ya lo tienen en cuenta.',
        [
          if (long && c.week > 1)
            GradButton(label: '↺ Reiniciar semana 1', onPressed: () {
              store.ackBreak(resetWeek: true);
              toast(context, '↺ De vuelta a la semana 1. ¡Con calma!');
            }),
          SoftButton(label: 'Entendido', onPressed: store.ackBreak),
        ],
      ));
    }
    return out;
  }

  Widget _notice(String title, String body, List<Widget> actions) => Panel(
        border: kWarn.withValues(alpha: .4),
        color: Color.alphaBlend(kWarn.withValues(alpha: .06), kSurface),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: kH3),
          const SizedBox(height: 6),
          RichB(body),
          const SizedBox(height: 10),
          Row(children: [
            for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: actions[i])],
          ]),
        ]),
      );

  Future<void> _start(BuildContext context, Plan plan) async {
    final s = store.session;
    if (s != null && (s['day'] as num).toInt() != store.day) {
      final sd = (s['day'] as num).toInt();
      final discard = await confirm(context, 'Tienes un entrenamiento sin terminar del Día ${sd + 1}. ¿Descartarlo y empezar el Día ${store.day + 1}?',
          ok: 'Descartar y empezar', cancel: 'Continuar el Día ${sd + 1}');
      if (discard) {
        store.startSession();
      } else {
        store.setDay(sd);
      }
    } else if (s == null) {
      store.startSession();
    }
    if (!context.mounted) return;
    final r = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => WorkoutPage(store: store), fullscreenDialog: true));
    if (r == '@progreso') {
      onProgress();
    } else if (r != null && context.mounted) {
      toast(context, r);
    }
  }

  Future<void> _cycleAction(BuildContext context, String a, CycleInfo c) async {
    if (a == 'week') {
      if (await confirm(context, c.week == 4 ? '¿Empezar un ciclo nuevo? Cambiarán los ejercicios.' : '¿Pasar a la semana ${c.week + 1} sin completar las sesiones de esta?')) {
        store.jumpToWeek(c.idx + 1);
      }
    } else if (await confirm(context, '¿Empezar un ciclo nuevo ahora? Cambiarán los ejercicios y volverás a la semana 1.')) {
      store.jumpToWeek((c.block + 1) * 4);
      if (context.mounted) toast(context, '🔀 Ejercicios nuevos. ¡A por ello!');
    }
  }
}

class ExerciseTile extends StatelessWidget {
  const ExerciseTile({super.key, required this.store, required this.e, required this.index, required this.done, required this.isNew, required this.deload});
  final Store store;
  final PlanExercise e;
  final int index;
  final bool done, isNew, deload;

  @override
  Widget build(BuildContext context) {
    final x = e.ex;
    final hist = store.logOf(x.id);
    final g = e.group;
    return Panel(
      padding: const EdgeInsets.all(10),
      border: done ? kOk.withValues(alpha: .45) : (g != null ? kAccent.withValues(alpha: .35) : null),
      color: done ? Color.alphaBlend(kOk.withValues(alpha: .06), kSurface) : null,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExercisePage(store: store, slot: e.slot))),
      child: Row(children: [
        SizedBox(width: 74, child: ExerciseMedia(id: x.id, img: x.img, pattern: e.pattern, compact: true)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 4, children: [
              if (isNew) const Tag('🆕 Nuevo', color: kCyan),
              if (e.role == 'principal') const Tag('⭐ Principal', color: kWarn),
              if (g != null) Tag('Superserie $g'),
            ]),
            if (isNew || e.role != null || g != null) const SizedBox(height: 4),
            Text('${index + 1}. ${x.name}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, decoration: done ? TextDecoration.lineThrough : null)),
            const SizedBox(height: 3),
            Text([schemeText(e), restText(e), if (e.rir != null) 'RIR ${e.rir}'].where((t) => t.isNotEmpty).join(' · '), style: kMutedSmall),
            if (hist.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text('🕘 ${setsText(hist.last.sets)}', style: const TextStyle(fontSize: 12.5, color: kAccent)),
              ),
          ]),
        ),
        IconButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            store.toggleDone(e.slot, !done);
          },
          icon: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, color: done ? kOk : kMuted, size: 30),
          tooltip: done ? 'Desmarcar' : 'Marcar como hecho',
        ),
      ]),
    );
  }
}

/// Detalle de un ejercicio del día: foto o animación, cómo hacerlo, peso, cambiar, video.
class ExercisePage extends StatelessWidget {
  const ExercisePage({super.key, required this.store, required this.slot});
  final Store store;
  final int slot;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final plan = store.currentPlan();
        final d = store.day < plan.days.length ? store.day : 0;
        final e = plan.days[d].exercises.where((x) => x.slot == slot).firstOrNull;
        if (e == null) return Scaffold(appBar: AppBar());
        final x = e.ex;
        final hist = store.logOf(x.id);
        final showLoad = x.eq != 'corporal' && e.pattern != 'metabolico';
        return Scaffold(
          appBar: AppBar(title: Text(x.name, maxLines: 2)),
          bottomNavigationBar: const SafeArea(child: RestTimerBar()),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              ExerciseMedia(key: ValueKey(x.id), id: x.id, img: x.img, pattern: e.pattern),
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (e.role == 'principal') const Tag('⭐ Ejercicio principal', color: kWarn),
                if (e.group != null) Tag('Superserie ${e.group}'),
                for (final m in x.muscles.split(', ')) Tag(cap(m), color: kCyan),
              ]),
              const SizedBox(height: 12),
              StatGrid([
                Stat(k: e.unit == 'rondas' ? 'Rondas' : 'Series', v: '${e.sets}'),
                Stat(k: x.time || e.pattern == 'metabolico' ? 'Tiempo' : 'Repeticiones', v: e.reps.replaceAll(' por lado', ''), sub: e.reps.endsWith(' por lado') ? const Text('por lado', style: kMutedSmall) : null),
                if (e.rest != '—') Stat(k: 'Descanso', v: e.rest.startsWith('sin') ? '—' : e.rest, sub: e.rest.startsWith('sin') ? Text('Pasa a ${e.group!.replaceAll('1', '2')}', style: kMutedSmall) : null),
                if (e.rir != null) Stat(k: 'RIR', v: '${e.rir}', sub: const Text('repeticiones en reserva', style: kMutedSmall)),
              ]),
              if (hist.isNotEmpty)
                Panel(child: Text('🕘 Última vez (${fmtDate(hist.last.date)}): ${setsText(hist.last.sets, time: x.time)}', style: kSmall)),
              if (showLoad) _LoadField(store: store, x: x),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Cómo hacerlo', style: kH3),
                  const SizedBox(height: 8),
                  for (var i = 0; i < x.how.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 22, child: Text('${i + 1}.', style: const TextStyle(color: kAccent, fontWeight: FontWeight.w800))),
                        Expanded(child: Text(x.how[i], style: kSmall)),
                      ]),
                    ),
                  const SizedBox(height: 6),
                  RichB('⚠️ <b>Error común:</b> ${x.err}', style: const TextStyle(color: kWarn, fontSize: 13.5, height: 1.4)),
                ]),
              ),
              Row(children: [
                Expanded(
                  child: SoftButton(
                    icon: Icons.swap_horiz,
                    label: 'Cambiar',
                    onPressed: e.alternatives < 2 ? null : () => store.swap(e.slot),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: SoftButton(icon: Icons.play_circle_outline, label: 'Video', onPressed: () => openUrl(x.videoUrl))),
                const SizedBox(width: 8),
                Expanded(child: SoftButton(icon: Icons.timer_outlined, label: 'Descanso', onPressed: () => RestTimer.instance.start(e.restSec))),
              ]),
              if (e.alternatives < 2) const Padding(padding: EdgeInsets.only(top: 8), child: Text('No hay otra opción con tu equipo para este hueco.', style: kMutedSmall)),
            ],
          ),
        );
      },
    );
  }
}

class _LoadField extends StatefulWidget {
  const _LoadField({required this.store, required this.x});
  final Store store;
  final Exercise x;
  @override
  State<_LoadField> createState() => _LoadFieldState();
}

class _LoadFieldState extends State<_LoadField> {
  late final _c = TextEditingController(text: _fmt(widget.store.loadOf(widget.x.id)));
  String _fmt(double? v) => v == null ? '' : kgFmt(v);

  @override
  void didUpdateWidget(_LoadField old) {
    super.didUpdateWidget(old);
    if (old.x.id != widget.x.id) _c.text = _fmt(widget.store.loadOf(widget.x.id));
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.x;
    return Panel(
      child: Row(children: [
        Expanded(
          child: Text(
            x.eq == 'barra' || x.eq == 'paralelas' ? 'Lastre extra (kg, opcional)' : 'Peso usado (${x.eq == 'mancuernas' ? 'kg por mancuerna' : 'kg en total'})',
            style: kSmall,
          ),
        ),
        SizedBox(
          width: 96,
          child: TextField(
            controller: _c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            decoration: const InputDecoration(hintText: '—', suffixText: 'kg'),
            onChanged: (t) => widget.store.setLoad(x.id, double.tryParse(t.replaceAll(',', '.'))),
          ),
        ),
      ]),
    );
  }
}

/// Por qué esta rutina, cardio, cómo progresar y ajustes por el perfil.
class PlanInfoPage extends StatelessWidget {
  const PlanInfoPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final p = store.profile!;
    final cycle = store.cycleInfo();
    final plan = store.planFor(cycle.cycle);
    final d = store.day < plan.days.length ? store.day : 0;
    final day = plan.days[d];
    final next = store.planFor(Cycle(week: 1, block: cycle.block + 1)).days;
    final nd = d < next.length ? next[d] : null;
    final changes = <(String, String)>[
      if (nd != null)
        for (final ne in nd.exercises)
          if (day.exercises.where((x) => x.slot == ne.slot).firstOrNull case final ce? when ce.ex.id != ne.ex.id) (ce.ex.name, ne.ex.name),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Sobre tu plan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(plan.split.name, style: kH3),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Tag(plan.styleName),
                Tag(kLabels['nivel']![p.nivel]!, color: kCyan),
                Tag(kLabels['lugar']![p.lugar]!, color: kCyan),
                Tag('${p.duracion >= 75 ? '75+' : p.duracion} min', color: kCyan),
              ]),
            ]),
          ),
          const SectionTitle('¿Por qué esta rutina?'),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RichB('<b>${plan.styleName}.</b> ${plan.styleWhy}'),
              const SizedBox(height: 8),
              Text(plan.split.why, style: kSmall),
              const SizedBox(height: 8),
              RichB(
                  'Semana tipo: ${plan.days.map((x) => '<b>${x.weekday}</b> ${x.name}').join(' · ')}. Los demás días son de descanso o cardio suave. Puedes mover los días, pero intenta no entrenar el mismo grupo muscular dos días seguidos.',
                  style: kMutedSmall),
              const SizedBox(height: 8),
              Text(
                  'Repites los mismos ejercicios 4 semanas para poder subir peso; cada semana cambian series, repeticiones e intensidad, y al terminar el ciclo cambian los ejercicios.${p.objetivo == 'fuerza' ? ' En fuerza, los ejercicios básicos (sentadilla, press, remo, peso muerto…) se mantienen 2 ciclos (8 semanas) para que puedas progresar en ellos; los demás cambian cada ciclo.' : ''}',
                  style: kMutedSmall),
            ]),
          ),
          if (changes.isNotEmpty) ...[
            SectionTitle('🔮 Qué cambia en el próximo ciclo (Día ${d + 1})'),
            Panel(
              child: Column(children: [
                for (final (a, b) in changes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text(a, style: kMutedSmall)),
                      const Icon(Icons.arrow_forward, size: 16, color: kMuted),
                      const SizedBox(width: 6),
                      Expanded(child: Text(b, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
                    ]),
                  ),
              ]),
            ),
          ],
          if (plan.notes.isNotEmpty) ...[
            const SectionTitle('Ajustes según tu perfil'),
            Panel(border: kInfo.withValues(alpha: .35), child: Bullets(plan.notes)),
          ],
          const SectionTitle('Cardio'),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Bullets(plan.cardio.items),
              Text(plan.cardio.modes, style: kMutedSmall),
            ]),
          ),
          const SectionTitle('Cómo progresar'),
          Panel(child: Bullets(plan.progression)),
          const SizedBox(height: 8),
          const Text('Fotos de ejercicios: free-exercise-db (dominio público).', style: kMutedSmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
