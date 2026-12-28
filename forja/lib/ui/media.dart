import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../logic/models.dart';
import 'common.dart';

// ---------- Figuras animadas (traducción de js/figures.js) ----------

typedef Pt = Offset;

class FigProp {
  const FigProp(this.t, this.raw);
  final String t;
  final Map<String, dynamic> raw;
  double n(String k) => (raw[k] as num).toDouble();
}

class Figure {
  Figure(this.label, this.face, this.props, this.poses, this.seg, this.lin);
  final String label;
  final int face;
  final List<FigProp> props;
  final List<Map<String, Pt>> poses;
  final double seg;
  final bool lin;

  static Map<String, Figure> all = {};

  static Future<void> load() async {
    final j = jsonDecode(await rootBundle.loadString('assets/data/figures.json')) as Map<String, dynamic>;
    all = {for (final e in j.entries) e.key: Figure.fromJson(e.value as Map<String, dynamic>)};
  }

  factory Figure.fromJson(Map<String, dynamic> j) {
    Pt pt(Object? v) => Offset(((v as List)[0] as num).toDouble(), (v[1] as num).toDouble());
    final poses = <Map<String, Pt>>[];
    for (final p in j['poses'] as List) {
      final m = {for (final e in (p as Map).entries) e.key as String: pt(e.value)};
      m['e2'] ??= m['e1']!;
      m['h2'] ??= m['h1']!;
      m['k2'] ??= m['k1']!;
      m['f2'] ??= m['f1']!;
      poses.add(m);
    }
    return Figure(
      j['label'] as String? ?? '',
      (j['face'] as num? ?? 1).toInt(),
      [for (final p in j['props'] as List? ?? const []) FigProp((p as Map)['t'] as String, Map<String, dynamic>.from(p))],
      poses,
      (j['seg'] as num? ?? 1.15).toDouble(),
      j['lin'] == true,
    );
  }

  Map<String, Pt> poseAt(double time) {
    final n = poses.length;
    final tt = (time / seg) % n;
    final i = tt.floor();
    final f = tt - i;
    final t = lin ? f : 0.5 - math.cos(math.pi * f) / 2;
    final a = poses[i], b = poses[(i + 1) % n];
    return {for (final k in a.keys) k: Offset.lerp(a[k], b[k] ?? a[k], t)!};
  }

  Rect? _box;

  /// Encuadre: la zona donde se mueve la figura, con proporción 200×148.
  Rect get box {
    if (_box != null) return _box!;
    final xs = <double>[], ys = <double>[];
    for (final p in poses) {
      for (final v in p.values) {
        xs.add(v.dx);
        ys.add(v.dy);
      }
    }
    for (final pr in props) {
      if (pr.t == 'door') xs.add(pr.n('x') + 28);
      if (pr.t == 'chair') {
        xs.add(pr.n('x') + 42);
        ys.add(pr.n('y') - 36);
      }
      if (pr.t == 'wall') xs.add(pr.raw['side'] == 'r' ? pr.n('x') + 12 : pr.n('x') - 12);
      if (pr.t == 'bench') {
        xs.addAll([pr.n('x'), pr.n('x') + pr.n('w')]);
        ys.add(pr.n('y'));
      }
      if (pr.t == 'bar' || pr.t == 'rail') ys.add(pr.n('y') - 6);
    }
    var x0 = xs.reduce(math.min) - 14, x1 = xs.reduce(math.max) + 14;
    var y0 = ys.reduce(math.min) - 16;
    final y1 = math.max(ys.reduce(math.max) + 8, 127.0);
    const r = 200 / 148;
    var w = x1 - x0, h = y1 - y0;
    if (w / h < r) {
      final nw = h * r;
      x0 -= (nw - w) / 2;
      w = nw;
    } else {
      final nh = w / r;
      y0 -= nh - h;
      h = nh;
    }
    return _box = Rect.fromLTWH(x0, y0, w, h);
  }
}

class _C {
  static const skin = Color(0xFFE7B08A), skinFar = Color(0xFFC58F68), skinShade = Color(0xFFD39C76);
  static const shirt = Color(0xFF4F7CFF), shirtFar = Color(0xFF3A60D0), shorts = Color(0xFF232A36), shortsFar = Color(0xFF181E28);
  static const shoe = Color(0xFFF1F3F6), shoeFar = Color(0xFFC9CED6), hair = Color(0xFF2B1D14), eye = Color(0xFF1B1B1B);
}

