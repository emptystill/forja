// Hoja de contacto de las figuras animadas, para revisarlas a ojo:
//   flutter test --update-goldens tool/figs_test.dart   → build/shots/figs_*.png
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forja/ui/media.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('figuras', (tester) async {
    final j = jsonDecode(File('assets/data/figures.json').readAsStringSync()) as Map<String, dynamic>;
    final only = Platform.environment['FIGS']?.split(',');
    final ids = [for (final id in j.keys) if (only == null || only.contains(id)) id];
    const per = 6, cols = 3;
    for (var page = 0; page * per < ids.length; page++) {
      final chunk = ids.skip(page * per).take(per).toList();
      tester.view.physicalSize = Size(cols * 2 * 300.0, chunk.length * 240.0 + 40);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: const Color(0xFF070A13),
          child: Column(children: [
            for (final id in chunk)
              SizedBox(
                height: 240,
                child: Row(children: [
                  for (var k = 0; k < cols * 2; k++)
                    SizedBox(
                      width: 300,
                      height: 222,
                      child: CustomPaint(painter: FigurePainter(Figure.fromJson(j[id] as Map<String, dynamic>), k * Figure.fromJson(j[id] as Map<String, dynamic>).seg * Figure.fromJson(j[id] as Map<String, dynamic>).poses.length / (cols * 2))),
                    ),
                ]),
              ),
          ]),
        ),
      ));
      await expectLater(find.byType(Column), matchesGoldenFile('../build/shots/figs_$page.png'));
    }
    tester.view.reset();
  });
}
