/// Nutrición, composición corporal y menús. Traducción fiel de js/logic.js.
library;

import 'dart:math' as math;

import 'models.dart';

double _log10(double x) => math.log(x) / math.ln10;

/// Igual que Math.round de JavaScript (los .5 suben, también en negativos).
int jsRound(double x) => (x + 0.5).floor();

class BmiCategory {
  const BmiCategory(this.label, this.cls);
  final String label;
  final String cls; // ok | warn | bad
}

BmiCategory bmiCategory(double bmi) {
  if (bmi < 18.5) return const BmiCategory('Bajo peso', 'warn');
  if (bmi < 25) return const BmiCategory('Peso normal', 'ok');
  if (bmi < 30) return const BmiCategory('Sobrepeso', 'warn');
  if (bmi < 35) return const BmiCategory('Obesidad grado I', 'bad');
  if (bmi < 40) return const BmiCategory('Obesidad grado II', 'bad');
  return const BmiCategory('Obesidad grado III', 'bad');
}

class BodyFat {
  const BodyFat(this.value, this.label);
  final double value;
  final String label;
}

/// % de grasa por el método de la Marina de EE. UU.
BodyFat? bodyFat(Profile p) {
  final cintura = p.cintura, cuello = p.cuello, cadera = p.cadera, altura = p.altura;
  if (cintura == null || cintura == 0 || cuello == null || cuello == 0) return null;
  double bf;
  if (p.sexo == 'hombre') {
    if (cintura - cuello <= 0) return null;
    bf = 495 / (1.0324 - 0.19077 * _log10(cintura - cuello) + 0.15456 * _log10(altura)) - 450;
  } else {
    if (cadera == null || cadera == 0 || cintura + cadera - cuello <= 0) return null;
    bf = 495 / (1.29579 - 0.35004 * _log10(cintura + cadera - cuello) + 0.221 * _log10(altura)) - 450;
  }
  if (!bf.isFinite || bf < 2 || bf > 70) return null;
  final c = p.sexo == 'hombre'
      ? bf < 6
          ? 'Grasa esencial'
          : bf < 14
              ? 'Atlético'
              : bf < 18
                  ? 'Fitness'
                  : bf < 25
                      ? 'Aceptable'
                      : 'Elevado'
      : bf < 14
          ? 'Grasa esencial'
          : bf < 21
              ? 'Atlético'
              : bf < 25
                  ? 'Fitness'
                  : bf < 32
                      ? 'Aceptable'
                      : 'Elevado';
  return BodyFat(bf, c);
}

class GoalAdvice {
  const GoalAdvice({
    required this.goal,
    required this.target,
    required this.title,
    required this.why,
    required this.basis,
    required this.sure,
    required this.conflict,
  });

  /// grasa | recomp | musculo
  final String goal;

  /// El objetivo del perfil que corresponde (recomp → musculo).
  final String target;
  final String title;

  /// Puede llevar <b>…</b> (como en la web).
  final String why;
  final String basis;
  final bool sure;
  final bool conflict;
}

String _fixed(double x, int d) => x.toStringAsFixed(d).replaceAll('.', ',');

String _numText(double v) => (v == v.roundToDouble() ? v.toInt().toString() : v.toString()).replaceAll('.', ',');

