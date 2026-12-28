/// Generación de rutinas. Traducción fiel de js/logic.js de la versión web:
/// test/logic_parity_test.dart compara el resultado con 400 perfiles.
library;

import 'dart:math' as math;

import 'models.dart';

const kCompound = ['sentadilla', 'bisagra', 'empuje_h', 'empuje_v', 'tiron_h', 'tiron_v', 'zancada'];
const _fallback = {
  'empuje_v': 'empuje_h',
  'tiron_v': 'tiron_h',
  'zancada': 'sentadilla',
  'femoral': 'bisagra',
  'hombro_post': 'tiron_h',
  'tiron_h': 'hombro_post',
  'triceps': 'empuje_h',
  'biceps': 'tiron_h',
  'empuje_h': 'triceps',
  'pecho_aisl': 'empuje_h',
  'cuad_aisl': 'sentadilla',
  'acarreo': 'core',
};
const _levelNum = {'principiante': 1, 'intermedio': 2, 'avanzado': 3};

const kLabels = {
  'objetivo': {'grasa': 'Perder grasa', 'musculo': 'Ganar músculo', 'fuerza': 'Ganar fuerza', 'salud': 'Salud y condición física'},
  'nivel': {'principiante': 'Principiante', 'intermedio': 'Intermedio', 'avanzado': 'Avanzado'},
  'lugar': {'gym': 'Gimnasio', 'mancuernas': 'Casa con mancuernas', 'calistenia': 'Parque / calistenia', 'corporal': 'Sin equipo'},
};

class _Tpl {
  const _Tpl(this.name, this.type, this.slots);
  final String name;
  final String type;
  final List<String> slots;
}

const _t = {
  'FB_A': _Tpl('Cuerpo completo A', 'full', ['sentadilla', 'empuje_h', 'tiron_h', 'bisagra+1', 'hombro_lat', 'core', 'triceps']),
  'FB_B': _Tpl('Cuerpo completo B', 'full', ['bisagra', 'empuje_v', 'tiron_v', 'zancada', 'hombro_post', 'core+1', 'biceps']),
  'FB_C': _Tpl('Cuerpo completo C', 'full', ['sentadilla+1', 'empuje_h+1', 'tiron_v+1', 'femoral', 'tiron_h+1', 'core+3', 'gemelos']),
  'UP_A': _Tpl('Tren superior A', 'upper', ['empuje_h', 'tiron_h', 'empuje_v', 'tiron_v', 'hombro_lat', 'biceps', 'triceps']),
  'LO_A': _Tpl('Tren inferior A', 'lower', ['sentadilla', 'bisagra+1', 'zancada', 'femoral', 'gemelos', 'core']),
  'UP_B': _Tpl('Tren superior B', 'upper', ['empuje_h+1', 'tiron_v+1', 'empuje_v+1', 'tiron_h+1', 'hombro_post', 'biceps+1', 'triceps+1']),
  'LO_B': _Tpl('Tren inferior B', 'lower', ['bisagra', 'sentadilla+1', 'zancada+1', 'femoral+1', 'gemelos', 'core+1']),
  'PUSH_A': _Tpl('Empuje: pecho, hombro y tríceps', 'upper', ['empuje_h', 'empuje_v', 'empuje_h+2', 'hombro_lat', 'triceps', 'triceps+1']),
  'PULL_A': _Tpl('Tirón: espalda y bíceps', 'upper', ['tiron_v', 'tiron_h', 'tiron_h+1', 'hombro_post', 'biceps', 'biceps+1', 'core']),
  'LEGS_A': _Tpl('Piernas y glúteos', 'lower', ['sentadilla', 'bisagra', 'zancada', 'femoral', 'gemelos', 'core+1']),
  'PUSH_B': _Tpl('Empuje B: hombro y pecho', 'upper', ['empuje_v+1', 'empuje_h+1', 'empuje_h+3', 'hombro_lat+1', 'triceps+2', 'core+2']),
  'PULL_B': _Tpl('Tirón B: espalda', 'upper', ['tiron_h+2', 'tiron_v+1', 'tiron_v+2', 'hombro_post+1', 'biceps+2', 'core+3']),
  'LEGS_B': _Tpl('Piernas B: glúteo y femoral', 'lower', ['bisagra+1', 'sentadilla+1', 'zancada+1', 'femoral+1', 'gemelos+1', 'core+4']),
};

