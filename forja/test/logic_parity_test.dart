// Comprueba que la lógica en Dart da exactamente lo mismo que la versión web
// (js/logic.js) en 400 perfiles generados por tool/sync_web.js.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forja/logic/models.dart';
import 'package:forja/logic/nutrition.dart';
import 'package:forja/logic/plan.dart';

void main() {
  final db = ExerciseDb.fromJson(jsonDecode(File('assets/data/exercises.json').readAsStringSync()) as Map<String, dynamic>);
  final cases = jsonDecode(File('test/fixtures/web_cases.json').readAsStringSync()) as List;

  void close(num? a, num? b, String what) {
    if (a == null || b == null) {
      expect(a, b, reason: what);
      return;
    }
    expect((a - b).abs() < 1e-6, isTrue, reason: '$what: $a != $b');
  }

  for (var i = 0; i < cases.length; i++) {
    final c = cases[i] as Map<String, dynamic>;
    test('caso $i', () {
      final p = Profile.fromJson(Map<String, dynamic>.from(c['profile'] as Map));
      final cy = c['cycle'] as Map;
      final cycle = Cycle(week: cy['week'] as int, block: cy['block'] as int);
      final swaps = {for (final e in (c['swaps'] as Map).entries) e.key as String: e.value as int};

      // Rutina
      final plan = db.generatePlan(p, swaps: swaps, cycle: cycle);
      final wp = c['plan'] as Map;
      final ph = wp['phase'] as Map;
      expect([plan.phase.name, plan.phase.desc, plan.phase.deload], [ph['name'], ph['desc'], ph['deload']]);
      final days = wp['days'] as List;
      expect(plan.days.length, days.length);
      for (var d = 0; d < days.length; d++) {
        final wd = days[d] as Map, pd = plan.days[d];
        expect([pd.key, pd.name, pd.type, pd.weekday], [wd['key'], wd['name'], wd['type'], wd['weekday']]);
        final exs = wd['exercises'] as List;
        expect(pd.exercises.map((e) => e.ex.id).toList(), exs.map((e) => (e as Map)['id']).toList(), reason: 'día $d');
        for (var k = 0; k < exs.length; k++) {
          final we = exs[k] as Map, e = pd.exercises[k];
          expect(
            [e.slot, e.pattern, e.role, e.alternatives, e.sets, e.unit, e.reps, e.rest, e.restSec, e.rir, e.group],
            [we['slot'], we['pattern'], we['role'], we['alternatives'], we['sets'], we['unit'], we['reps'], we['rest'], we['restSec'], we['rir'], we['group']],
            reason: 'día $d ejercicio $k',
          );
        }
      }
      final wc = wp['cardio'] as Map;
      expect([plan.cardio.modes, plan.cardio.lowImpact, plan.cardio.items], [wc['modes'], wc['lowImpact'], wc['items']]);
      expect(plan.notes, wp['notes']);

      // Nutrición
      final n = nutrition(p);
      final wn = c['nutrition'] as Map;
      for (final (a, k) in [(n.bmi, 'bmi'), (n.target, 'target'), (n.protein, 'protein'), (n.fat, 'fat'), (n.carbs, 'carbs'), (n.water, 'water'), (n.tdee, 'tdee')]) {
        close(a, wn[k] as num, k);
      }
      final wbf = wn['bf'] as Map?;
      close(n.bf?.value, wbf?['value'] as num?, 'bf');
      expect(n.bf?.label, wbf?['label']);
      expect(n.warnings, wn['warnings']);
      expect(n.weeklyChange, wn['weeklyChange']);

      // Objetivo recomendado
      final r = recommendGoal(p)!;
      final wr = c['recommend'] as Map;
      expect([r.goal, r.target, r.title, r.why, r.basis, r.sure, r.conflict],
          [wr['goal'], wr['target'], wr['title'], wr['why'], wr['basis'], wr['sure'], wr['conflict']]);

      // Menú (se calcula como en la web: calorías y proteína redondeadas)
      final wm = c['menu'] as Map;
      final menu = mealPlan(jsRound(n.target).toDouble(), jsRound(n.protein).toDouble(),
          veg: wm['veg'] as bool? ?? false, seed: wm['seed'] as int? ?? 0);
      close(menu.macros.k, wm['k'] as num, 'menú kcal');
      close(menu.macros.p, wm['p'] as num, 'menú proteína');
      final meals = wm['meals'] as List;
      for (var m = 0; m < meals.length; m++) {
        final w = meals[m] as Map;
        expect(menu.meals[m].name, w['name']);
        expect([for (final it in menu.meals[m].items) [it.id, it.g, it.text]], w['items']);
      }
    });
  }
}
