// Recorre todas las pantallas con datos de ejemplo para detectar errores de
// diseño (desbordes, excepciones al construir).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forja/logic/models.dart';
import 'package:forja/logic/plan.dart';
import 'package:forja/main.dart';
import 'package:forja/state/store.dart';
import 'package:forja/ui/media.dart';
import 'package:forja/ui/train_tab.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Store store;
  late Directory dir;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('forja_ui');
  });
  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> boot(WidgetTester tester, {Profile? profile}) async {
    await tester.runAsync(() async {
      final db = ExerciseDb.fromJson(jsonDecode(File('assets/data/exercises.json').readAsStringSync()) as Map<String, dynamic>);
      Figure.all = {
        for (final e in (jsonDecode(File('assets/data/figures.json').readAsStringSync()) as Map<String, dynamic>).entries)
          e.key: Figure.fromJson(e.value as Map<String, dynamic>),
      };
      store = await Store.open(db, at: dir);
    });
    if (profile != null) {
      store.saveProfile(profile);
      store.completeMarked();
      store.logWeight(profile.peso - 1);
    }
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ForjaApp(store: store));
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final lugar in ['gym', 'calistenia', 'corporal']) {
    testWidgets('todas las pestañas ($lugar)', (tester) async {
      await boot(tester,
          profile: Profile(
            nombre: 'Prueba',
            sexo: 'hombre',
            edad: 34,
            altura: 175,
            peso: 82,
            cintura: 90,
            cuello: 38,
            objetivo: lugar == 'gym' ? 'grasa' : 'fuerza',
            nivel: 'intermedio',
            dias: 4,
            duracion: 60,
            lugar: lugar,
            actividad: 'ligera',
          ));
      expect(find.text('Tu rutina'), findsWidgets);
      for (final tab in ['Comida', 'Progreso', 'Perfil', 'Rutina']) {
        await tester.tap(find.text(tab).last);
        await tester.pump(const Duration(milliseconds: 400));
        // Bajar hasta el final para construir toda la lista
        for (var i = 0; i < 12; i++) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -700));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
    });
  }

  testWidgets('modo Entrenar y detalle de ejercicio', (tester) async {
    await boot(tester,
        profile: const Profile(
          sexo: 'mujer',
          edad: 25,
          altura: 160,
          peso: 58,
          objetivo: 'musculo',
          nivel: 'principiante',
          dias: 3,
          duracion: 45,
          lugar: 'gym',
          actividad: 'sedentaria',
        ));
    await tester.tap(find.textContaining('Empezar entrenamiento'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining('Ejercicio 1 de'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Ejercicio 2 de'), findsOneWidget);
    await tester.tap(find.byTooltip('Salir (se guarda el progreso)'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(store.session, isNotNull);
    // Detalle del primer ejercicio
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(ExerciseTile).hitTestable().first);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(ExercisePage), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -1500));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Cómo hacerlo'), findsOneWidget);
  });

  testWidgets('bienvenida y formulario del perfil', (tester) async {
    await boot(tester);
    await tester.scrollUntilVisible(find.text('Crear mi plan'), 200);
    await tester.tap(find.text('Crear mi plan'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Crea tu plan'), findsOneWidget);
    await tester.tap(find.text('Hombre'));
    await tester.enterText(find.byType(TextField).at(1), '30');
    await tester.enterText(find.byType(TextField).at(2), '180');
    await tester.enterText(find.byType(TextField).at(3), '85');
    await tester.pump();
    // Con altura y peso aparece la recomendación de objetivo
    expect(find.textContaining('Objetivo recomendado'), findsOneWidget);
  });
}