const kSplits = {
  2: Split(
    days: ['FB_A', 'FB_B'],
    week: ['Lunes', 'Jueves'],
    name: 'Cuerpo completo (2 días)',
    why: 'Con 2 días, entrenar todo el cuerpo en cada sesión es lo más eficiente: cada músculo recibe estímulo 2 veces por semana, que es lo que la evidencia muestra que funciona mejor que 1 vez.',
  ),
  3: Split(
    days: ['FB_A', 'FB_B', 'FB_C'],
    week: ['Lunes', 'Miércoles', 'Viernes'],
    name: 'Cuerpo completo (3 días)',
    why: 'Tres sesiones de cuerpo completo con un día de descanso entre ellas: cada músculo se trabaja 3 veces por semana con buena recuperación. Es la estructura más recomendada para principiantes y muy eficaz para cualquier nivel.',
  ),
  4: Split(
    days: ['UP_A', 'LO_A', 'UP_B', 'LO_B'],
    week: ['Lunes', 'Martes', 'Jueves', 'Viernes'],
    name: 'Torso / Pierna (4 días)',
    why: 'Dividir en tren superior e inferior permite más volumen por sesión manteniendo una frecuencia de 2 veces por semana por músculo, con descanso suficiente entre sesiones similares.',
  ),
  5: Split(
    days: ['UP_A', 'LO_A', 'PUSH_A', 'PULL_A', 'LEGS_A'],
    week: ['Lunes', 'Martes', 'Jueves', 'Viernes', 'Sábado'],
    name: 'Torso / Pierna + Empuje / Tirón / Pierna (5 días)',
    why: 'Combina un bloque torso/pierna con uno empuje/tirón/pierna: cada grupo muscular se entrena unas 2 veces por semana y el miércoles descansas para recuperar.',
  ),
  6: Split(
    days: ['PUSH_A', 'PULL_A', 'LEGS_A', 'PUSH_B', 'PULL_B', 'LEGS_B'],
    week: ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado'],
    name: 'Empuje / Tirón / Pierna x2 (6 días)',
    why: 'La clásica división empuje/tirón/pierna repetida dos veces: alto volumen y frecuencia 2 por músculo. Exige buen descanso y alimentación; por eso es más adecuada para niveles intermedio/avanzado.',
  ),
};

const kWeekdays = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

String _weekdayOf(String name, int inicio) => kWeekdays[(kWeekdays.indexOf(name) + inicio) % 7];

const _goalPref = {
  'fuerza': ['press_banca', 'press_militar', 'sentadilla_barra', 'peso_muerto', 'peso_muerto_rumano', 'remo_barra', 'dominadas', 'dominadas_negativas', 'hip_thrust', 'sentadilla_goblet', 'press_mancuernas', 'press_hombro_mancuernas', 'flexiones', 'fondos_paralelas', 'curl_barra', 'bulgara', 'elevacion_piernas', 'plancha', 'remo_mancuerna'],
  'musculo': ['press_inclinado_mancuernas', 'press_maquina', 'press_hombro_mancuernas', 'press_hombro_maquina', 'prensa', 'hip_thrust', 'remo_polea', 'remo_pecho_apoyado', 'jalon', 'dominadas_asistidas', 'pmr_mancuernas', 'bulgara', 'curl_femoral', 'elev_lateral_polea', 'elev_laterales', 'curl_polea', 'curl_martillo', 'ext_polea', 'press_frances', 'cruce_poleas', 'peck_deck', 'extension_cuad', 'flexiones_inclinadas', 'flexiones_pausa', 'curl_deslizante'],
  'grasa': ['sentadilla_goblet', 'press_mancuernas', 'remo_mancuerna', 'zancada_caminando', 'zancada_inversa', 'step_up', 'pmr_mancuernas', 'flexiones', 'remo_invertido', 'press_hombro_mancuernas', 'kb_swing', 'mountain_climbers', 'bici_intervalos', 'dead_bug', 'plancha', 'hip_thrust_mancuerna', 'jalon'],
  'salud': ['sentadilla_caja', 'sentadilla_goblet', 'step_up', 'press_maquina', 'flexiones_inclinadas', 'remo_polea', 'remo_toalla', 'remo_pecho_apoyado', 'jalon', 'puente_gluteo', 'hip_thrust_mancuerna', 'bird_dog', 'dead_bug', 'plancha_lateral', 'paseo_granjero', 'face_pull', 'pajaros', 'elevacion_talones', 'press_hombro_maquina', 'marcha_rodillas'],
};

