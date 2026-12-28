// Dibuja el icono de Forja (llama blanca sobre el degradado brasa de la app) y lo
// exporta en todos los tamaños de Android:
//   flutter test tool/icon_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _res = 'android/app/src/main/res';

/// Llama en un lienzo de 100×100 (centrada).
Path flame() {
  final p = Path()
    ..moveTo(50, 8)
    ..cubicTo(56, 24, 74, 34, 76, 56)
    ..cubicTo(78, 76, 64, 92, 50, 92)
    ..cubicTo(34, 92, 22, 80, 22, 63)
    ..cubicTo(22, 50, 30, 42, 36, 36)
    ..cubicTo(36, 46, 40, 52, 46, 54)
    ..cubicTo(42, 38, 46, 22, 50, 8)
    ..close();
  return p;
}

/// Hueco interior de la llama (la "chispa" del centro).
Path core() => Path()
  ..moveTo(52, 52)
  ..cubicTo(56, 62, 64, 66, 63, 76)
  ..cubicTo(62, 84, 56, 88, 50, 88)
  ..cubicTo(43, 88, 37, 83, 37, 75)
  ..cubicTo(37, 68, 42, 64, 46, 62)
  ..cubicTo(46, 68, 48, 71, 51, 72)
  ..cubicTo(49, 64, 50, 58, 52, 52)
  ..close();

void paintGradient(Canvas c, double s, {double radius = 0}) {
  final r = Rect.fromLTWH(0, 0, s, s);
  final paint = Paint()
    ..shader = const LinearGradient(
      colors: [Color(0xFFFF4D1F), Color(0xFFFF7A2F), Color(0xFFFFB020)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(r);
  if (radius > 0) {
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)), paint);
  } else {
    c.drawRect(r, paint);
  }
}

/// La llama ocupando `frac` del lado, centrada.
void paintFlame(Canvas c, double s, double frac, {Color color = Colors.white, bool hollow = true}) {
  c.save();
  final k = s * frac / 100;
  c.translate((s - 100 * k) / 2, (s - 100 * k) / 2);
  c.scale(k);
  final shadow = Paint()
    ..color = const Color(0x40000000)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
  if (hollow) c.drawPath(flame().shift(const Offset(0, 2)), shadow);
  c.drawPath(flame(), Paint()..color = color);
  if (hollow) c.drawPath(core(), Paint()..color = const Color(0xFFE8430F).withValues(alpha: .9));
  c.restore();
}

Future<void> png(String path, int size, void Function(Canvas, double) draw) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  draw(c, size.toDouble());
  final img = await rec.endRecording().toImage(size, size);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  test('icono', () async {
    const legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};
    for (final e in legacy.entries) {
      final s = e.value;
      // Icono clásico: cuadrado redondeado con la llama
      await png('$_res/mipmap-${e.key}/ic_launcher.png', s, (c, d) {
        paintGradient(c, d, radius: d * .22);
        paintFlame(c, d, .66);
      });
      // Icono adaptable (108 dp): fondo y llama dentro de la zona segura (66 %)
      final a = (s * 108 / 48).round();
      await png('$_res/mipmap-${e.key}/ic_launcher_background.png', a, (c, d) => paintGradient(c, d));
      await png('$_res/mipmap-${e.key}/ic_launcher_foreground.png', a, (c, d) => paintFlame(c, d, .46));
      await png('$_res/mipmap-${e.key}/ic_launcher_monochrome.png', a, (c, d) => paintFlame(c, d, .46, hollow: false));
    }
    File('$_res/mipmap-anydpi-v26/ic_launcher.xml')
      ..createSync(recursive: true)
      ..writeAsStringSync('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
''');
    // Vista previa grande para revisarlo
    await png('build/icon_preview.png', 512, (c, d) {
      paintGradient(c, d, radius: d * .22);
      paintFlame(c, d, .66);
    });
  });
}
