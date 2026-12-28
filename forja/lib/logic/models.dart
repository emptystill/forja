/// Modelos de Forja. Los nombres de los campos son los de la versión web
/// (Mi Rutina) para poder importar sus copias tal cual.
library;

/// Un ejercicio de la base de datos (assets/data/exercises.json).
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.eq,
    required this.lvl,
    required this.avoid,
    required this.muscles,
    required this.how,
    required this.err,
    this.time = false,
    this.img = false,
  });

  final String id;
  final String name;

  /// gym, mancuernas, corporal, barra, paralelas.
  final String eq;
  final int lvl;
  final List<String> avoid;
  final String muscles;
  final List<String> how;
  final String err;

  /// Se hace por tiempo (plancha, L-sit…).
  final bool time;

  /// Tiene fotos de inicio y final (assets/ex/ID-0.webp e ID-1.webp).
  final bool img;

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
        id: j['id'] as String,
        name: j['n'] as String,
        eq: j['eq'] as String,
        lvl: (j['lvl'] as num).toInt(),
        avoid: [for (final a in j['avoid'] as List? ?? const []) a as String],
        muscles: j['m'] as String? ?? '',
        how: [for (final h in j['how'] as List? ?? const []) h as String],
        err: j['err'] as String? ?? '',
        time: j['time'] as bool? ?? false,
        img: j['img'] as bool? ?? false,
      );

  String get videoUrl =>
      'https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent('$name técnica correcta')}';
}

/// Perfil del usuario (igual que `state.profile` en la web).
class Profile {
  const Profile({
    this.nombre = '',
    required this.sexo,
    required this.edad,
    required this.altura,
    required this.peso,
    this.cintura,
    this.cuello,
    this.cadera,
    required this.objetivo,
    required this.nivel,
    required this.dias,
    this.inicio = 0,
    required this.duracion,
    required this.lugar,
    List<String>? lugares,
    this.barra = false,
    this.paralelas = false,
    required this.actividad,
    this.lesiones = const [],
  }) : _lugares = lugares; // ignore: prefer_initializing_formals

  final String nombre;
  final String sexo; // hombre | mujer
  final double edad;
  final double altura; // cm
  final double peso; // kg
  final double? cintura;
  final double? cuello;
  final double? cadera;
  final String objetivo; // grasa | musculo | fuerza | salud
  final String nivel; // principiante | intermedio | avanzado
  final int dias; // 2–6
  final int inicio; // 0 = lunes … 6 = domingo
  final int duracion; // minutos
  final String lugar; // gym | mancuernas | calistenia | corporal (el primero de [lugares])

  /// Todo lo que tienes para entrenar; puede combinar varios (p. ej. mancuernas y calistenia).
  List<String> get lugares => _lugares ?? [lugar];
  final List<String>? _lugares;
  final bool barra;
  final bool paralelas;
  final String actividad; // sedentaria | ligera | activa
  final List<String> lesiones;

  static double? _num(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v.replaceAll(',', '.')) : null);

  static List<String>? _placesOf(Map<String, dynamic> j) {
    final l = [for (final x in j['lugares'] as List? ?? const []) if (x is String) x];
    return l.isEmpty ? null : l;
  }

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        nombre: j['nombre'] as String? ?? '',
        sexo: j['sexo'] as String? ?? 'hombre',
        edad: _num(j['edad']) ?? 30,
        altura: _num(j['altura']) ?? 170,
        peso: _num(j['peso']) ?? 70,
        cintura: _num(j['cintura']),
        cuello: _num(j['cuello']),
        cadera: _num(j['cadera']),
        objetivo: j['objetivo'] as String? ?? 'salud',
        nivel: j['nivel'] as String? ?? 'principiante',
        dias: (_num(j['dias']) ?? 3).toInt(),
        inicio: (_num(j['inicio']) ?? 0).toInt(),
        duracion: (_num(j['duracion']) ?? 60).toInt(),
        lugar: _placesOf(j)?.first ?? j['lugar'] as String? ?? 'gym',
        lugares: _placesOf(j),
        barra: j['barra'] == true,
        paralelas: j['paralelas'] == true,
        actividad: j['actividad'] as String? ?? 'sedentaria',
        lesiones: [for (final l in j['lesiones'] as List? ?? const []) l as String],
      );

  Map<String, dynamic> toJson() => {
        'nombre': nombre,
        'sexo': sexo,
        'edad': edad,
        'altura': altura,
        'peso': peso,
        'cintura': cintura,
        'cuello': cuello,
        'cadera': cadera,
        'objetivo': objetivo,
        'nivel': nivel,
        'dias': dias,
        'inicio': inicio,
        'duracion': duracion,
        'lugar': lugar,
        'lugares': lugares,
        'barra': barra,
        'paralelas': paralelas,
        'actividad': actividad,
        'lesiones': lesiones,
      };

  Profile copyWith({double? peso, double? cintura, double? cuello, double? cadera}) => Profile(
        nombre: nombre,
        sexo: sexo,
        edad: edad,
        altura: altura,
        peso: peso ?? this.peso,
        cintura: cintura ?? this.cintura,
        cuello: cuello ?? this.cuello,
        cadera: cadera ?? this.cadera,
        objetivo: objetivo,
        nivel: nivel,
        dias: dias,
        inicio: inicio,
        duracion: duracion,
        lugar: lugar,
        lugares: lugares,
        barra: barra,
        paralelas: paralelas,
        actividad: actividad,
        lesiones: lesiones,
      );

  /// Cambios que generan un plan nuevo (y reinician el ciclo).
  bool planDiffers(Profile o) =>
      objetivo != o.objetivo ||
      nivel != o.nivel ||
      dias != o.dias ||
      duracion != o.duracion ||
      lugares.join(',') != o.lugares.join(',') ||
      barra != o.barra ||
      paralelas != o.paralelas ||
      lesiones.join(',') != o.lesiones.join(',');

  /// "Casa con mancuernas + Parque / calistenia".
  String placesText(Map<String, String> labels) => lugares.map((l) => labels[l] ?? l).join(' + ');
}