const kGoalStyle = {
  'fuerza': (
    'Estilo fuerza',
    'Pocos ejercicios centrados en los básicos (sentadilla, press, peso muerto, remo, dominadas). El primero de cada día es el ejercicio principal ⭐: pocas repeticiones, mucho peso y descansos largos. Los ejercicios principales se mantienen 2 ciclos seguidos para que puedas medir cuánto subes; los accesorios rotan cada ciclo.'
  ),
  'musculo': (
    'Estilo hipertrofia',
    'Más ejercicios y más series por músculo, con máquinas y ejercicios de aislamiento (aperturas, extensiones, curls) para trabajar cada músculo desde varios ángulos. Los ejercicios rotan cada ciclo de 4 semanas para dar estímulos nuevos.'
  ),
  'grasa': (
    'Estilo quema de grasa',
    'Superseries: haces dos ejercicios seguidos (A1 y A2) y descansas al terminar el par. Así haces más trabajo en menos tiempo y mantienes el pulso alto. Los descansos se acortan semana a semana y al final hay un finalizador de intervalos.'
  ),
  'salud': (
    'Estilo salud y funcional',
    'Movimientos útiles para la vida diaria (sentarse y levantarse, subir escalones, cargar peso), con trabajo de core y estabilidad y un volumen moderado que se tolera bien. Incluye un acarreo (paseo del granjero), uno de los ejercicios más completos para postura y agarre.'
  ),
};

const _phases = ['Adaptación', 'Acumulación', 'Intensificación', 'Descarga'];
const _phaseDesc = {
  'fuerza': ['Pesos cómodos (deja 3 repeticiones en reserva) para afinar la técnica de los básicos.', 'Menos repeticiones y más peso en el ejercicio principal.', 'La semana más pesada: series de 3 repeticiones con muy buena técnica.', 'Descarga: menos series y peso ligero. Te recuperas y vuelves más fuerte al siguiente ciclo.'],
  'musculo': ['Volumen moderado y lejos del fallo para preparar los músculos.', 'Subimos a 4 series en los ejercicios principales.', 'Más cerca del fallo (RIR 1) y más series en accesorios: la semana de mayor estímulo.', 'Descarga: la mitad de series. Aquí es donde el músculo se recupera y crece.'],
  'grasa': ['Descansos de 90 s para coger el ritmo de las superseries.', 'Descansos más cortos: más trabajo en menos tiempo.', 'Máxima densidad: descansos cortos y finalizador más largo.', 'Descarga: menos series para recuperar energía. Mantén los pasos diarios.'],
  'salud': ['Pocas series para empezar con buenas sensaciones.', 'Añadimos una serie a los ejercicios principales.', 'Más series y descansos algo más cortos.', 'Descarga: semana suave para recuperar.'],
};
const _beginnerW4 =
    'Consolidación: repite las cargas de la semana pasada intentando hacer 1 repetición más. Los principiantes aún no necesitan descarga.';

typedef _Row = (int sets, String reps, int rir, String rest, int restSec);

/// [series, repeticiones, RIR, descanso, segundos] por semana (1, 2, 3, descarga).
const Map<String, Map<String, List<_Row>>> _w = {
  'fuerza': {
    'principal': [(5, '5', 3, '3 min', 180), (5, '4', 2, '3 min', 180), (5, '3', 1, '3–4 min', 210), (3, '3', 4, '2 min', 120)],
    'comp': [(4, '6', 3, '2–3 min', 150), (4, '5', 2, '2–3 min', 150), (4, '4', 2, '2–3 min', 150), (2, '5', 4, '2 min', 120)],
    'acc': [(3, '8–10', 2, '90 s', 90), (3, '8–10', 2, '90 s', 90), (3, '8–10', 1, '90 s', 90), (2, '8–10', 4, '90 s', 90)],
  },
  'musculo': {
    'comp': [(3, '8–10', 3, '2 min', 120), (4, '8–10', 2, '2 min', 120), (4, '6–8', 1, '2 min', 120), (2, '8–10', 4, '90 s', 90)],
    'acc': [(3, '12–15', 2, '75 s', 75), (3, '10–12', 2, '75 s', 75), (4, '10–12', 1, '75 s', 75), (2, '12–15', 4, '60 s', 60)],
  },
  'grasa': {
    'comp': [(3, '10–12', 3, '90 s', 90), (3, '10–12', 2, '75 s', 75), (4, '10–12', 2, '60 s', 60), (2, '10–12', 4, '60 s', 60)],
    'acc': [(3, '12–15', 2, '60 s', 60), (3, '12–15', 2, '45 s', 45), (3, '15', 1, '45 s', 45), (2, '12–15', 4, '45 s', 45)],
  },
  'salud': {
    'comp': [(2, '12', 3, '75 s', 75), (3, '10–12', 3, '75 s', 75), (3, '10–12', 2, '60 s', 60), (2, '10', 4, '60 s', 60)],
    'acc': [(2, '12–15', 3, '60 s', 60), (2, '12–15', 2, '60 s', 60), (3, '12–15', 2, '60 s', 60), (2, '12', 4, '60 s', 60)],
  },
};