Offset _unit(Offset a) {
  final l = a.distance;
  return l == 0 ? a : a / l;
}

Offset _perp(Offset a) => Offset(-a.dy, a.dx);

class FigurePainter extends CustomPainter {
  FigurePainter(this.fig, this.time);
  final Figure fig;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final b = fig.box;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final sc = math.min(size.width / b.width, size.height / b.height);
    canvas.translate((size.width - b.width * sc) / 2, (size.height - b.height * sc) / 2);
    canvas.scale(sc);
    canvas.translate(-b.left, -b.top);
    final p = fig.poseAt(time);
    _props(canvas, p, back: true);
    // Sombra
    final shadowX = (p['hip']!.dx + p['f1']!.dx + p['f2']!.dx + p['neck']!.dx) / 4;
    final lift = math.max(0.0, 116 - [p['f1']!.dy, p['f2']!.dy, p['h1']!.dy, p['h2']!.dy].reduce(math.max));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(shadowX, 121), width: math.max(16, 30 - lift) * 2, height: 5.2),
      Paint()..color = Colors.black.withValues(alpha: math.max(0.12, 0.32 - lift / 60)),
    );
    _person(canvas, p);
    _props(canvas, p, back: false);
    canvas.restore();
  }

  void _rect(Canvas c, double x, double y, double w, double h, Color col, [double r = 0]) =>
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), Paint()..color = col);

  void _props(Canvas c, Map<String, Pt> pose, {required bool back}) {
    for (final pr in fig.props) {
      if (back) {
        switch (pr.t) {
          case 'floor':
            _rect(c, -200, 120, 600, 60, const Color(0xFF1C212A));
            c.drawLine(const Offset(-200, 120), const Offset(400, 120), Paint()
              ..color = const Color(0xFF353C4A)
              ..strokeWidth = 1.5);
          case 'mat':
            _rect(c, pr.n('x1'), 117.5, pr.n('x2') - pr.n('x1'), 3, const Color(0xFF2F6F5A), 1.5);
          case 'wall':
            final x = pr.n('x');
            if (pr.raw['side'] == 'r') {
              _rect(c, x, -100, 400, 220, const Color(0xFF2A303B));
              _rect(c, x, -100, 3, 220, const Color(0xFF3A4250));
            } else {
              _rect(c, -200, -100, x + 200, 220, const Color(0xFF2A303B));
              _rect(c, x - 3, -100, 3, 220, const Color(0xFF3A4250));
            }
          case 'door':
            final x = pr.n('x');
            _rect(c, x - 3, 2, 29, 118, const Color(0xFF3A4250));
            _rect(c, x, 5, 23, 115, const Color(0xFF5B4636));
            _rect(c, x + 3, 10, 17, 44, const Color(0xFF4E3B2D), 1);
            _rect(c, x + 3, 72, 17, 44, const Color(0xFF4E3B2D), 1);
            c.drawCircle(Offset(x + 2.5, 66), 2.6, Paint()..color = const Color(0xFFD1D5DB));
          case 'chair':
            final x = pr.n('x'), y = pr.n('y');
            _rect(c, x, y, 40, 6, const Color(0xFF7A5A43), 2);
            _rect(c, x + 3, y + 6, 4, 120 - y - 6, const Color(0xFF5E4433));
            _rect(c, x + 33, y + 6, 4, 120 - y - 6, const Color(0xFF5E4433));
            _rect(c, x + 33, y - 34, 5, 34, const Color(0xFF6B4E3A), 2);
          case 'bench':
            final x = pr.n('x'), y = pr.n('y'), w = pr.n('w');
            _rect(c, x + 3, y + 6, 4, 120 - y - 6, const Color(0xFF5E4433));
            _rect(c, x + w - 7, y + 6, 4, 120 - y - 6, const Color(0xFF5E4433));
            _rect(c, x, y, w, 6, const Color(0xFF7A5A43), 2);
          case 'rail':
            final x1 = pr.n('x1'), x2 = pr.n('x2'), y = pr.n('y');
            _rect(c, x1 - 1.5, y, 3, 120 - y, const Color(0xFF4B5563));
            _rect(c, x2 - 1.5, y, 3, 120 - y, const Color(0xFF4B5563));
            _rect(c, x1 - 4, y - 2, x2 - x1 + 8, 4, const Color(0xFF9CA3AF), 2);
          case 'bar':
            final x = pr.n('x'), y = pr.n('y');
            if (pr.raw['post'] != false) _rect(c, x - 1.5, y, 3, 120 - y, const Color(0xFF3A4250));
          case 'towel':
            final from = Offset(((pr.raw['from'] as List)[0] as num).toDouble(), ((pr.raw['from'] as List)[1] as num).toDouble());
            final h = pose[pr.raw['to'] as String]!;
            final mid = Offset.lerp(from, h, .5)!;
            c.drawPath(
              Path()
                ..moveTo(from.dx, from.dy)
                ..quadraticBezierTo(mid.dx, mid.dy + 3, h.dx, h.dy),
              Paint()
                ..color = const Color(0xFFF8FAFC)
                ..strokeWidth = 4
                ..style = PaintingStyle.stroke
                ..strokeCap = StrokeCap.round,
            );
        }
        continue;
      }
      if (pr.t == 'bar') {
        final at = Offset(pr.n('x'), pr.n('y'));
        final r = pr.raw.containsKey('r') ? pr.n('r') : 3.0;
        c.drawCircle(at, r, Paint()..color = const Color(0xFF9CA3AF));
        c.drawCircle(at, r, Paint()
          ..color = const Color(0xFF6B7280)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
      } else if (pr.t == 'bag') {
        final h = pose[pr.raw['at'] as String]!;
        c.save();
        c.translate(h.dx - 8, h.dy - 3);
        _rect(c, 0, 0, 16, 19, const Color(0xFFEF6B4A), 5);
        _rect(c, 3, 9, 10, 7, const Color(0xFFD85638), 2);
        c.drawPath(
            Path()
              ..moveTo(5, 1)
              ..quadraticBezierTo(8, -4, 11, 1),
            Paint()
              ..color = const Color(0xFFB4442B)
              ..strokeWidth = 2
              ..style = PaintingStyle.stroke);
        c.restore();
      } else if (pr.t == 'dumbbell') {
        final h = pose[pr.raw['at'] as String]!;
        c.save();
        c.translate(h.dx, h.dy);
        _rect(c, -1.6, -8, 3.2, 16, const Color(0xFF9CA3AF));
        _rect(c, -5, -12, 10, 5, const Color(0xFF4B5563), 1.5);
        _rect(c, -5, 7, 10, 5, const Color(0xFF4B5563), 1.5);
        c.restore();
      }
    }
  }

  /// Segmento con volumen: cápsula que se estrecha de radio ra (en a) a rb (en b).
  void _capsule(Canvas c, Offset a, Offset b, double ra, double rb, Color col) {
    final paint = Paint()..color = col;
    final n = _perp(_unit(b - a));
    final path = Path()
      ..moveTo((a + n * ra).dx, (a + n * ra).dy)
      ..lineTo((b + n * rb).dx, (b + n * rb).dy)
      ..lineTo((b - n * rb).dx, (b - n * rb).dy)
      ..lineTo((a - n * ra).dx, (a - n * ra).dy)
      ..close();
    c.drawPath(path, paint);
    c.drawCircle(a, ra, paint);
    c.drawCircle(b, rb, paint);
  }

  void _person(Canvas c, Map<String, Pt> p) {
    final front = fig.face == 0;
    final face = front ? 1.0 : fig.face.toDouble();
    final hip = p['hip']!, neck = p['neck']!, head = p['head']!;
    final shoulder = neck + _unit(hip - neck) * 2;

    void arm(Offset e, Offset h, bool far) {
      final sk = far && !front ? _C.skinFar : _C.skin;
      _capsule(c, shoulder, e, 3.7, 3.1, sk);
      _capsule(c, e, h, 3.1, 2.4, sk);
      c.drawCircle(h, 3, Paint()..color = sk);
      _capsule(c, shoulder, Offset.lerp(shoulder, e, .45)!, 4.4, 4.1, far && !front ? _C.shirtFar : _C.shirt);
    }

    void leg(Offset k, Offset a, bool far) {
      final dark = far && !front;
      final sk = dark ? _C.skinFar : _C.skin;
      _capsule(c, hip, k, 5.6, 4.3, sk);
      _capsule(c, k, a, 4.2, 3.1, sk);
      _capsule(c, hip, Offset.lerp(hip, k, front ? .38 : .45)!, 6, 5.2, dark ? _C.shortsFar : _C.shorts);
      final s = _unit(a - k);
      final dir = front ? _unit(Offset(a.dx < hip.dx ? -.5 : .5, 1)) : Offset(s.dy, -s.dx) * face;
      final toe = a + dir * (front ? 5 : 9);
      final heel = a - dir * (front ? 1 : 2.5);
      _capsule(c, heel, toe, 3.3, 2.8, dark ? _C.shoeFar : _C.shoe);
    }

    if (!front) {
      leg(p['k2']!, p['f2']!, true);
      arm(p['e2']!, p['h2']!, true);
    } else {
      leg(p['k2']!, p['f2']!, false);
      leg(p['k1']!, p['f1']!, false);
    }
    final tw = front ? 10.5 : 8.2, hw = front ? 8.6 : 7.4;
    _capsule(c, shoulder, hip, tw, hw, _C.shirt);
    _capsule(c, Offset.lerp(shoulder, hip, .86)!, hip, hw + .3, hw + .1, _C.shorts);
    final up = _unit(head - neck);
    _capsule(c, neck, neck + up * 6, 3.3, 3.1, _C.skinShade);
    if (!front) leg(p['k1']!, p['f1']!, false);
    final fw = front ? Offset.zero : _perp(up) * face;
    c.drawCircle(head, 8.4, Paint()..color = _C.skin);
    c.drawCircle(head + fw * -1.8 + up * 1.9, 8.2, Paint()..color = _C.hair);
    c.drawCircle(head + fw * 1.6 + up * -1.1, 7.2, Paint()..color = _C.skin);
    if (front) {
      final side = _perp(up);
      c.drawCircle(head + side * 2.8 + up * -.5, 1.05, Paint()..color = _C.eye);
      c.drawCircle(head + side * -2.8 + up * -.5, 1.05, Paint()..color = _C.eye);
    } else {
      c.drawCircle(head + fw * -.6, 1.9, Paint()..color = _C.skinShade);
      c.drawCircle(head + fw * 4.9 + up * .4, 1.1, Paint()..color = _C.eye);
    }
    if (!front) {
      arm(p['e1']!, p['h1']!, false);
    } else {
      arm(p['e1']!, p['h1']!, false);
      arm(p['e2']!, p['h2']!, false);
    }
  }

  @override
  bool shouldRepaint(FigurePainter old) => old.time != time || old.fig != fig;
}