GoalAdvice? recommendGoal(Profile p) {
  if (p.altura == 0 || p.peso == 0) return null;
  final h = p.altura / 100, bmi = p.peso / (h * h), bf = bodyFat(p);
  final whtr = (p.cintura ?? 0) != 0 ? p.cintura! / p.altura : null;
  final man = p.sexo == 'hombre';
  String goal, basis, why;
  var sure = true;
  if (bmi < 18.5) {
    goal = 'musculo';
    basis = 'IMC';
    why = 'Tu IMC es ${_fixed(bmi, 1)}: estás por debajo del peso saludable. Perder peso no te conviene; lo que más te beneficia es ganar músculo comiendo un poco más.';
  } else if (bf != null) {
    final v = bf.value;
    final hi = man ? 20 : 30, lo = man ? 15 : 23;
    basis = '% de grasa';
    goal = v >= hi
        ? 'grasa'
        : v >= lo
            ? 'recomp'
            : 'musculo';
    why = 'Tu grasa corporal estimada es del ${jsRound(v)} %. ' +
        (goal == 'grasa'
            ? 'Por encima del $hi % lo más eficaz es bajar grasa primero, manteniendo el músculo con pesas. Cuando bajes de un ${hi - 2} % podrás pasar a ganar músculo.'
            : goal == 'recomp'
                ? 'Estás en un rango intermedio ($lo–$hi %): puedes ganar músculo y perder algo de grasa a la vez comiendo en mantenimiento.'
                : 'Estás por debajo del $lo %: tienes margen para ganar músculo comiendo un poco por encima de tu gasto sin acumular mucha grasa.');
  } else if (whtr != null) {
    basis = 'cintura';
    goal = whtr >= 0.53
        ? 'grasa'
        : whtr >= 0.47
            ? 'recomp'
            : 'musculo';
    why = 'Tu cintura equivale a ${_fixed(whtr, 2)} veces tu altura (${_numText(p.cintura!)} cm). ' +
        (goal == 'grasa'
            ? 'A partir de 0,53 suele haber grasa abdominal de más: lo prioritario es reducirla. Te conviene perder grasa.'
            : goal == 'recomp'
                ? 'Estás en un rango intermedio: puedes ganar músculo y perder algo de grasa a la vez comiendo en mantenimiento.'
                : 'Tienes poca grasa abdominal: tienes margen para ganar músculo.') +
        ' Añade también el cuello (y la cadera si eres mujer) para estimar tu % de grasa y afinar más.';
  } else {
    basis = 'IMC';
    sure = false;
    goal = bmi >= 27.5
        ? 'grasa'
        : bmi >= 22.5
            ? 'recomp'
            : 'musculo';
    why = 'Tu IMC es ${_fixed(bmi, 1)}. ' +
        (goal == 'grasa'
            ? 'Lo más probable es que te convenga perder grasa primero.'
            : goal == 'recomp'
                ? 'Estás en la zona media: lo más probable es que te convenga ganar músculo y perder algo de grasa a la vez, comiendo en mantenimiento.'
                : 'Lo más probable es que te convenga ganar músculo.') +
        ' El IMC no distingue músculo de grasa: <b>mide tu cintura y cuello</b> para una recomendación más fiable.';
  }
  final target = goal == 'recomp' ? 'musculo' : goal;
  final title = goal == 'grasa'
      ? 'Perder grasa'
      : goal == 'recomp'
          ? 'Recomposición (ganar músculo y perder grasa a la vez)'
          : 'Ganar músculo';
  final o = p.objetivo;
  final conflict = o.isNotEmpty &&
      o != target &&
      !(goal != 'grasa' && (o == 'fuerza' || o == 'salud')) &&
      !(goal == 'recomp' && o == 'grasa' && (bf != null ? bf.value >= (man ? 18 : 27) : bmi >= 25));
  return GoalAdvice(goal: goal, target: target, title: title, why: why, basis: basis, sure: sure, conflict: conflict);
}

class Nutrition {
  const Nutrition({
    required this.bmi,
    required this.cat,
    required this.healthyMin,
    required this.healthyMax,
    required this.bmr,
    required this.tdee,
    required this.factor,
    required this.target,
    required this.protein,
    required this.protPerKg,
    required this.refWeight,
    required this.fat,
    required this.carbs,
    required this.water,
    required this.bf,
    required this.whtr,
    required this.warnings,
    required this.weeklyChange,
    required this.adj,
  });

  final double bmi;
  final BmiCategory cat;
  final double healthyMin, healthyMax, bmr, tdee, factor, target, protein, protPerKg, refWeight, fat, carbs, water;
  final BodyFat? bf;
  final double? whtr;
  final List<String> warnings;
  final String weeklyChange;
  final double adj;
}

