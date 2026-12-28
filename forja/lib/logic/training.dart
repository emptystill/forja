/// Lógica del entrenamiento que en la web estaba en js/app.js: versión rápida,
/// duración, sugerencias de peso (doble progresión), discos, rachas y medallas.
library;

import 'dart:math' as math;

import 'models.dart';
import 'plan.dart';

// ---------- Formato (español: 1.234,5) ----------

String fmtNum(num n, [int d = 0]) {
  final neg = n < 0;
  final s = n.abs().toStringAsFixed(d);
  final parts = s.split('.');
  final ip = parts[0];
  final b = StringBuffer();
  for (var i = 0; i < ip.length; i++) {
    if (i > 0 && (ip.length - i) % 3 == 0 && ip.length > 4) b.write('.');
    b.write(ip[i]);
  }
  final out = parts.length > 1 ? '$b,${parts[1]}' : '$b';
  return neg ? '-$out' : out;
}

/// Kilos sin decimales si son enteros (20 → "20", 22.5 → "22,5").
String kgFmt(num n) => fmtNum(n, n % 1 != 0 ? 1 : 0);

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'];
const kMonthNames = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

String isoOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String todayIso() => isoOf(DateTime.now());
String tsIso(int ts) => isoOf(DateTime.fromMillisecondsSinceEpoch(ts));
DateTime dateOf(String iso) => DateTime.parse('${iso}T12:00:00');

/// "5 ene 2026"
String fmtDate(String iso) {
  final d = dateOf(iso);
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// "5 ene"
String fmtShort(DateTime d) => '${d.day} ${_months[d.month - 1]}';

int dayStart() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day).millisecondsSinceEpoch;
}

int daysSince(int ts) {
  final d = DateTime.fromMillisecondsSinceEpoch(ts);
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inDays;
}

DateTime mondayOf(DateTime d) {
  final x = DateTime(d.year, d.month, d.day);
  return x.subtract(Duration(days: (x.weekday + 6) % 7));
}

// ---------- Versión rápida y duración ----------

/// Lo esencial del día: máximo 4 ejercicios (principal y multiarticulares) y 2–3 series.
PlanDay quickDay(PlanDay day) {
  int rank(PlanExercise e) => e.role == 'principal'
      ? 0
      : kCompound.contains(e.pattern)
          ? 1
          : e.pattern == 'metabolico'
              ? 3
              : 2;
  final sorted = [...day.exercises]..sort((a, b) {
      final r = rank(a) - rank(b);
      return r != 0 ? r : a.slot - b.slot;
    });
  final keep = sorted.take(4).map((e) => e.slot).toSet();
  final ex = <PlanExercise>[
    for (final e in day.exercises)
      if (keep.contains(e.slot)) _copy(e)..sets = math.min(e.sets, e.role == 'principal' ? 3 : 2),
  ];
  for (final e in ex) {
    final g = e.group;
    if (g == null) continue;
    final partner = ex.any((o) => o != e && o.group != null && o.group![0] == g[0]);
    if (!partner) {
      e.group = null;
      e.rest = '60 s';
      e.restSec = 60;
    }
  }
  return PlanDay(key: day.key, name: day.name, type: day.type, weekday: day.weekday, exercises: ex);
}

PlanExercise _copy(PlanExercise e) => PlanExercise(
      slot: e.slot,
      pattern: e.pattern,
      role: e.role,
      ex: e.ex,
      alternatives: e.alternatives,
      sets: e.sets,
      unit: e.unit,
      reps: e.reps,
      rest: e.rest,
      restSec: e.restSec,
      rir: e.rir,
      group: e.group,
    );

/// Minutos aproximados: unos 45 s por serie + descansos + 8 min de calentamiento.
int estMinutes(PlanDay day) {
  var sec = 0;
  for (final e in day.exercises) {
    final work = e.pattern == 'metabolico' ? 60 : 45;
    final rest = e.group != null && e.group!.endsWith('1') ? 10 : (e.restSec == 0 ? 45 : e.restSec);
    sec += e.sets * (work + rest);
  }
  return (sec / 60 / 5).round() * 5 + 8;
}

// ---------- Registro de series y sugerencias ----------

/// Una serie anotada (kg = 0 sin peso; en ejercicios por tiempo, reps = segundos).
class LoggedSet {
  const LoggedSet(this.kg, this.reps);
  final double kg;
  final int reps;
  factory LoggedSet.fromJson(Map j) => LoggedSet((j['kg'] as num? ?? 0).toDouble(), (j['reps'] as num? ?? 0).round());
  Map<String, dynamic> toJson() => {'kg': kg, 'reps': reps};
}