const _unilateral = ['zancada_caminando', 'bulgara', 'zancada_inversa', 'step_up', 'pmr_una_pierna', 'puente_una_pierna', 'remo_mancuerna'];
const _homeOnly = ['remo_toalla', 'remo_mochila', 'press_mochila', 'curl_mochila', 'sentadilla_mochila', 'pmr_mochila', 'elev_laterales_botellas', 'elev_lateral_mochila', 'paseo_mochilas', 'curl_deslizante', 'fondos_banco'];

String _baseOf(String s) => s.split('+').first;

int _slotsForDuration(int min, String level) {
  final n = min <= 30 ? 4 : min <= 45 ? 5 : min <= 60 ? 6 : 7;
  return level == 'principiante' ? math.min(n, 5) : n;
}

List<String> _equipmentOf(String lugar) => lugar == 'gym'
    ? ['gym', 'mancuernas', 'corporal', 'barra', 'paralelas']
    : lugar == 'mancuernas'
        ? ['mancuernas', 'corporal']
        : lugar == 'calistenia'
            ? ['corporal', 'barra', 'paralelas']
            : ['corporal'];

List<String> allowedEquipment(Profile p) {
  final eq = <String>[];
  for (final l in p.lugares) {
    for (final e in _equipmentOf(l)) {
      if (!eq.contains(e)) eq.add(e);
    }
  }
  if (p.barra && !eq.contains('barra')) eq.add('barra');
  if (p.paralelas && !eq.contains('paralelas')) eq.add('paralelas');
  return eq;
}

double bmiOf(Profile p) => p.peso / math.pow(p.altura / 100, 2);

List<String> avoidTags(Profile p) {
  final tags = [...p.lesiones];
  if (bmiOf(p) >= 32 || tags.contains('rodilla') || p.edad >= 65) tags.add('impacto');
  return tags;
}

/// La base de datos de ejercicios por patrón de movimiento.
class ExerciseDb {
  ExerciseDb(this.byPattern) : byId = {for (final l in byPattern.values) for (final e in l) e.id: e};

  final Map<String, List<Exercise>> byPattern;
  final Map<String, Exercise> byId;

  factory ExerciseDb.fromJson(Map<String, dynamic> j) => ExerciseDb({
        for (final e in j.entries)
          e.key: [for (final x in e.value as List) Exercise.fromJson(Map<String, dynamic>.from(x as Map))],
      });

  List<Exercise> candidates(String pattern, Profile p) {
    final eq = allowedEquipment(p);
    final avoid = avoidTags(p);
    final lvl = _levelNum[p.nivel] ?? 1;
    final base = (byPattern[pattern] ?? const <Exercise>[])
        .where((e) => eq.contains(e.eq) && !e.avoid.any(avoid.contains))
        .toList();
    final byLevel = base.where((e) => e.lvl <= lvl).toList();
    var list = byLevel.isNotEmpty ? byLevel : base;
    final calis = p.lugares.contains('calistenia');
    final withWeights = p.lugares.any((l) => l == 'gym' || l == 'mancuernas');
    if (calis && !withWeights) {
      final outdoor = list.where((e) => !_homeOnly.contains(e.id)).toList();
      if (outdoor.isNotEmpty) list = outdoor;
    } else if (!calis && p.lugar != 'corporal' && !const ['core', 'metabolico', 'acarreo'].contains(pattern)) {
      final loaded = list.where((e) => e.eq != 'corporal').toList();
      if (loaded.length >= 2) list = loaded;
    }
    final pref = _goalPref[p.objetivo] ?? const <String>[];
    final ordered = [...list.where((e) => pref.contains(e.id)), ...list.where((e) => !pref.contains(e.id))];
    if (!calis) return ordered;
    bool bars(Exercise e) => e.eq == 'barra' || e.eq == 'paralelas';
    if (!withWeights) return [...ordered.where(bars), ...ordered.where((e) => !bars(e))];
    // Pesas y calistenia a la vez: se alternan, así cada día y cada ciclo mezclan las dos cosas
    final weights = ordered.where((e) => e.eq != 'corporal' && !bars(e)).toList();
    var body = [...ordered.where(bars), ...ordered.where((e) => e.eq == 'corporal')];
    final real = body.where((e) => !_homeOnly.contains(e.id)).toList(); // con pesas no hace falta la mochila ni la toalla
    if (real.isNotEmpty) body = real;
    // Con pesas a mano, las variantes fáciles sin peso aportan poco: primero las más exigentes
    body = [for (var l = 3; l >= 1; l--) ...body.where((e) => e.lvl == l), ...body.where((e) => e.lvl < 1 || e.lvl > 3)];
    return [
      for (var i = 0; i < math.max(weights.length, body.length); i++) ...[
        if (i < weights.length) weights[i],
        if (i < body.length) body[i],
      ],
    ];
  }