Nutrition nutrition(Profile p) {
  final h = p.altura / 100;
  final bmi = p.peso / (h * h);
  final bmr = 10 * p.peso + 6.25 * p.altura - 5 * p.edad + (p.sexo == 'hombre' ? 5 : -161);
  final base = const {'sedentaria': 1.2, 'ligera': 1.3, 'activa': 1.45}[p.actividad] ?? 1.2;
  final factor = base + p.dias * 0.05;
  final tdee = bmr * factor;
  final warnings = <String>[];
  var adj = const {'grasa': -0.2, 'musculo': 0.1, 'fuerza': 0.05, 'salud': 0.0}[p.objetivo] ?? 0.0;
  if (p.objetivo == 'grasa' && bmi < 18.5) {
    adj = 0.05;
    warnings.add('Tu IMC indica bajo peso: no te recomendamos un déficit calórico. Te proponemos un ligero superávit para ganar fuerza y músculo.');
  }
  if (p.objetivo == 'grasa' && bmi < 21) {
    warnings.add('Ya estás en un peso bajo-normal: en lugar de bajar de peso, considera una "recomposición" (comer en mantenimiento y entrenar fuerza).');
  }
  final rec = recommendGoal(p);
  if (p.objetivo == 'musculo' && rec != null && rec.goal != 'musculo' && bmi < 27) {
    adj = rec.goal == 'recomp' && p.nivel != 'principiante' ? 0.05 : 0;
    warnings.add(rec.goal == 'recomp'
        ? 'Según tus medidas estás en zona de "recomposición": comiendo en mantenimiento (o muy poco por encima) ganarás músculo y perderás algo de grasa a la vez.'
        : 'Según tus medidas te sobra algo de grasa: para ganar músculo no hace falta comer de más. Te dejamos las calorías en mantenimiento.');
  }
  if (p.objetivo == 'musculo' && bmi >= 27) {
    adj = 0;
    warnings.add('Con tu IMC actual puedes ganar músculo comiendo en mantenimiento o con un leve déficit ("recomposición"), sin necesidad de superávit.');
  }
  final floor = p.sexo == 'hombre' ? 1500.0 : 1200.0;
  final target = [tdee * (1 + adj), math.min(bmr, tdee), floor].reduce(math.max);
  final refWeight = bmi > 30 ? 25 * h * h : p.peso;
  final protPerKg = const {'grasa': 2.0, 'musculo': 1.8, 'fuerza': 1.8, 'salud': 1.4}[p.objetivo] ?? 1.6;
  final protein = refWeight * protPerKg;
  final fat = (target * 0.27) / 9;
  final carbs = math.max(0.0, (target - protein * 4 - fat * 9) / 4);
  final water = p.peso * 35 + 500;
  final weekly = p.objetivo == 'grasa' && adj < 0
      ? '${(p.peso * 0.005).toStringAsFixed(1)}–${(p.peso * 0.01).toStringAsFixed(1)} kg de pérdida por semana'
      : p.objetivo == 'musculo' && adj > 0
          ? '${(p.peso * 0.0025).toStringAsFixed(2)}–${(p.peso * 0.005).toStringAsFixed(2)} kg de ganancia por semana'
          : 'mantener tu peso estable';
  return Nutrition(
    bmi: bmi,
    cat: bmiCategory(bmi),
    healthyMin: 18.5 * h * h,
    healthyMax: 24.9 * h * h,
    bmr: bmr,
    tdee: tdee,
    factor: factor,
    target: target,
    protein: protein,
    protPerKg: protPerKg,
    refWeight: refWeight,
    fat: fat,
    carbs: carbs,
    water: water,
    bf: bodyFat(p),
    whtr: (p.cintura ?? 0) != 0 ? p.cintura! / p.altura : null,
    warnings: warnings,
    weeklyChange: weekly.replaceAllMapped(RegExp(r'(\d)\.(\d)'), (m) => '${m[1]},${m[2]}'),
    adj: adj,
  );
}

// ---------- Ideas de comidas ----------

class Food {
  const Food(this.name, this.k, this.p, this.c, this.f,
      {this.unit, this.max, this.cup, this.scoop, this.ml = false, this.half = false, this.quarter = false});
  final String name;
  final double k, p, c, f;

  /// (gramos de una unidad, singular, plural)
  final (double, String, String)? unit;
  final double? max;
  final double? cup;
  final double? scoop;
  final bool ml, half, quarter;
}