class LoggedSession {
  const LoggedSession(this.ts, this.date, this.sets);
  final int ts;
  final String date;
  final List<LoggedSet> sets;
  factory LoggedSession.fromJson(Map j) => LoggedSession(
        (j['ts'] as num? ?? 0).toInt(),
        j['date'] as String? ?? '',
        [for (final s in j['sets'] as List? ?? const []) LoggedSet.fromJson(s as Map)],
      );
}

enum SetKind { reps, time, rounds }

SetKind kindOf(PlanExercise e) => e.pattern == 'metabolico'
    ? SetKind.rounds
    : RegExp(r' s$').hasMatch(e.reps)
        ? SetKind.time
        : SetKind.reps;

bool hasLoad(PlanExercise e) => e.ex.eq != 'corporal' && kindOf(e) != SetKind.rounds;

(int, int) repRange(String reps) {
  final m = RegExp(r'(\d+)(?:–(\d+))?').firstMatch(reps);
  if (m == null) return (0, 0);
  final lo = int.parse(m[1]!);
  return (lo, m[2] != null ? int.parse(m[2]!) : lo);
}

/// 1RM estimado (Epley).
double e1rm(double kg, int reps) => kg > 0 && reps > 0 ? kg * (1 + (reps > 1 ? math.min(reps, 12) / 30 : 0)) : 0;

double roundTo(double v, double step) => math.max(step, (v / step).round() * step);

String setsText(List<LoggedSet> s, {bool time = false}) =>
    s.map((x) => x.kg != 0 ? '${kgFmt(x.kg)}×${x.reps}' : '${x.reps}${time ? ' s' : ''}').join(' · ');

double increment(PlanExercise e, double kg) {
  if (e.ex.eq == 'mancuernas') return kg < 10 ? 1 : 2;
  if ((e.pattern == 'sentadilla' || e.pattern == 'bisagra') && kg >= 60) return 5;
  return 2.5;
}

String loadHint(Exercise x) => x.eq == 'mancuernas'
    ? 'Anota el peso de <b>cada mancuerna</b> (si usas dos de 10 kg, pon 10).'
    : x.eq == 'barra' || x.eq == 'paralelas'
        ? 'Solo si llevas <b>peso extra</b> (cinturón o mochila con lastre). Con tu peso corporal, déjalo vacío.'
        : 'Anota el peso <b>total</b>: barra + discos, o lo que marque la máquina.';

class Suggestion {
  const Suggestion({this.kg, this.reps, required this.text, this.up = false});
  final double? kg;
  final int? reps;

  /// Puede llevar <b>…</b>.
  final String text;
  final bool up;
}