/// Semana del ciclo (1–4) y número de ciclo (0, 1, 2…).
class Cycle {
  const Cycle({this.week = 1, this.block = 0});
  final int week;
  final int block;
}

/// Un ejercicio dentro del plan de un día.
class PlanExercise {
  PlanExercise({
    required this.slot,
    required this.pattern,
    required this.role,
    required this.ex,
    required this.alternatives,
    required this.sets,
    required this.unit,
    required this.reps,
    required this.rest,
    required this.restSec,
    required this.rir,
    this.group,
  });

  final int slot;
  final String pattern;

  /// 'principal' en el primer ejercicio de los planes de fuerza.
  final String? role;
  final Exercise ex;
  final int alternatives;
  int sets;
  final String unit; // series | rondas
  final String reps;
  String rest;
  int restSec;
  final int? rir;

  /// Superseries (perder grasa): A1, A2, B1…
  String? group;
}

class PlanDay {
  PlanDay({required this.key, required this.name, required this.type, required this.weekday, required this.exercises});

  final String key;
  final String name;
  final String type; // full | upper | lower
  final String weekday;
  final List<PlanExercise> exercises;
}

class Phase {
  const Phase({required this.week, required this.block, required this.name, required this.desc, required this.deload});
  final int week;
  final int block;
  final String name;
  final String desc;
  final bool deload;
}

/// Calentamiento o estiramiento.
class Move {
  const Move(this.id, this.name, this.detail);
  final String? id;
  final String name;
  final String detail;
}

/// Un paso del calentamiento o de la vuelta a la calma, con su tiempo en el título.
class RoutineStep {
  const RoutineStep(this.title, this.detail, [this.moves = const []]);
  final String title;
  final String detail;
  final List<Move> moves;
}

/// Calentamiento o vuelta a la calma: pasos seguidos; el del medio cambia según el día.
class Routine {
  const Routine({
    required this.title,
    required this.general,
    required this.middle,
    required this.upper,
    required this.lower,
    required this.full,
    this.before,
    this.after,
  });
  final String title;
  final String general;
  final RoutineStep? before;
  final String middle;
  final List<Move> upper;
  final List<Move> lower;
  final List<Move> full;
  final RoutineStep? after;

  List<Move> forType(String type) => type == 'upper' ? upper : type == 'lower' ? lower : full;

  List<RoutineStep> stepsFor(String type) => [
        ?before,
        RoutineStep(middle, '', forType(type)),
        ?after,
      ];
}

class Cardio {
  const Cardio({required this.modes, required this.lowImpact, required this.items});
  final String modes;
  final bool lowImpact;
  final List<String> items;
}

class Split {
  const Split({required this.days, required this.week, required this.name, required this.why});
  final List<String> days;
  final List<String> week;
  final String name;
  final String why;
}

class Plan {
  const Plan({
    required this.split,
    required this.styleName,
    required this.styleWhy,
    required this.phase,
    required this.days,
    required this.warmup,
    required this.cooldown,
    required this.cardio,
    required this.progression,
    required this.notes,
  });

  final Split split;
  final String styleName;
  final String styleWhy;
  final Phase phase;
  final List<PlanDay> days;
  final Routine warmup;
  final Routine cooldown;
  final Cardio cardio;
  final List<String> progression;
  final List<String> notes;
}
