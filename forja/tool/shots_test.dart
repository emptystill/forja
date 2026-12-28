// Capturas de las pantallas con las fuentes reales, para revisar el diseño:
//   flutter test --update-goldens tool/shots_test.dart   → build/shots/*.png
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forja/logic/models.dart';
import 'package:forja/logic/plan.dart';
import 'package:forja/main.dart';
import 'package:forja/state/store.dart';
import 'package:forja/ui/common.dart';
import 'package:forja/ui/media.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  final tema = Platform.environment['TEMA'] == 'claro' ? 'claro' : 'oscuro';
  const fonts = 'C:/src/flutter/bin/cache/artifacts/material_fonts';
  late Store store;

  setUpAll(() async {
    await _font('Roboto', ['$fonts/roboto-regular.ttf', '$fonts/roboto-medium.ttf', '$fonts/roboto-bold.ttf', '$fonts/roboto-black.ttf']);
    await _font('Jakarta', [for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/PlusJakartaSans-$w.ttf']);
    await _font('MaterialIcons', ['$fonts/materialicons-regular.otf']);
    if (File('C:/Windows/Fonts/seguiemj.ttf').existsSync()) await _font('Emoji', ['C:/Windows/Fonts/seguiemj.ttf']);
  });

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 1800));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/shots/$tema/$name.png'));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('pantallas', (tester) async {
    final dir = Directory.systemTemp.createTempSync('forja_shots');
    await tester.runAsync(() async {
      final db = ExerciseDb.fromJson(jsonDecode(File('assets/data/exercises.json').readAsStringSync()) as Map<String, dynamic>);
      Figure.all = {
        for (final e in (jsonDecode(File('assets/data/figures.json').readAsStringSync()) as Map<String, dynamic>).entries)
          e.key: Figure.fromJson(e.value as Map<String, dynamic>),
      };
      store = await Store.open(db, at: dir);
    });
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    pal = Platform.environment['TEMA'] == 'claro' ? Palette.lightPal : Palette.darkPal;
    final theme = forjaTheme(pal);
    Widget app() => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: kFont, fontFamilyFallback: ['Emoji']),
          ),
          builder: (context, child) => DefaultTextStyle.merge(style: const TextStyle(fontFamily: kFont, fontFamilyFallback: ['Emoji']), child: child!),
          home: ListenableBuilder(listenable: store, builder: (c, _) => store.profile == null ? Welcome(store: store) : Shell(store: store)),
        );

    await tester.pumpWidget(app());
    await shot(tester, '0-bienvenida');

    store.saveProfile(const Profile(
      nombre: 'Mateo',
      sexo: 'hombre',
      edad: 29,
      altura: 176,
      peso: 78,
      cintura: 86,
      cuello: 38,
      objetivo: 'musculo',
      nivel: 'intermedio',
      dias: 4,
      duracion: 60,
      lugar: 'mancuernas',
      lugares: ['mancuernas', 'calistenia'],
      actividad: 'ligera',
    ));
    // Algo de historia para que Progreso tenga datos
    final now = DateTime.now();
    final hist = store.s['history'] as List;
    for (var i = 20; i >= 1; i -= 2) {
      final d = now.subtract(Duration(days: i));
      final ts = d.millisecondsSinceEpoch;
      final iso = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      hist.add({'date': iso, 'ts': ts, 'name': 'Tren superior A', 'done': 7, 'total': 7, 'week': 1, 'block': 0, 'sets': 22, 'volume': 5200 + i * 40, 'min': 58});
      (store.s['weights'] as List).add({'date': iso, 'kg': 79.4 - (20 - i) * 0.08});
      final log = (store.s['log'] as Map).cast<String, dynamic>();
      (log['press_banca'] ??= []).add({'ts': ts, 'date': iso, 'sets': [{'kg': 60 + (20 - i) * .5, 'reps': 8}, {'kg': 60 + (20 - i) * .5, 'reps': 8}, {'kg': 60 + (20 - i) * .5, 'reps': 7}]});
      store.s['log'] = log;
    }
    store.s['cycle'] = {'startTs': now.subtract(const Duration(days: 10)).millisecondsSinceEpoch, 'shift': 0};
    store.changed();
    await tester.pumpWidget(app());
    await settle(tester);
    await shot(tester, '1-rutina');
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await shot(tester, '2-rutina-ejercicios');

    await tester.tap(find.byType(InkWell).hitTestable().at(4), warnIfMissed: false);
    await settle(tester);
    await shot(tester, '3-ejercicio');
    await tester.pageBack();
    await settle(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, 2000));
    await settle(tester);

    await tester.tap(find.textContaining('Empezar entrenamiento'));
    await settle(tester);
    await shot(tester, '4-entrenar');
    await tester.tap(find.byTooltip('Salir (se guarda el progreso)'));
    await settle(tester);

    for (final (tab, name) in [('Comida', '5-comida'), ('Progreso', '7-progreso'), ('Perfil', '9-perfil')]) {
      await tester.tap(find.text(tab).last);
      await settle(tester);
      await shot(tester, name);
      if (tab == 'Perfil') {
        await tester.drag(find.byType(ListView).first, const Offset(0, -450));
        await shot(tester, '9b-perfil');
      } else {
        await tester.drag(find.byType(ListView).first, const Offset(0, -1400));
        await shot(tester, '${name.substring(0, 1)}b-${name.substring(2)}');
      }
    }
    // Calentamiento abierto
    await tester.tap(find.text('Rutina').last);
    await settle(tester);
    await tester.scrollUntilVisible(find.textContaining('Calentamiento'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.textContaining('Calentamiento'));
    await settle(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -250));
    await shot(tester, '1c-calentamiento');
    // Formulario: equipo
    await tester.tap(find.text('Perfil').last);
    await settle(tester);
    await tester.tap(find.text('Editar perfil y plan'));
    await settle(tester);
    await tester.scrollUntilVisible(find.text('¿Con qué entrenas?'), 300, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text("Días por semana"));
    await settle(tester);
    await shot(tester, '9c-equipo');
    await store.flush();
  });
}