/// Doble progresión: primero más repeticiones; cuando llegas al tope del rango en todas las series, más peso.
Suggestion suggest(PlanExercise e, bool deload, List<LoggedSession> hist, double? savedLoad) {
  final kind = kindOf(e), load = hasLoad(e);
  final (lo, hi) = repRange(e.reps);
  final last = hist.isEmpty ? null : hist.last;
  final goal = kind == SetKind.reps ? hi : lo;
  if (kind == SetKind.rounds) return Suggestion(text: 'Haz ${e.sets} rondas de ${e.reps}. Marca cada ronda al terminarla.');
  if (last == null) {
    final kg = savedLoad;
    return Suggestion(
      kg: kg,
      reps: goal,
      text: load
          ? '${kg != null && kg != 0 ? 'Último peso anotado: ${kgFmt(kg)} kg. ' : 'Primera vez: '}elige un peso con el que hagas ${e.reps}${kind == SetKind.time ? '' : ' repeticiones'} y te queden unas ${e.rir ?? 2} en reserva.'
          : 'Primera vez: anota ${kind == SetKind.time ? 'cuántos segundos aguantas' : 'cuántas repeticiones haces'} en cada serie.',
    );
  }
  final lastTxt = 'La última vez (${fmtDate(last.date)}): ${setsText(last.sets, time: kind == SetKind.time)}.';
  if (!load) {
    final total = last.sets.fold<int>(0, (a, s) => a + s.reps);
    final avg = last.sets.isEmpty ? 0 : (total / last.sets.length).round();
    return Suggestion(
      reps: math.max(goal, avg),
      text: '$lastTxt ${kind == SetKind.time ? 'Intenta aguantar un poco más' : 'Intenta superar el total de $total repeticiones'}.',
    );
  }
  final work = last.sets.fold<double>(0, (a, s) => math.max(a, s.kg));
  if (work == 0) return Suggestion(reps: goal, text: '$lastTxt Anota el peso que uses hoy.');
  final atWork = last.sets.where((s) => s.kg == work).toList();
  final step = e.ex.eq == 'mancuernas' ? 1.0 : 2.5;
  final gap = last.ts != 0 ? daysSince(last.ts) : 0;
  if (gap > 14) {
    final kg = roundTo(work * (gap > 28 ? 0.8 : 0.9), step);
    return Suggestion(
        kg: kg,
        reps: lo,
        text: '$lastTxt Llevas <b>$gap días</b> sin hacer este ejercicio: <b>empieza con ${kgFmt(kg)} kg</b> y sube en las próximas sesiones si te sientes bien.');
  }
  if (deload) {
    final kg = roundTo(work * 0.9, step);
    return Suggestion(kg: kg, reps: lo, text: '$lastTxt Semana de descarga: baja a unos ${kgFmt(kg)} kg y termina cada serie con energía de sobra.');
  }
  if (kind == SetKind.reps && atWork.length >= math.min(e.sets, last.sets.length) && atWork.every((s) => s.reps >= hi)) {
    final kg = work + increment(e, work);
    return Suggestion(
        kg: kg, reps: lo, up: true, text: '$lastTxt Llegaste a $hi en todas las series: <b>sube a ${kgFmt(kg)} kg</b> (empieza por $lo repeticiones).');
  }
  if (kind == SetKind.reps && atWork.where((s) => s.reps < lo).length > atWork.length / 2) {
    final prev = hist.length >= 2 ? hist[hist.length - 2] : null;
    final prevLow = prev != null &&
        prev.sets.fold<double>(0, (a, s) => math.max(a, s.kg)) == work &&
        prev.sets.where((s) => s.reps < lo).length > prev.sets.length / 2;
    if (prevLow) {
      final kg = roundTo(work * 0.9, step);
      return Suggestion(kg: kg, reps: lo, text: '$lastTxt Dos sesiones sin llegar a $lo: <b>baja a ${kgFmt(kg)} kg</b> y vuelve a subir poco a poco.');
    }
    return Suggestion(kg: work, reps: lo, text: '$lastTxt Mantén ${kgFmt(work)} kg e intenta llegar a $lo repeticiones en cada serie.');
  }
  final best = atWork.fold<int>(0, (a, s) => math.max(a, s.reps));
  return Suggestion(
    kg: work,
    reps: math.min(hi, best + (kind == SetKind.reps ? 1 : 0)),
    text: '$lastTxt Mantén <b>${kgFmt(work)} kg</b> y suma una repetición por serie hasta llegar a $hi${kind == SetKind.time ? ' s' : ''}.',
  );
}

// ---------- Calculadora de discos ----------

bool isBarbell(Exercise x) =>
    x.eq == 'gym' && RegExp(r'\bbarra\b').hasMatch(x.name) && !RegExp(r'barra baja|dominad', caseSensitive: false).hasMatch(x.name);

const kPlates = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];

/// Discos por lado y lo que sobra (kg que no salen con discos normales).
(List<double>, double) platesFor(double kg, double bar) {
  var side = (kg - bar) / 2;
  final out = <double>[];
  for (final pl in kPlates) {
    while (side >= pl - 1e-9) {
      out.add(pl);
      side -= pl;
    }
  }
  return (out, (side * 2 * 100).round() / 100);
}

// ---------- Historial, rachas y medallas ----------

class HistoryEntry {
  const HistoryEntry(this.raw);
  final Map<String, dynamic> raw;
  String get date => raw['date'] as String? ?? '';
  int get ts => (raw['ts'] as num?)?.toInt() ?? 0;
  String get name => raw['name'] as String? ?? '';
  int get done => (raw['done'] as num?)?.toInt() ?? 0;
  int get total => (raw['total'] as num?)?.toInt() ?? 0;
  int? get week => (raw['week'] as num?)?.toInt();
  int get block => (raw['block'] as num?)?.toInt() ?? 0;
  int get sets => (raw['sets'] as num?)?.toInt() ?? 0;
  int get volume => (raw['volume'] as num?)?.toInt() ?? 0;
  int get min => (raw['min'] as num?)?.toInt() ?? 0;
}

class StreakInfo {
  const StreakInfo(this.streak, this.best, this.thisWeek, this.goal);
  final int streak, best, thisWeek, goal;
}