  List<String> _buildSlots(_Tpl tpl, Profile p, int di, int maxSlots) {
    final all = tpl.slots;
    bool isComp(String s) => kCompound.contains(_baseOf(s));
    bool isCore(String s) => _baseOf(s) == 'core';
    final coreSlot = 'core+$di';
    if (p.objetivo == 'fuerza') {
      final n = math.max(3, maxSlots - 1);
      final main = [...all.where(isComp), ...all.where((s) => !isComp(s) && !isCore(s))].take(n - 1);
      return [...main, coreSlot];
    }
    if (p.objetivo == 'musculo') {
      final iso = tpl.type == 'upper'
          ? 'pecho_aisl'
          : tpl.type == 'lower'
              ? 'cuad_aisl'
              : di.isOdd
                  ? 'cuad_aisl'
                  : 'pecho_aisl';
      final comps = all.where(isComp).take(3).toList();
      final rest = all.where((s) => !comps.contains(s) && !isCore(s));
      final n = math.min(p.nivel == 'principiante' ? 6 : 8, maxSlots + (p.duracion >= 60 ? 1 : 0));
      return [...[...comps, iso, ...rest].take(n - 1), coreSlot];
    }
    if (p.objetivo == 'grasa') {
      final n = math.min(7, maxSlots + 1);
      final slots = all.where((s) => !isCore(s)).take(n - 1).toList()..add(coreSlot);
      if (p.duracion >= 45) slots.add('metabolico');
      return slots;
    }
    final main = all.where((s) => !isCore(s)).take(math.max(2, maxSlots - 2));
    return [...main, 'acarreo', coreSlot];
  }

  Plan generatePlan(Profile p, {Map<String, int> swaps = const {}, Cycle cycle = const Cycle()}) {
    final split = kSplits[p.dias] ?? kSplits[3]!;
    final maxSlots = _slotsForDuration(p.duracion, p.nivel);
    final beginner = p.nivel == 'principiante';
    final days = <PlanDay>[];
    for (var di = 0; di < split.days.length; di++) {
      final key = split.days[di];
      final tpl = _t[key]!;
      final used = <String>{};
      final slots = _buildSlots(tpl, p, di, maxSlots);
      final exercises = <PlanExercise>[];
      for (var si = 0; si < slots.length; si++) {
        final parts = slots[si].split('+');
        final slotPattern = parts[0];
        final variant = parts.length > 1 ? int.parse(parts[1]) : 0;
        final role = p.objetivo == 'fuerza' && si == 0 ? 'principal' : null;
        final keepLonger = p.objetivo == 'fuerza' && kCompound.contains(slotPattern);
        final rotation = keepLonger ? cycle.block ~/ 2 : cycle.block;
        final offset = (swaps['${cycle.block}:$di-$si'] ?? 0) + rotation;
        var pattern = slotPattern;
        var list = <Exercise>[];
        Exercise? chosen;
        for (final pat in [slotPattern, _fallback[slotPattern]]) {
          if (pat == null) continue;
          final l = candidates(pat, p);
          for (var k = 0; k < l.length; k++) {
            final cand = l[(variant + offset + k) % l.length];
            if (!used.contains(cand.id)) {
              chosen = cand;
              break;
            }
          }
          if (chosen != null) {
            pattern = pat;
            list = l;
            break;
          }
        }
        if (chosen == null) continue;
        used.add(chosen.id);
        exercises.add(_scheme(p, pattern, chosen, role, cycle, si, list.length));
      }
      if (p.objetivo == 'grasa') {
        final lifts = exercises.where((e) => e.pattern != 'metabolico' && e.pattern != 'core').toList();
        for (var i = 0; i + 1 < lifts.length; i += 2) {
          final letter = String.fromCharCode(65 + i ~/ 2);
          final a = lifts[i], b = lifts[i + 1];
          a.group = '${letter}1';
          b.group = '${letter}2';
          a.sets = b.sets = math.max(a.sets, b.sets);
          a.rest = 'sin descanso → ${letter}2';
          a.restSec = 15;
        }
      }
      days.add(PlanDay(key: key, name: tpl.name, type: tpl.type, weekday: _weekdayOf(split.week[di], p.inicio), exercises: exercises));
    }
    final w = cycle.week - 1;
    final style = kGoalStyle[p.objetivo] ?? kGoalStyle['salud']!;
    return Plan(
      split: split,
      styleName: style.$1,
      styleWhy: style.$2,
      phase: Phase(
        week: cycle.week,
        block: cycle.block,
        name: beginner && cycle.week == 4 ? 'Consolidación' : _phases[w],
        desc: beginner && cycle.week == 4 ? _beginnerW4 : (_phaseDesc[p.objetivo] ?? _phaseDesc['salud']!)[w],
        deload: !beginner && cycle.week == 4,
      ),
      days: days,
      warmup: warmupFor(p),
      cooldown: kCooldown,
      cardio: cardioFor(p),
      progression: progressionFor(p),
      notes: notesFor(p),
    );
  }