// ---------- Miniaturas 3D (tiras de fotogramas hechas con tool/miniaturas3d.js) ----------

class Mini3D {
  static int w = 240, h = 160, cols = 8;
  static Map<String, (int, int)> figs = {};
  static final _images = <String, ui.Image>{};
  static final _pending = <String, Future<ui.Image?>>{};

  static Future<void> load() async {
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/fig3d/mini.json')) as Map<String, dynamic>;
      w = (j['w'] as num).toInt();
      h = (j['h'] as num).toInt();
      cols = (j['cols'] as num).toInt();
      figs = {
        for (final e in (j['figs'] as Map<String, dynamic>).entries)
          e.key: (((e.value as List)[0] as num).toInt(), ((e.value as List)[1] as num).toInt()),
      };
    } catch (_) {
      figs = {};
    }
  }

  static bool has(String id) => figs.containsKey(id);
  static ui.Image? cached(String id) => _images[id];

  static Future<ui.Image?> image(String id) => _pending[id] ??= () async {
        try {
          final data = await rootBundle.load('assets/fig3d/mini/$id.webp');
          final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
          final img = (await codec.getNextFrame()).image;
          return _images[id] = img;
        } catch (_) {
          return null;
        }
      }();
}

/// Dibuja el fotograma de la tira que toca en el instante [time], recortado para llenar el hueco.
class _MiniPainter extends CustomPainter {
  _MiniPainter(this.img, this.id, this.time);
  final ui.Image img;
  final String id;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final (n, fps) = Mini3D.figs[id]!;
    final i = (time * fps).floor() % n;
    final fw = Mini3D.w.toDouble(), fh = Mini3D.h.toDouble();
    var src = Rect.fromLTWH((i % Mini3D.cols) * fw, (i ~/ Mini3D.cols) * fh, fw, fh);
    final r = size.width / size.height;
    if (r < fw / fh) {
      final cw = fh * r;
      src = Rect.fromLTWH(src.left + (fw - cw) / 2, src.top, cw, fh);
    } else {
      final ch = fw / r;
      src = Rect.fromLTWH(src.left, src.top + (fh - ch) / 2, fw, ch);
    }
    canvas.drawImageRect(img, src, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_MiniPainter old) => old.time != time || old.img != img || old.id != id;
}