StreakInfo streakInfo(List<HistoryEntry> history, int goal) {
  final perWeek = <String, int>{};
  for (final h in history) {
    if (h.date.isEmpty) continue;
    final k = isoOf(mondayOf(dateOf(h.date)));
    perWeek[k] = (perWeek[k] ?? 0) + 1;
  }
  final thisMon = mondayOf(DateTime.now());
  final thisWeek = perWeek[isoOf(thisMon)] ?? 0;
  var streak = thisWeek >= goal ? 1 : 0;
  var d = thisMon;
  while (true) {
    d = DateTime(d.year, d.month, d.day - 7);
    if ((perWeek[isoOf(d)] ?? 0) >= goal) {
      streak++;
    } else {
      break;
    }
  }
  var best = 0, run = 0;
  final keys = perWeek.keys.toList()..sort();
  if (keys.isNotEmpty) {
    var w = mondayOf(dateOf(keys.first));
    while (!w.isAfter(thisMon)) {
      if ((perWeek[isoOf(w)] ?? 0) >= goal) {
        run++;
        best = math.max(best, run);
      } else if (isoOf(w) != isoOf(thisMon)) {
        run = 0;
      }
      w = DateTime(w.year, w.month, w.day + 7);
    }
  }
  return StreakInfo(streak, math.max(best, streak), thisWeek, goal);
}

class WeekStats {
  const WeekStats(this.n, this.sets, this.vol, this.min, this.prs, this.dw);
  final int n, sets, vol, min, prs;
  final double? dw;
}

WeekStats weekStats(DateTime mon, List<HistoryEntry> history, Map<String, List<LoggedSession>> log, List<(String, double)> weights) {
  final a = mon, b = DateTime(mon.year, mon.month, mon.day + 7);
  bool inW(String d) {
    final t = dateOf(d);
    return !t.isBefore(a) && t.isBefore(b);
  }

  final hs = history.where((h) => h.date.isNotEmpty && inW(h.date));
  var prs = 0;
  for (final hist in log.values) {
    var best = 0.0;
    for (final h in hist) {
      final m = h.sets.fold<double>(0, (x, s) => math.max(x, s.kg));
      if (h.date.isNotEmpty && inW(h.date) && best > 0 && m > best) prs++;
      best = math.max(best, m);
    }
  }
  final bIso = isoOf(b);
  final ws = weights.where((w) => w.$1.compareTo(bIso) < 0).toList();
  final wEnd = ws.isEmpty ? null : ws.last;
  (String, double)? wStart;
  for (final w in ws.reversed) {
    if (dateOf(w.$1).isBefore(a)) {
      wStart = w;
      break;
    }
  }
  return WeekStats(
    hs.length,
    hs.fold(0, (x, h) => x + h.sets),
    hs.fold(0, (x, h) => x + h.volume),
    hs.fold(0, (x, h) => x + h.min),
    prs,
    wEnd != null && wStart != null && inW(wEnd.$1) ? wEnd.$2 - wStart.$2 : null,
  );
}

class Medal {
  const Medal(this.id, this.icon, this.name, this.cur, this.goal);
  final String id, icon, name;
  final num cur, goal;
  bool get ok => cur >= goal;
}

List<Medal> medalList({
  required int sessions,
  required int bestStreak,
  required double tons,
  required int ups,
  required int cycles,
  required int photos,
  required int measures,
  required bool backup,
}) =>
    [
      Medal('s1', '🎯', 'Primer entrenamiento', sessions, 1),
      Medal('s10', '💪', '10 entrenamientos', sessions, 10),
      Medal('s25', '🔥', '25 entrenamientos', sessions, 25),
      Medal('s50', '⚡', '50 entrenamientos', sessions, 50),
      Medal('s100', '👑', '100 entrenamientos', sessions, 100),
      Medal('w2', '📅', '2 semanas cumpliendo', bestStreak, 2),
      Medal('w4', '🗓️', '4 semanas seguidas', bestStreak, 4),
      Medal('w8', '🏆', '8 semanas seguidas', bestStreak, 8),
      Medal('w12', '💎', '12 semanas seguidas', bestStreak, 12),
      Medal('c1', '🔄', 'Primer ciclo completo', cycles, 1),
      Medal('c3', '🌀', '3 ciclos completos', cycles, 3),
      Medal('u5', '📈', 'Subiste peso en 5 ejercicios', ups, 5),
      Medal('u15', '🚀', 'Subiste peso en 15 ejercicios', ups, 15),
      Medal('t10', '🏋️', '10 toneladas movidas', tons, 10),
      Medal('t50', '🦾', '50 toneladas movidas', tons, 50),
      Medal('t100', '🐘', '100 toneladas movidas', tons, 100),
      Medal('ph', '📸', 'Primera foto de progreso', photos, 1),
      Medal('me', '📏', 'Primeras medidas', measures, 1),
      Medal('bk', '💾', 'Primera copia de seguridad', backup ? 1 : 0, 1),
    ];