  PlanExercise _scheme(Profile p, String pattern, Exercise ex, String? role, Cycle cycle, int slot, int alternatives) {
    final beginner = p.nivel == 'principiante';
    final wi = beginner ? const [0, 1, 1, 2][cycle.week - 1] : cycle.week - 1;
    final deload = !beginner && cycle.week == 4;
    int adjRir(int r) => math.min(4, math.max(1, r + (beginner ? 1 : p.nivel == 'avanzado' ? -1 : 0)));
    PlanExercise make(int sets, String unit, String reps, String rest, int restSec, int? rir) => PlanExercise(
          slot: slot,
          pattern: pattern,
          role: role,
          ex: ex,
          alternatives: alternatives,
          sets: sets,
          unit: unit,
          reps: reps,
          rest: rest,
          restSec: restSec,
          rir: rir,
        );

    if (pattern == 'metabolico') {
      final rounds = (beginner ? const [4, 5, 6, 4] : const [5, 6, 8, 4])[cycle.week - 1];
      const wr = ['20 s trabajo / 40 s suave', '30 s trabajo / 30 s suave', '40 s trabajo / 20 s suave', '20 s trabajo / 40 s suave'];
      return make(rounds, 'rondas', wr[deload ? 3 : wi], '—', 30, null);
    }
    if (pattern == 'acarreo') {
      return make(deload ? 2 : 3, 'series', const ['30 s', '40 s', '45 s', '30 s'][deload ? 3 : wi], '60 s', 60, null);
    }
    if (pattern == 'core') {
      if (const ['elevacion_piernas', 'rueda', 'rodillas_paralelas', 'limpiaparabrisas'].contains(ex.id)) {
        return make(deload ? 2 : 3, 'series', const ['8', '10', '12', '8'][deload ? 3 : wi], '60 s', 60, adjRir(2));
      }
      final reps = ex.time
          ? (beginner ? const ['20 s', '25 s', '30 s'] : const ['30 s', '40 s', '45 s', '30 s'])[deload ? 3 : wi]
          : (beginner ? const ['8 por lado', '10 por lado', '10 por lado'] : const ['8 por lado', '10 por lado', '12 por lado', '8 por lado'])[
              deload ? 3 : wi];
      return make(deload ? 2 : 3, 'series', reps, '45 s', 45, null);
    }
    final table = _w[p.objetivo] ?? _w['salud']!;
    final kind = role == 'principal' && table.containsKey('principal')
        ? 'principal'
        : kCompound.contains(pattern)
            ? 'comp'
            : 'acc';
    final row = table[kind]![deload ? 3 : wi];
    var sets = row.$1;
    if (beginner && kind != 'acc') sets = math.max(2, sets - 1);
    if (p.nivel == 'avanzado' && !deload && kind != 'acc' && (p.objetivo == 'fuerza' || p.objetivo == 'musculo') && wi >= 1) {
      sets = math.min(6, sets + 1);
    }
    var reps = row.$2;
    if (ex.time) {
      reps = const ['30 s', '40 s', '45 s', '30 s'][deload ? 3 : wi];
    } else if (_unilateral.contains(ex.id) || pattern == 'zancada') {
      reps += ' por lado';
    }
    return make(sets, 'series', reps, row.$4, row.$5, adjRir(row.$3));
  }
}

// ---------- Calentamiento y vuelta a la calma ----------
// Tres pasos con su tiempo, para que sumen lo que dice el título (unos 10 min y unos 5 min).

