// Dibuja el icono de Forja (yunque blanco con chispas brasa sobre fondo oscuro) y lo
// exporta en todos los tamaños de Android:
//   flutter test tool/icon_test.dart
// (Antes era una llama blanca sobre degradado naranja: se parecía demasiado a Tinder.)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _res = 'android/app/src/main/res';
const _ember = [Color(0xFFFF4D1F), Color(0xFFFF7A2F), Color(0xFFFFB020)];

/// Yunque en un lienzo de 100×100 (centrado con las chispas).
Path anvil() => Path()
  ..moveTo(12, 40)
  ..lineTo(88, 40)
  ..lineTo(88, 51)
  ..lineTo(72, 51)
  ..cubicTo(64, 53, 61, 59, 61, 66)
  ..lineTo(66, 70)
  ..lineTo(73, 70)
  ..lineTo(73, 80)
  ..lineTo(27, 80)
  ..lineTo(27, 70)
  ..lineTo(34, 70)
  ..lineTo(39, 66)
  ..cubicTo(39, 59, 37, 54, 30, 51)
  ..lineTo(26, 51)
  ..cubicTo(18, 50, 12, 46, 12, 40)
  ..close();

/// Chispas que saltan del yunque (segmentos).
const sparks = [(Offset(50, 32), Offset(44, 16)), (Offset(56, 32), Offset(66, 14)), (Offset(62, 34), Offset(78, 24))];

Paint emberPaint(Rect r) => Paint()..shader = const LinearGradient(colors: _ember, begin: Alignment.bottomLeft, end: Alignment.topRight).createShader(r);

void paintBackground(Canvas c, double s, {double radius = 0}) {
  final r = Rect.fromLTWH(0, 0, s, s);
  final paint = Paint()
    ..shader = const LinearGradient(
      colors: [Color(0xFF262B38), Color(0xFF11141B)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(r);
  if (radius > 0) {
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)), paint);
  } else {
    c.drawRect(r, paint);
  }
}

/// El yunque con sus chispas ocupando `frac` del lado, centrado. `mono`: todo blanco (icono temático).
void paintAnvil(Canvas c, double s, double frac, {bool mono = false}) {
  c.save();
  final k = s * frac / 100;
  c.translate((s - 100 * k) / 2, (s - 100 * k) / 2);
  c.scale(k);
  final sp = (mono ? (Paint()..color = Colors.white) : emberPaint(const Rect.fromLTWH(40, 12, 40, 24)))
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4.5
    ..strokeCap = StrokeCap.round;
  for (final (a, b) in sparks) {
    c.drawLine(a, b, sp);
  }
  if (!mono) {
    c.drawPath(
        anvil().shift(const Offset(0, 2)),
        Paint()
          ..color = const Color(0x55000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
  }
  c.drawPath(anvil(), Paint()..color = Colors.white);
  if (!mono) c.drawRect(const Rect.fromLTWH(12, 40, 76, 4), emberPaint(const Rect.fromLTWH(12, 40, 76, 4)));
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
      // Icono clásico: cuadrado redondeado con el yunque
      await png('$_res/mipmap-${e.key}/ic_launcher.png', s, (c, d) {
        paintBackground(c, d, radius: d * .22);
        paintAnvil(c, d, .74);
      });
      // Icono adaptable (108 dp): fondo y yunque dentro de la zona segura (66 %)
      final a = (s * 108 / 48).round();
      await png('$_res/mipmap-${e.key}/ic_launcher_background.png', a, (c, d) => paintBackground(c, d));
      await png('$_res/mipmap-${e.key}/ic_launcher_foreground.png', a, (c, d) => paintAnvil(c, d, .56));
      await png('$_res/mipmap-${e.key}/ic_launcher_monochrome.png', a, (c, d) => paintAnvil(c, d, .56, mono: true));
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
    // Vistas previas grandes para revisarlo: cuadrado redondeado y recortado en círculo
    await png('build/icon_preview.png', 512, (c, d) {
      paintBackground(c, d, radius: d * .22);
      paintAnvil(c, d, .74);
    });
    await png('build/icon_round_preview.png', 432, (c, d) {
      c.clipPath(Path()..addOval(Rect.fromLTWH(0, 0, d, d)));
      paintBackground(c, d);
      paintAnvil(c, d, .56);
    });
  });
}
