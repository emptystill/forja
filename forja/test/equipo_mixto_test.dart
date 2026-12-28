import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forja/logic/models.dart';
import 'package:forja/logic/plan.dart';

void main() {
  final db = ExerciseDb.fromJson(jsonDecode(File('assets/data/exercises.json').readAsStringSync()) as Map<String, dynamic>);
  Profile perfil(List<String> lugares, {String objetivo = 'musculo', int dias = 4}) => Profile(
        sexo: 'hombre', edad: 29, altura: 175, peso: 75, objetivo: objetivo, nivel: 'intermedio', dias: dias, duracion: 60, //
        lugar: lugares.first, lugares: lugares, actividad: 'ligera',
      );

  test('mancuernas y calistenia: el plan mezcla pesas con barra y paralelas', () {
    for (final objetivo in ['musculo', 'fuerza', 'grasa', 'salud']) {
      final eqs = <String>{};
      for (var block = 0; block < 3; block++) {
        final plan = db.generatePlan(perfil(['mancuernas', 'calistenia'], objetivo: objetivo), cycle: Cycle(week: 1, block: block));
        for (final d in plan.days) {
          for (final e in d.exercises) {
            eqs.add(e.ex.eq);
            expect(['mancuernas', 'corporal', 'barra', 'paralelas'], contains(e.ex.eq));
          }
        }
        if (Platform.environment['VER'] != null && objetivo == 'musculo') {
          for (final d in plan.days) {
            // ignore: avoid_print
            print('ciclo $block ${d.name}: ${d.exercises.map((e) => '${e.ex.name} [${e.ex.eq}]').join(' · ')}');
          }
        }
      }
      expect(eqs.contains('mancuernas'), isTrue, reason: objetivo);
      expect(eqs.contains('barra') || eqs.contains('paralelas'), isTrue, reason: objetivo);
    }
  });

  test('un solo lugar se guarda y se lee igual que antes', () {
    final p = Profile.fromJson({'lugar': 'calistenia'});
    expect(p.lugares, ['calistenia']);
    final m = Profile.fromJson(perfil(['mancuernas', 'calistenia']).toJson());
    expect(m.lugar, 'mancuernas');
    expect(m.lugares, ['mancuernas', 'calistenia']);
    expect(m.planDiffers(perfil(['mancuernas'])), isTrue);
  });
}