/// Valores por 100 g (o 100 ml).
const kFood = {
  'huevo': Food('Huevo', 143, 12.6, 0.7, 9.5, unit: (50, 'huevo', 'huevos')),
  'clara': Food('Claras de huevo', 52, 11, 0.7, 0.2, unit: (33, 'clara', 'claras')),
  'pollo': Food('Pechuga de pollo (cocinada)', 165, 31, 0, 3.6, max: 250),
  'res': Food('Carne de res magra (cocinada)', 200, 28, 0, 9.5, max: 250),
  'pescado': Food('Pescado blanco (cocinado)', 128, 26, 0, 2.7, max: 280),
  'salmon': Food('Salmón (cocinado)', 208, 22, 0, 13, max: 220),
  'atun': Food('Atún al natural (escurrido)', 116, 26, 0, 1, max: 200),
  'yogur': Food('Yogur griego natural', 70, 10, 4, 2, max: 450, cup: 245),
  'queso': Food('Queso fresco', 210, 17, 3, 15, max: 80),
  'leche': Food('Leche semidesnatada', 46, 3.3, 4.8, 1.6, ml: true, cup: 240),
  'whey': Food('Proteína en polvo', 380, 78, 8, 5, max: 60, scoop: 30),
  'tofu': Food('Tofu firme', 144, 15.6, 2.8, 8.7, max: 300),
  'lentejas': Food('Lentejas (cocidas)', 116, 9, 20, 0.4, max: 450, cup: 200),
  'garbanzos': Food('Garbanzos (cocidos)', 164, 8.9, 27, 2.6, max: 350, cup: 165),
  'frijoles': Food('Frijoles (cocidos)', 127, 8.7, 22.8, 0.5, max: 350, cup: 175),
  'arroz': Food('Arroz (cocido)', 130, 2.7, 28, 0.3, max: 550, cup: 160),
  'pasta': Food('Pasta (cocida)', 158, 5.8, 31, 0.9, max: 500, cup: 140),
  'papa': Food('Papa (cocida)', 87, 1.9, 20, 0.1, max: 600),
  'batata': Food('Batata o camote (cocido)', 90, 2, 21, 0.1, max: 600),
  'quinoa': Food('Quinoa (cocida)', 120, 4.4, 21, 1.9, max: 450, cup: 185),
  'avena': Food('Avena en hojuelas', 379, 13, 67, 6.5, max: 130, cup: 80),
  'pan': Food('Pan integral', 250, 12, 43, 3.5, unit: (30, 'rebanada', 'rebanadas')),
  'arepa': Food('Arepa de maíz', 219, 4.5, 45, 2.5, unit: (80, 'arepa', 'arepas')),
  'tortilla': Food('Tortilla de trigo', 300, 8, 50, 8, unit: (40, 'tortilla', 'tortillas')),
  'platano': Food('Plátano (banana)', 89, 1.1, 23, 0.3, unit: (120, 'plátano', 'plátanos'), half: true),
  'manzana': Food('Manzana', 52, 0.3, 14, 0.2, unit: (180, 'manzana', 'manzanas')),
  'fruta': Food('Fruta picada o frutos rojos', 50, 0.7, 12, 0.3, cup: 150),
  'verdura': Food('Verduras o ensalada', 25, 1.5, 5, 0.2),
  'aceite': Food('Aceite de oliva', 884, 0, 0, 100, unit: (10, 'cucharada', 'cucharadas'), half: true),
  'aguacate': Food('Aguacate', 160, 2, 8.5, 14.7, unit: (140, 'aguacate', 'aguacates'), quarter: true),
  'nueces': Food('Frutos secos', 600, 20, 20, 50, unit: (25, 'puñado', 'puñados')),
};

class _Meal {
  const _Meal(this.name, this.protein, this.carb, this.fix);
  final String name;
  final String protein;
  final String carb;
  final List<(String, double)> fix;
}

const _desayuno = [
  _Meal('Huevos revueltos con pan y fruta', 'clara', 'pan', [('huevo', 100), ('fruta', 150)]),
  _Meal('Avena con leche, proteína y plátano', 'whey', 'avena', [('leche', 200), ('platano', 60)]),
  _Meal('Yogur griego con avena y frutos rojos', 'yogur', 'avena', [('fruta', 100)]),
  _Meal('Arepa con huevos y queso', 'clara', 'arepa', [('huevo', 100), ('queso', 30)]),
];
const _merienda = [
  _Meal('Yogur griego con fruta', 'yogur', 'manzana', []),
  _Meal('Batido de proteína con plátano', 'whey', 'platano', [('leche', 200)]),
  _Meal('Tostadas con atún', 'atun', 'pan', [('verdura', 50)]),
  _Meal('Yogur con frutos secos', 'yogur', 'fruta', [('nueces', 15)]),
];
const _tortillaHuevos =
    _Meal('Tortilla de huevos con pan y ensalada', 'clara', 'pan', [('huevo', 100), ('verdura', 200), ('aceite', 5)]);