// ---------- Foto, figura o icono ----------

const _patternIcon = {
  'empuje_h': '🏋️', 'pecho_aisl': '🏋️', 'empuje_v': '🙌', 'tiron_h': '🚣', 'tiron_v': '🧗', 'sentadilla': '🦵', 'cuad_aisl': '🦵', //
  'femoral': '🦵', 'bisagra': '🍑', 'zancada': '🚶', 'gemelos': '🦶', 'hombro_lat': '💪', 'hombro_post': '💪', 'biceps': '💪', //
  'triceps': '💪', 'core': '🧘', 'metabolico': '🔥', 'acarreo': '🧳',
};

bool hasMedia(String id, {bool img = false}) => img || Figure.all.containsKey(id);

/// Imagen del ejercicio: alterna la foto de inicio y la final, o anima la figura.
/// Un toque la pausa.
class ExerciseMedia extends StatefulWidget {
  const ExerciseMedia({super.key, required this.id, this.img = false, this.pattern = '', this.compact = false, this.showTag = true, this.threeD = true});
  final String id;

  /// Maniquí 3D en las animaciones grandes (las miniaturas se quedan en 2D).
  final bool threeD;
  final bool img;
  final String pattern;
  final bool compact;
  final bool showTag;

  @override
  State<ExerciseMedia> createState() => _ExerciseMediaState();
}

