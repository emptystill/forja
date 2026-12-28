import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forja/logic/models.dart';
import 'package:forja/logic/plan.dart';
import 'package:forja/state/store.dart';

const profile = Profile(
  nombre: 'Ana',
  sexo: 'mujer',
  edad: 30,
  altura: 165,
  peso: 60,
  objetivo: 'musculo',
  nivel: 'intermedio',
  dias: 3,
  duracion: 60,
  lugar: 'gym',
  actividad: 'ligera',
);

void main() {
  final db = ExerciseDb.fromJson(jsonDecode(File('assets/data/exercises.json').readAsStringSync()) as Map<String, dynamic>);
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('forja_test'));
  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<Store> open() => Store.open(db, at: dir);

  test('una sesión guiada queda en el historial y en el registro de pesos', () async {
    final s = await open();
    s.saveProfile(profile);
    expect(s.cycleInfo().week, 1);
    s.startSession();
    final plan = s.currentPlan();
    final e = plan.days[0].exercises.first;
    final sets = s.sessionSets(e, false);
    for (final x in sets) {
      x['kg'] = 40;
      x['reps'] = 10;
      x['done'] = true;
    }
    s.setSessionSets(e, sets);
    final r = s.finishSession();
    expect(r.sets, sets.length);
    expect(r.volume, 40 * 10 * sets.length);
    expect(s.history.length, 1);
    expect(s.logOf(e.ex.id).single.sets.first.kg, 40);
    expect(s.day, 1);
    expect(s.session, isNull);
  });

  test('la semana avanza al completar las sesiones de la semana', () async {
    final s = await open();
    s.saveProfile(profile);
    for (var i = 0; i < 3; i++) {
      s.completeMarked();
    }
    expect(s.cycleInfo().week, 2);
  });

  test('copia y restauración conservan todo, también en otro teléfono', () async {
    final s = await open();
    s.saveProfile(profile);
    s.completeMarked();
    s.logWeight(61.5);
    await s.addPhoto([0xFF, 0xD8, 0xFF, 0xD9], 'lado');
    final json = await s.exportJson();
    await s.save();

    final other = Directory.systemTemp.createTempSync('forja_test2');
    final t = await Store.open(db, at: other);
    try {
      final b = Store.parseBackup(json)!;
      expect(await t.restore(b), 0);
      expect(t.profile!.nombre, 'Ana');
      expect(t.history.length, 1);
      expect(t.weights.last.$2, 61.5);
      expect(t.photos.single.pose, 'lado');
      expect(t.photos.single.file.readAsBytesSync(), [0xFF, 0xD8, 0xFF, 0xD9]);
      // Y lo guardado vuelve a abrirse igual
      await t.save();
      final again = await Store.open(db, at: other);
      expect(again.history.length, 1);
      expect(again.photos.length, 1);
    } finally {
      await t.flush();
      other.deleteSync(recursive: true);
    }
  });

  test('la conexión con Drive no viaja en la copia y sobrevive a restaurar', () async {
    final s = await open();
    s.saveProfile(profile);
    s.s['drive'] = {'email': 'yo@ejemplo.com', 'folder': 'abc', 'last': 1};
    final json = await s.exportJson();
    expect(json.contains('ejemplo.com'), isFalse);
    expect(s.s['drive'], isNotNull, reason: 'exportar no debe desconectar');
    final b = Store.parseBackup(json)!;
    b.state['drive'] = {'email': 'otra@ejemplo.com'};
    await s.restore(b);
    expect((s.s['drive'] as Map)['email'], 'yo@ejemplo.com');
    await s.flush();
  });

  test('restaura una copia de la versión web de Mi Rutina', () async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final web = {
      'app': 'mi-rutina',
      'version': 2,
      'created': '2026-12-20T10:00:00.000Z',
      'state': {
        'profile': {
          'nombre': '', 'sexo': 'hombre', 'edad': 28, 'altura': 178, 'peso': 80, 'cintura': null, 'cuello': null, 'cadera': null, //
          'objetivo': 'fuerza', 'nivel': 'avanzado', 'dias': 4, 'inicio': 2, 'duracion': 75, 'lugar': 'calistenia', 'barra': true, //
          'paralelas': true, 'actividad': 'activa', 'lesiones': ['hombro'],
        },
        'swaps': {'0:1-2': 1},
        'loads': {'dominadas': 10},
        'done': {'0': [0, 1]},
        'doneTs': {'0': now - 3 * 86400000},
        'history': [
          {'date': '2026-12-01', 'ts': now - 20 * 86400000, 'name': 'Tren superior A', 'done': 6, 'total': 6, 'week': 1, 'block': 0},
        ],
        'weights': [
          {'date': '2026-12-01', 'kg': 80},
        ],
        'log': {
          'dominadas': [
            {'ts': now - 20 * 86400000, 'date': '2026-12-01', 'sets': [{'kg': 10, 'reps': 6}, {'kg': 10, 'reps': 5}]},
          ],
        },
        'session': null,
        'measures': [],
        'intake': null,
        'cycle': {'startTs': now - 30 * 86400000, 'shift': 0},
        'tab': 'progreso',
        'day': 1,
      },
      'photos': [],
    };
    final s = await open();
    await s.restore(Store.parseBackup(jsonEncode(web))!);
    final p = s.profile!;
    expect(p.lugar, 'calistenia');
    expect(p.inicio, 2);
    expect(s.swaps, {'0:1-2': 1});
    expect(s.loadOf('dominadas'), 10);
    expect(s.pendingMarks().single.$2, 2);
    expect(s.logOf('dominadas').single.sets.length, 2);
    // La rutina sale igual que en la web para ese perfil
    final plan = s.currentPlan();
    expect(plan.days.length, 4);
    expect(plan.days.first.weekday, 'Miércoles');
  });
}