const _meals = {
  'desayuno': _desayuno,
  'almuerzo': [
    _Meal('Pollo con arroz y ensalada', 'pollo', 'arroz', [('verdura', 200), ('aceite', 10)]),
    _Meal('Carne de res con papa, verduras y aguacate', 'res', 'papa', [('verdura', 200), ('aguacate', 35)]),
    _Meal('Pescado con arroz y verduras', 'pescado', 'arroz', [('verdura', 200), ('aceite', 10)]),
    _Meal('Pasta con atún y tomate', 'atun', 'pasta', [('verdura', 150), ('aceite', 10)]),
    _Meal('Pollo con frijoles y arroz', 'pollo', 'arroz', [('frijoles', 100), ('verdura', 150)]),
  ],
  'merienda': _merienda,
  'cena': [
    _tortillaHuevos,
    _Meal('Pollo con batata y verduras', 'pollo', 'batata', [('verdura', 200), ('aceite', 10)]),
    _Meal('Salmón con quinoa y verduras', 'salmon', 'quinoa', [('verdura', 200)]),
    _Meal('Wraps de pollo con aguacate', 'pollo', 'tortilla', [('verdura', 100), ('aguacate', 35)]),
  ],
};

const _mealsVeg = {
  'desayuno': _desayuno,
  'almuerzo': [
    _Meal('Tofu salteado con arroz y verduras', 'tofu', 'arroz', [('verdura', 200), ('aceite', 5)]),
    _Meal('Lentejas con arroz y huevo', 'lentejas', 'arroz', [('huevo', 50), ('verdura', 150)]),
    _Meal('Garbanzos con quinoa, verduras y queso', 'garbanzos', 'quinoa', [('queso', 40), ('verdura', 150)]),
    _Meal('Pasta con tofu y tomate', 'tofu', 'pasta', [('verdura', 150), ('aceite', 5)]),
  ],
  'merienda': [
    _Meal('Yogur griego con fruta', 'yogur', 'manzana', []),
    _Meal('Batido de proteína con plátano', 'whey', 'platano', [('leche', 200)]),
    _Meal('Yogur con frutos secos', 'yogur', 'fruta', [('nueces', 15)]),
    _Meal('Tostadas con queso fresco y fruta', 'queso', 'pan', [('fruta', 100)]),
  ],
  'cena': [
    _tortillaHuevos,
    _Meal('Tofu con batata y verduras', 'tofu', 'batata', [('verdura', 200), ('aceite', 5)]),
    _Meal('Quesadillas de frijoles', 'frijoles', 'tortilla', [('queso', 40), ('verdura', 100)]),
    _Meal('Ensalada de garbanzos con huevo', 'garbanzos', 'pan', [('huevo', 100), ('verdura', 200), ('aceite', 5)]),
  ],
};

/// (id, nombre, icono, parte de las calorías del día)
const kMealSlots = [
  ('desayuno', 'Desayuno', '🌅', 0.25),
  ('almuerzo', 'Almuerzo', '🍽️', 0.35),
  ('merienda', 'Merienda', '🍎', 0.12),
  ('cena', 'Cena', '🌙', 0.28),
];

double roundAmount(String id, double g) {
  final f = kFood[id]!;
  final u = f.unit;
  if (u != null) {
    final step = f.quarter
        ? 0.25
        : f.half
            ? 0.5
            : 1.0;
    final n = math.max(step, jsRound(g / u.$1 / step) * step);
    return n * u.$1;
  }
  if (f.scoop != null) return math.max(10, jsRound(g / 5) * 5.0);
  final s = g < 60 ? 5 : 10;
  return math.max(10, jsRound(g / s) * s.toDouble());
}

String _frac(double x) {
  final w = x.floor();
  final q = jsRound((x - w) * 4);
  final fr = const ['', '¼', '½', '¾', ''][q];
  final ww = q == 4 ? w + 1 : w;
  final t = '${ww == 0 ? '' : ww}$fr';
  return t.isEmpty ? '¼' : t;
}

String amountText(String id, double g) {
  final f = kFood[id]!;
  final u = f.unit;
  if (u != null) {
    final n = g / u.$1;
    return '${_frac(n)} ${n > 1 ? u.$3 : u.$2}';
  }
  var t = '${jsRound(g)} ${f.ml ? 'ml' : 'g'}';
  final scoop = f.scoop, cup = f.cup;
  if (scoop != null) {
    t += ' (≈ ${_frac(g / scoop)} cacito${g / scoop > 1 ? 's' : ''})';
  } else if (cup != null && g >= cup * 0.2) {
    t += ' (≈ ${_frac(g / cup)} taza${g / cup > 1.1 ? 's' : ''})';
  }
  return t;
}