class _ExerciseMediaState extends State<ExerciseMedia> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(days: 1));
  bool _paused = false;
  double _base = 0;
  bool _ready3d = false;

  bool get _use3d => widget.threeD && !widget.compact && !_Fig3D.failed && WebViewPlatform.instance != null;

  Figure? get _fig => widget.img ? null : Figure.all[widget.id];

  ui.Image? _mini;

  @override
  void initState() {
    super.initState();
    if (widget.img || _fig != null) _c.forward();
    if (_fig != null && Mini3D.has(widget.id)) {
      _mini = Mini3D.cached(widget.id);
      if (_mini == null) {
        Mini3D.image(widget.id).then((img) {
          if (mounted && img != null) setState(() => _mini = img);
        });
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double get _time => _base + (_c.lastElapsedDuration?.inMicroseconds ?? 0) / 1e6;

  void _toggle() {
    setState(() {
      _paused = !_paused;
      if (_paused) {
        _base = _time;
        _c.stop();
      } else {
        _c
          ..reset()
          ..forward();
      }
    });
  }

  Widget _tag(String text) => Positioned(
        left: 8,
        bottom: 8,
        right: 8,
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: .55), borderRadius: BorderRadius.circular(99)),
            child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.compact ? 12 : 16);
    Widget child;
    if (widget.img) {
      child = AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          // 1,4 s en cada foto, fundido de 0,4 s
          final t = (_paused ? _base : _time) % 3.6;
          final o = t < 1.4 ? 0.0 : t < 1.8 ? (t - 1.4) / .4 : t < 3.2 ? 1.0 : 1 - (t - 3.2) / .4;
          return Stack(fit: StackFit.expand, children: [
            Image.asset('assets/ex/${widget.id}-0.webp', fit: BoxFit.cover, cacheWidth: widget.compact ? 240 : 720),
            Opacity(opacity: o, child: Image.asset('assets/ex/${widget.id}-1.webp', fit: BoxFit.cover, cacheWidth: widget.compact ? 240 : 720)),
            if (widget.showTag && !widget.compact) _tag(o < .5 ? '● Inicio' : '● Final'),
            if (_paused && !widget.compact) const Center(child: Icon(Icons.pause_circle, color: Colors.white70, size: 44)),
          ]);
        },
      );
    } else if (_fig != null) {
      final f = _fig!;
      child = Container(
        color: const Color(0xFF151A24),
        child: Stack(fit: StackFit.expand, children: [
          // La miniatura 3D (o, si no está, la figura 2D) se ve mientras carga el 3D, o si el teléfono no puede con él
          if (!_ready3d || !_use3d)
            AnimatedBuilder(
              animation: _c,
              builder: (context, _) => CustomPaint(
                painter: _mini != null ? _MiniPainter(_mini!, widget.id, _paused ? _base : _time) : FigurePainter(f, _paused ? _base : _time),
              ),
            ),
          if (_use3d)
            IgnorePointer(
              child: _Fig3D(
                id: widget.id,
                paused: _paused,
                onReady: () => setState(() => _ready3d = true),
                onFail: () => setState(() => _ready3d = false),
              ),
            ),
          if (widget.showTag && !widget.compact && f.label.isNotEmpty) _tag(f.label),
          if (_paused && !widget.compact) const Center(child: Icon(Icons.pause_circle, color: Colors.white70, size: 44)),
        ]),
      );
    } else {
      child = Container(
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1B1F3B), Color(0xFF11152A)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: Stack(fit: StackFit.expand, children: [
          Center(child: Text(_patternIcon[widget.pattern] ?? '🏋️', style: TextStyle(fontSize: widget.compact ? 26 : 54))),
          if (widget.showTag && !widget.compact) _tag('Toca «Video» para ver la técnica'),
        ]),
      );
    }
    return ClipRRect(
      borderRadius: radius,
      child: AspectRatio(
        aspectRatio: widget.compact ? 1 : 560 / 374,
        child: GestureDetector(onTap: widget.compact ? null : _toggle, child: child),
      ),
    );
  }
}