const _warmUpper = [
  Move('circulos_brazos', 'Círculos de brazos', '20 s hacia delante y 20 s hacia atrás'),
  Move('retraccion_escapulas', 'Retracciones de escápula', '10 repeticiones lentas'),
  Move('flexiones_inclinadas', 'Flexiones inclinadas suaves', '8 repeticiones'),
];
const _warmLower = [
  Move('sentadilla_corporal', 'Sentadillas sin peso, lentas', '10 repeticiones'),
  Move('balanceo_pierna', 'Balanceos de pierna', '10 por lado'),
  Move('puente_gluteo', 'Puente de glúteo', '10 repeticiones'),
  Move('movilidad_tobillo', 'Movilidad de tobillo: rodilla a la pared', '8 por lado'),
];
const _warmFull = [
  Move('sentadilla_corporal', 'Sentadillas sin peso', '10 repeticiones'),
  Move('circulos_brazos', 'Círculos de brazos', '20 s'),
  Move('puente_gluteo', 'Puente de glúteo', '10 repeticiones'),
  Move('gato_vaca', 'Gato-vaca para la columna', '8 repeticiones'),
];

Routine warmupFor(Profile p) {
  final lowImpact = avoidTags(p).contains('impacto');
  final RoutineStep cardio;
  if (p.lugares.contains('gym')) {
    cardio = const RoutineStep(
      '1 · Cardio suave · 4 min',
      'Elige solo uno: bici estática, elíptica o caminar rápido en la cinta. Ritmo cómodo: puedes hablar sin ahogarte.',
    );
  } else {
    cardio = RoutineStep(
      '1 · Cardio suave · 4 min',
      lowImpact
          ? 'Elige solo uno: marcha con rodillas altas o caminar rápido. Ritmo cómodo: puedes hablar sin ahogarte.'
          : 'Elige solo uno: marcha con rodillas altas, saltos de tijera suaves o trotar en el sitio. Ritmo cómodo: puedes hablar sin ahogarte.',
      [
        const Move('marcha_rodillas', 'Marcha con rodillas altas', 'Opción sin impacto'),
        if (!lowImpact) const Move('saltos_tijera', 'Saltos de tijera suaves', 'Opción más activa'),
      ],
    );
  }
  return Routine(
    title: '🔥 Calentamiento · unos 10 min',
    general: 'Haz los 3 pasos seguidos, en este orden. Con eso basta: no hace falta alargarlo.',
    before: cardio,
    middle: '2 · Movilidad · unos 3 min (una sola vuelta)',
    upper: _warmUpper,
    lower: _warmLower,
    full: _warmFull,
    after: const RoutineStep(
      '3 · Series de aproximación · 2–3 min',
      '1–2 series del primer ejercicio con poco peso (o una variante más fácil si es sin peso), pocas repeticiones y sin cansarte. Luego empieza tu rutina.',
    ),
  );
}

const _nino = Move('postura_nino', 'Postura del niño', '30 s respirando lento');

const kCooldown = Routine(
  title: '🧘 Vuelta a la calma · unos 5 min',
  general: 'Al terminar, 2 pasos seguidos. Estira sin rebotes: tensión suave, nunca dolor.',
  before: RoutineStep('1 · Caminar suave · 1–2 min', 'Hasta que la respiración vuelva a la normalidad.'),
  middle: '2 · Estiramientos · unos 3 min',
  upper: [
    Move('estiramiento_pecho', 'Pecho en la pared', '30 s por lado'),
    Move('estiramiento_lateral', 'Estiramiento lateral', '20 s por lado'),
    _nino,
  ],
  lower: [
    Move('estiramiento_cuadriceps', 'Cuádriceps de pie', '30 s por pierna'),
    Move('estiramiento_isquios', 'Isquiotibiales sentado', '30 s'),
    Move('estiramiento_gemelo', 'Gemelo en la pared', '30 s por pierna'),
  ],
  full: [
    Move('estiramiento_cuadriceps', 'Cuádriceps de pie', '30 s por pierna'),
    Move('estiramiento_isquios', 'Isquiotibiales sentado', '30 s'),
    Move('estiramiento_pecho', 'Pecho en la pared', '30 s por lado'),
    _nino,
  ],
);