class MealItem {
  const MealItem(this.id, this.g, this.text);
  final String id;
  final double g;
  final String text;
  String get name => kFood[id]!.name;
}

class Macros {
  const Macros(this.k, this.p, this.c, this.f);
  final double k, p, c, f;
}

class Meal {
  const Meal({required this.slot, required this.label, required this.icon, required this.name, required this.items, required this.macros});
  final String slot;
  final String label;
  final String icon;
  final String name;
  final List<MealItem> items;
  final Macros macros;
}

class MealPlan {
  const MealPlan(this.meals, this.macros);
  final List<Meal> meals;
  final Macros macros;
}

Macros _sum(Iterable<(String, double)> items) {
  double k = 0, p = 0, c = 0, f = 0;
  for (final (id, g) in items) {
    final x = kFood[id]!;
    k += x.k * g / 100;
    p += x.p * g / 100;
    c += x.c * g / 100;
    f += x.f * g / 100;
  }
  return Macros(k, p, c, f);
}

(List<(String, double)>, Macros) _solveMeal(_Meal m, double kcal, double prot, double scale) {
  final pf = kFood[m.protein]!, cf = kFood[m.carb]!;
  var k = kcal, p = prot;
  final fix = [for (final (id, g) in m.fix) (id, id == 'verdura' ? g : roundAmount(id, g * scale))];
  for (final (id, g) in fix) {
    k -= kFood[id]!.k * g / 100;
    p -= kFood[id]!.p * g / 100;
  }
  final det = pf.p * cf.k - cf.p * pf.k;
  var x = det != 0 ? (p * cf.k - cf.p * k) / det : p / pf.p;
  var y = det != 0 ? (pf.p * k - pf.k * p) / det : 0.0;
  final pu = pf.unit, cu = cf.unit;
  final minP = (pu != null ? pu.$1 : pf.scoop != null ? 20 : 80) / 100;
  final maxP = (pf.max ?? (pu != null ? pu.$1 * 8 : 300)) / 100;
  final minC = (cu != null ? cu.$1 * (cf.half ? 0.5 : 1) : cf.cup != null ? 80 : 60) / 100;
  final maxC = (cf.max ?? (cu != null ? cu.$1 * 5 : 400)) / 100;
  x = math.min(maxP, math.max(minP, x));
  y = (k - pf.k * x) / cf.k;
  if (y < minC) {
    y = minC;
    x = math.min(maxP, math.max(minP, (k - cf.k * y) / pf.k));
  }
  y = math.min(maxC, math.max(minC, y));
  final items = [(m.protein, roundAmount(m.protein, x * 100)), (m.carb, roundAmount(m.carb, y * 100)), ...fix];
  return (items, _sum(items));
}

/// Menú de un día que cuadra (aproximadamente) con tus calorías y proteína.
MealPlan mealPlan(double kcal, double protein, {bool veg = false, int seed = 0}) {
  final lib = veg ? _mealsVeg : _meals;
  final s = seed.abs();
  final picks = [
    for (var i = 0; i < kMealSlots.length; i++)
      () {
        final list = lib[kMealSlots[i].$1]!;
        return list[(s + i * 3 + s ~/ list.length) % list.length];
      }(),
  ];
  var fk = 1.0, fp = 1.0;
  late List<Meal> meals;
  late Macros tot;
  final scale = math.min(1.5, math.max(0.5, kcal / 2200));
  for (var it = 0; it < 4; it++) {
    meals = [
      for (var i = 0; i < kMealSlots.length; i++)
        () {
          final (slot, label, icon, share) = kMealSlots[i];
          final (items, mac) = _solveMeal(picks[i], kcal * share * fk, protein * share * fp, scale);
          return Meal(
            slot: slot,
            label: label,
            icon: icon,
            name: picks[i].name,
            items: [for (final (id, g) in items) MealItem(id, g, amountText(id, g))],
            macros: mac,
          );
        }(),
    ];
    double k = 0, p = 0, c = 0, f = 0;
    for (final m in meals) {
      k += m.macros.k;
      p += m.macros.p;
      c += m.macros.c;
      f += m.macros.f;
    }
    tot = Macros(k, p, c, f);
    if ((tot.k - kcal).abs() / kcal < 0.03 && (tot.p - protein).abs() / protein < 0.05) break;
    fk *= math.min(1.25, math.max(0.8, kcal / tot.k));
    fp *= math.min(1.25, math.max(0.8, protein / tot.p));
  }
  return MealPlan(meals, tot);
}
