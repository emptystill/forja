import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/training.dart';
import 'common.dart';

/// Una sola serie: línea de 2 px, puntos con borde del fondo, cuadrícula suave
/// y el último valor rotulado. Al tocar o arrastrar se muestra el punto más cercano.
class LineChart extends StatefulWidget {
  const LineChart({super.key, required this.points, required this.unit});

  /// (fecha en ms, valor)
  final List<(int, double)> points;
  final String unit;

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> {
  int? _sel;

  @override
  Widget build(BuildContext context) {
    final pts = widget.points;
    if (pts.length < 2) return const Text('Necesitas al menos 2 registros para ver la gráfica.', style: kMutedSmall);
    return LayoutBuilder(builder: (context, box) {
      final g = _Geom(pts, Size(box.maxWidth, 190));
      void pick(Offset o) {
        var best = 0;
        for (var i = 1; i < pts.length; i++) {
          if ((g.x(pts[i].$1) - o.dx).abs() < (g.x(pts[best].$1) - o.dx).abs()) best = i;
        }
        setState(() => _sel = best);
      }

      final sel = _sel != null && _sel! < pts.length ? _sel : null;
      return GestureDetector(
        onTapDown: (d) => pick(d.localPosition),
        onHorizontalDragUpdate: (d) => pick(d.localPosition),
        child: Semantics(
          label: 'De ${kgFmt(_r1(pts.first.$2))} a ${kgFmt(_r1(pts.last.$2))} ${widget.unit} en ${pts.length} registros',
          child: Stack(clipBehavior: Clip.none, children: [
            CustomPaint(size: Size(box.maxWidth, 190), painter: _ChartPainter(g, widget.unit, sel)),
            if (sel != null)
              Positioned(
                left: (g.x(pts[sel].$1) - 70).clamp(0, box.maxWidth - 140),
                top: 0,
                child: Container(
                  width: 140,
                  padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
                  decoration: BoxDecoration(color: kSurface2, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0x33FFFFFF))),
                  child: Text('${kgFmt(_r1(pts[sel].$2))} ${widget.unit} · ${fmtShort(DateTime.fromMillisecondsSinceEpoch(pts[sel].$1))}',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
              ),
          ]),
        ),
      );
    });
  }
}

double _r1(double v) => (v * 10).round() / 10;

class _Geom {
  _Geom(this.pts, this.size) {
    final ys = pts.map((p) => p.$2);
    var a = ys.reduce(math.min), b = ys.reduce(math.max);
    final pad = (b - a) * .15 == 0 ? math.max(1.0, b * .05) : (b - a) * .15;
    a -= pad;
    b += pad;
    final raw = (b - a) / 3;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    step = [1, 2, 2.5, 5, 10].map((k) => k * mag).firstWhere((k) => k >= raw, orElse: () => 10 * mag);
    y0 = (a / step).floor() * step;
    y1 = (b / step).ceil() * step;
    x0 = pts.first.$1;
    x1 = pts.last.$1 == x0 ? x0 + 1 : pts.last.$1;
  }
  final List<(int, double)> pts;
  final Size size;
  static const l = 40.0, r = 14.0, t = 34.0, b = 24.0;
  late final double step, y0, y1;
  late final int x0, x1;

  double x(int v) => l + (v - x0) / (x1 - x0) * (size.width - l - r);
  double y(double v) => t + (1 - (v - y0) / (y1 - y0)) * (size.height - t - b);
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.g, this.unit, this.sel);
  final _Geom g;
  final String unit;
  final int? sel;

  void _text(Canvas c, String s, Offset at, {TextAlign align = TextAlign.left, TextStyle style = const TextStyle(color: kMuted, fontSize: 11)}) {
    final tp = TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr)..layout();
    final dx = align == TextAlign.right ? at.dx - tp.width : at.dx;
    tp.paint(c, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0x14FFFFFF)
      ..strokeWidth = 1;
    for (var v = g.y0; v <= g.y1 + g.step / 2; v += g.step) {
      final yy = g.y(v);
      canvas.drawLine(Offset(_Geom.l, yy), Offset(size.width - _Geom.r, yy), grid);
      _text(canvas, kgFmt(_r1(v)), Offset(_Geom.l - 6, yy), align: TextAlign.right);
    }
    _text(canvas, fmtShort(DateTime.fromMillisecondsSinceEpoch(g.x0)), Offset(_Geom.l, size.height - 8));
    _text(canvas, fmtShort(DateTime.fromMillisecondsSinceEpoch(g.pts.last.$1)), Offset(size.width - _Geom.r, size.height - 8), align: TextAlign.right);

    final path = Path();
    for (var i = 0; i < g.pts.length; i++) {
      final o = Offset(g.x(g.pts[i].$1), g.y(g.pts[i].$2));
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    final bottom = size.height - _Geom.b;
    final area = Path.from(path)
      ..lineTo(g.x(g.pts.last.$1), bottom)
      ..lineTo(g.x(g.x0), bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(colors: [const Color(0xFF8B5CF6).withValues(alpha: .35), const Color(0x008B5CF6)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
            .createShader(Rect.fromLTRB(0, _Geom.t, size.width, bottom)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0xFFA855F7), Color(0xFF6366F1), Color(0xFF22D3EE)]).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
    if (g.pts.length <= 40) {
      for (final p in g.pts) {
        final o = Offset(g.x(p.$1), g.y(p.$2));
        canvas.drawCircle(o, 5.5, Paint()..color = kSurface);
        canvas.drawCircle(o, 4, Paint()..color = const Color(0xFF8B8CF8));
      }
    }
    final lp = g.pts.last;
    _text(canvas, '${kgFmt(_r1(lp.$2))} $unit', Offset(math.min(g.x(lp.$1), size.width - _Geom.r), g.y(lp.$2) - 14),
        align: TextAlign.right, style: const TextStyle(color: kText, fontSize: 12.5, fontWeight: FontWeight.w800));
    final s = sel;
    if (s != null) {
      final o = Offset(g.x(g.pts[s].$1), g.y(g.pts[s].$2));
      canvas.drawLine(Offset(o.dx, _Geom.t), Offset(o.dx, bottom), Paint()
        ..color = const Color(0x55FFFFFF)
        ..strokeWidth = 1);
      canvas.drawCircle(o, 7, Paint()..color = kSurface);
      canvas.drawCircle(o, 5.5, Paint()..color = kCyan);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}