Cardio cardioFor(Profile p) {
  final lowImpact = avoidTags(p).contains('impacto');
  final modes = lowImpact
      ? 'Bajo impacto: bicicleta estática, elíptica, natación, caminar en cinta con inclinación.'
      : 'Caminar rápido, trotar, bicicleta, elíptica, remo, natación o saltar la cuerda.';
  final items = <String>[];
  if (p.objetivo == 'grasa') {
    items.add('3–4 sesiones por semana de 25–40 min en "zona 2" (puedes hablar pero no cantar). Puede ser después de pesas o en días sin pesas.');
    if (!lowImpact && p.nivel != 'principiante') {
      items.add('Opcional: 1 sesión de intervalos (HIIT) de 10–15 min, p. ej. 30 s fuerte / 90 s suave.');
    }
    items.add('Meta de pasos diarios: 8.000–10.000. Es la forma más fácil de quemar calorías sin afectar tu recuperación.');
  } else if (p.objetivo == 'musculo') {
    items.add('2 sesiones por semana de 20–30 min en zona 2 para tu salud cardiovascular. Con intensidad moderada no frena la ganancia de músculo.');
    items.add('Meta de pasos diarios: 7.000–9.000.');
  } else if (p.objetivo == 'fuerza') {
    items.add('2 sesiones de 20–30 min suaves, idealmente en días sin pierna o separadas de las pesas.');
    items.add('Meta de pasos diarios: 7.000–9.000.');
  } else {
    items.add('La OMS recomienda 150–300 min por semana de actividad moderada: por ejemplo, 30–45 min, 4–5 días.');
    items.add('Meta de pasos diarios: 8.000 o más.');
  }
  return Cardio(modes: modes, lowImpact: lowImpact, items: items);
}

List<String> progressionFor(Profile p) => [
      'Doble progresión: empieza con un peso que te deje hacer el mínimo del rango de repeticiones. Cuando completes el máximo del rango en todas las series con buena técnica, sube el peso y vuelve al mínimo.',
      'Incrementos: 1–2,5 kg en ejercicios de tren superior, 2,5–5 kg en tren inferior. Con mancuernas, sube al siguiente par disponible.',
      'RIR = repeticiones en reserva. RIR 2 significa terminar la serie cuando sientas que podrías hacer 2 más con buena técnica. No hace falta llegar al fallo.',
      'En ejercicios sin peso: aumenta repeticiones, haz la bajada más lenta (3–4 s), añade pausas o pasa a una variante más difícil (usa "Cambiar ejercicio").',
      'Tu plan va en ciclos de 4 semanas: cada semana cambia la intensidad (series, repeticiones, RIR o descansos) y al empezar un ciclo nuevo cambian los ejercicios. Dentro de un ciclo los ejercicios no cambian, así puedes comparar tus pesos semana a semana.',
      if (p.nivel != 'principiante')
        'La semana 4 es de descarga: menos series y peso más ligero. No te la saltes; es cuando el cuerpo asimila el trabajo de las 3 semanas anteriores.'
      else
        'Como principiante, la semana 4 no es de descarga sino de consolidación. Las primeras semanas prioriza aprender la técnica.',
      'Registra el peso que usas en cada ejercicio (lo guardamos por ti) para saber cuándo subir.',
    ];

List<String> notesFor(Profile p) {
  final n = <String>[];
  final bmi = bmiOf(p);
  if (p.lesiones.contains('rodilla')) {
    n.add('Rodilla: hemos quitado saltos, zancadas y la sentadilla con barra. Trabaja siempre en un rango sin dolor; una molestia leve (2–3 de 10) que no empeora al día siguiente suele ser aceptable.');
  }
  if (p.lesiones.contains('espalda')) {
    n.add('Espalda baja: hemos quitado pesos muertos, remo con barra y otros ejercicios con mucha carga lumbar. Prioriza mantener la espalda neutra y el abdomen firme.');
  }
  if (p.lesiones.contains('hombro')) {
    n.add('Hombro: hemos quitado press por encima de la cabeza y fondos. Usa agarres neutros (palmas mirándose) y evita el dolor.');
  }
  if (bmi >= 32) n.add('Hemos elegido cardio y ejercicios de bajo impacto para cuidar tus articulaciones mientras mejoras tu condición.');
  if (p.edad < 16) n.add('Por tu edad, entrena con supervisión de un adulto o entrenador y prioriza la técnica antes que el peso.');
  if (p.edad >= 60) {
    n.add('A partir de los 60 la fuerza y el equilibrio son claves: progresa con calma y considera añadir ejercicios de equilibrio (estar sobre un pie) a diario.');
  }
  if (p.dias >= 6 && p.nivel == 'principiante') {
    n.add('6 días es mucho para empezar. Considera 3–4 días: progresarás igual o mejor y te recuperarás mejor.');
  }
  if (p.lesiones.isNotEmpty) n.add('Si tienes una lesión diagnosticada o dolor persistente, consulta con un fisioterapeuta antes de empezar.');
  return n;
}