/// Maniquí 3D (assets/fig3d, el mismo de la web) en una vista web transparente.
class _Fig3D extends StatefulWidget {
  const _Fig3D({required this.id, required this.paused, required this.onReady, required this.onFail});
  final String id;
  final bool paused;
  final VoidCallback onReady, onFail;

  /// Si el 3D falla una vez (sin WebGL), no se vuelve a intentar.
  static bool failed = false;

  @override
  State<_Fig3D> createState() => _Fig3DState();
}

class _Fig3DState extends State<_Fig3D> {
  late final WebViewController _web = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(Colors.transparent)
    ..addJavaScriptChannel('Fig3D', onMessageReceived: (m) {
      if (!mounted) return;
      if (m.message == 'ok') widget.onReady();
      if (m.message == 'fail') {
        _Fig3D.failed = true;
        widget.onFail();
      }
    })
    ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) => _show()))
    ..loadFlutterAsset('assets/fig3d/index.html');

  void _show() => _web.runJavaScript('window.show && show(${jsonEncode(widget.id)}, 0); window.setPaused && setPaused(${widget.paused});');

  @override
  void didUpdateWidget(_Fig3D old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      _show();
    } else if (old.paused != widget.paused) {
      _web.runJavaScript('window.setPaused && setPaused(${widget.paused});');
    }
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _web);
}

/// Fila con muesca del ejercicio (calentamiento y estiramientos).
/// Los pasos de un calentamiento o vuelta a la calma, cada uno con su tiempo.
class RoutineSteps extends StatelessWidget {
  const RoutineSteps(this.routine, this.type, {super.key, required this.exById});
  final Routine routine;
  final String type;
  final Map<String, Exercise> exById;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(routine.general, style: kMutedSmall),
        for (final s in routine.stepsFor(type)) ...[
          const SizedBox(height: 14),
          Text(s.title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: kAccent)),
          if (s.detail.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(s.detail, style: kSmall)),
          if (s.moves.isNotEmpty) const SizedBox(height: 10),
          for (final m in s.moves) MoveTile(m, exById: exById),
        ],
        const SizedBox(height: 6),
      ]);
}

class MoveTile extends StatelessWidget {
  const MoveTile(this.move, {super.key, required this.exById});
  final Move move;
  final Map<String, Exercise> exById;

  @override
  Widget build(BuildContext context) {
    final id = move.id;
    final ex = id == null ? null : exById[id];
    final has = id != null && (ex?.img == true || Figure.all.containsKey(id));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 96, child: ExerciseMedia(id: id ?? '', img: ex?.img == true, showTag: false, threeD: false)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(move.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
            const SizedBox(height: 2),
            Text(move.detail, style: kMutedSmall),
            if (has)
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                onPressed: () => openUrl(videoUrlFor(move.name)),
                icon: const Icon(Icons.play_circle_outline, size: 18),
                label: const Text('Video'),
              ),
          ]),
        ),
      ]),
    );
  }
}
