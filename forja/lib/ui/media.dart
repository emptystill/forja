import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
  static const shoe = Color(0xFFF1F3F6), shoeFar = Color(0xFFC9CED6), sole = Color(0xFF9AA3B0), hair = Color(0xFF2B1D14), eye = Color(0xFF1B1B1B);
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

  // ---------- Persona (ilustración 2D, igual que js2d) ----------
  // Siluetas con forma de músculo, ropa, manos, zapatillas y cara; un solo contorno por pieza y sombreado suave.

  static const _ink = Color(0xFF1D1712);
  static const _white = Color(0xFFFBF8F4), _lip = Color(0xFFA5584E);

  static const _upper = [[0.0, 3.9], [0.15, 4.2], [0.35, 4.0], [0.65, 3.4], [0.9, 2.9], [1.0, 2.8]];
  static const _sleeve = [[-0.05, 4.7], [0.12, 4.9], [0.3, 4.7], [0.46, 4.4]];
  static const _fore = [[0.0, 2.8], [0.15, 3.3], [0.32, 3.2], [0.7, 2.5], [1.0, 2.1]];
  static const _thigh = [[0.0, 5.8], [0.2, 5.9], [0.5, 5.3], [0.85, 4.2], [1.0, 3.9]];
  static const _shortsLeg = [[0.0, 6.1], [0.15, 6.2], [0.32, 5.9], [0.44, 5.7]];
  // Pantorrilla: más abultada por detrás (tercer valor)
  static const _shin = [[0.0, 3.8, 3.7], [0.18, 3.6, 4.6], [0.35, 3.4, 4.5], [0.7, 2.7, 2.9], [1.0, 2.3, 2.3]];

  static double _r2(List<double> p) => p.length > 2 ? p[2] : p[1];

  /// Contorno suave que pasa por los puntos (curvas cuadráticas por los puntos medios).
  static Path _smooth(List<Offset> pts) {
    final n = pts.length;
    Offset mid(int i) => Offset.lerp(pts[i % n], pts[(i + 1) % n], .5)!;
    final m0 = mid(0);
    final path = Path()..moveTo(m0.dx, m0.dy);
    for (var i = 1; i <= n; i++) {
      final q = pts[i % n], m = mid(i);
      path.quadraticBezierTo(q.dx, q.dy, m.dx, m.dy);
    }
    return path..close();
  }

  /// Pieza con perfil a lo largo de a→b: [t, radio delante, radio detrás]; "delante" = lado n.
  static List<Offset> _shape(Offset a, Offset b, List<List<double>> prof, [Offset? n0]) {
    final d = b - a;
    final l = d.distance == 0 ? 1.0 : d.distance;
    final u = d / l;
    final n = n0 ?? _perp(u);
    final left = <Offset>[], right = <Offset>[];
    for (final p in prof) {
      final c = a + u * (p[0] * l);
      left.add(c + n * p[1]);
      right.add(c - n * _r2(p));
    }
    Offset tip(double t, double r) => a + u * (t * l) + u * (r * (t > .5 ? .85 : -.85));
    final p0 = prof.first, pn = prof.last;
    return [tip(p0[0], math.max(p0[1], _r2(p0))), ...left, tip(pn[0], math.max(pn[1], _r2(pn))), ...right.reversed];
  }

  static List<Offset> _ellPts(Offset c, double rx, double ry, Offset u) {
    final n = _perp(u);
    return List.generate(14, (i) {
      final a = i / 14 * math.pi * 2;
      return c + u * (math.cos(a) * ry) + n * (math.sin(a) * rx);
    });
  }

  static List<List<double>> _sym(List<List<double>> p) => [for (final e in p) [e[0], e[1], e[1]]];

  void _person(Canvas c, Map<String, Pt> p) {
    final front = fig.face == 0;
    final face = front ? 1.0 : fig.face.toDouble();
    final grip = fig.props.any((pr) => const ['bar', 'rail', 'dumbbell', 'towel', 'bag'].contains(pr.t));
    final hip = p['hip']!, neck = p['neck']!;
    final torsoDir = _unit(hip - neck);
    final shoulder = neck + torsoDir * 2.5;
    final up = -torsoDir;
    // "Delante" del cuerpo (de perfil): perpendicular al tronco hacia donde mira
    final fwd = front ? const Offset(1, 0) : Offset(-up.dy, up.dx) * face;
    Color col(Color near, Color far, bool isFar) => isFar && !front ? far : near;

    final outline = Paint()
      ..color = _ink.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6
      ..strokeJoin = StrokeJoin.round;
    final groupLine = Paint()
      ..color = _ink.withValues(alpha: .6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeJoin = StrokeJoin.round;

    // Grupo en curso: piezas que comparten un solo contorno
    List<(Path, Color)>? shapes;
    List<Path>? shades;
    List<void Function()>? extras;
    void begin() {
      shapes = [];
      shades = [];
      extras = [];
    }

    void end() {
      for (final s in shapes!) {
        c.drawPath(s.$1, groupLine);
      }
      for (final s in shapes!) {
        c.drawPath(s.$1, Paint()..color = s.$2);
      }
      if (shades!.isNotEmpty) {
        var bounds = shades!.first.getBounds();
        for (final s in shades!) {
          bounds = bounds.expandToInclude(s.getBounds());
        }
        c.saveLayer(bounds.inflate(1), Paint()..color = Colors.black.withValues(alpha: .13));
        for (final s in shades!) {
          c.drawPath(s, Paint()..color = Colors.black);
        }
        c.restore();
      }
      for (final e in extras!) {
        e();
      }
      shapes = shades = extras = null;
    }

    void fill(List<Offset> pts, Color color) {
      final path = _smooth(pts);
      if (shapes != null) {
        shapes!.add((path, color));
      } else {
        c.drawPath(path, Paint()..color = color);
        c.drawPath(path, outline);
      }
    }

    // Sombra suave del lado contrario a la luz (luz arriba a la izquierda)
    void shade(Offset a, Offset b, List<List<double>> prof) {
      final n = _perp(_unit(b - a));
      final away = (n.dx * -.6 + n.dy * -.8) > 0 ? -1 : 1;
      final strip = [
        for (final e in prof)
          [e[0], math.max(away > 0 ? e[1] : _r2(e) * .15, .01), math.max(away > 0 ? -(e[1] * .15) : _r2(e), .01)],
      ];
      final path = _smooth(_shape(a, b, strip));
      if (shades != null) {
        shades!.add(path);
      } else {
        c.drawPath(path, Paint()..color = Colors.black.withValues(alpha: .13));
      }
    }

    void stroke(Path path, Color color, double w, {double alpha = 1}) => c.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round);

    void hand(Offset e, Offset h, bool far) {
      final u = _unit(h - e), n = _perp(u), sk = col(_C.skin, _C.skinFar, far);
      if (grip) {
        fill(_ellPts(h + u * 1.6, 2.6, 3.0, u), sk);
      } else {
        final tip = h + u * 6.2;
        fill([h + n * 2.0, h + u * 3.2 + n * 2.3, tip + n * 1.1, tip + u * .6, tip + n * -1.1, h + u * 3.0 + n * -2.2, h + n * -2.0], sk);
        // pulgar
        final th = h + u * 2.2 + n * (front ? 2.2 : -2.0 * face);
        fill(_shape(h + u * .8, th, [[0, 1.1, 1.1], [1, .9, .9]]), sk);
      }
    }

    // De frente, cada brazo sale de su hombro y cada pierna de su cadera (no del centro)
    final side = _perp(torsoDir);
    double dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;
    Offset shAt(Offset e) => front ? shoulder + side * (dot(e - shoulder, side) > 0 ? 8.6 : -8.6) : shoulder;
    Offset hipAt(Offset k) => front ? hip + side * (dot(k - hip, side) > 0 ? 4.6 : -4.6) : hip;

    void arm(Offset e, Offset h, bool far) {
      final sk = col(_C.skin, _C.skinFar, far);
      final sh = shAt(e);
      begin();
      fill(_shape(sh, e, _sym(_upper)), sk);
      shade(sh, e, _sym(_upper));
      fill(_shape(e, h, _sym(_fore)), sk);
      shade(e, h, _sym(_fore));
      hand(e, h, far);
      fill(_shape(sh, e, _sym(_sleeve)), col(_C.shirt, _C.shirtFar, far));
      end();
    }

    void shoe(Offset k, Offset a, bool far) {
      final s = _unit(a - k);
      final floor = a.dy >= 108, prone = floor && s.dy.abs() < .6;
      Offset dir;
      if (front) {
        dir = _unit(Offset(a.dx < hip.dx ? -.35 : .35, 1));
      } else if (prone) {
        dir = _unit(const Offset(0, 1) + s * .4);
      } else if (floor) {
        dir = Offset(face, 0);
      } else {
        dir = _unit(Offset(s.dy, -s.dx) * face + s * .3);
      }
      final color = col(_C.shoe, _C.shoeFar, far);
      if (front) {
        fill(_shape(a - dir * .5, a + dir * 4.5, [[0, 3.3, 3.3], [1, 2.9, 2.9]]), color);
        return;
      }
      // Perfil de zapatilla: talón, empeine, puntera y suela
      var upv = _perp(dir);
      if (dot(upv, s) > 0) upv = -upv;
      Offset q(double x, double y) => a + dir * x + upv * y;
      fill([q(-3.4, 1.2), q(-2.4, 3.6), q(1.5, 3.4), q(5.5, 1.8), q(9.2, .4), q(9.6, -1.6), q(9.0, -3.0), q(-3.3, -3.0), q(-3.8, -1.0)], color);
      extras?.add(() {
        stroke(Path()..moveTo(q(-3.6, -2).dx, q(-3.6, -2).dy)..lineTo(q(9.4, -2).dx, q(9.4, -2).dy), _C.sole, 1.7);
        stroke(Path()..moveTo(q(1.2, 2.4).dx, q(1.2, 2.4).dy)..lineTo(q(4.6, 1).dx, q(4.6, 1).dy), _C.sole, .7);
      });
    }

    void leg(Offset k, Offset a, bool far) {
      final sk = col(_C.skin, _C.skinFar, far);
      final hp = hipAt(k);
      begin();
      // Delante de la pierna = hacia donde mira el cuerpo (la pantorrilla abulta por detrás)
      var n = _perp(_unit(a - k));
      if (!front && dot(n, fwd) < 0) n = -n;
      fill(_shape(hp, k, _sym(_thigh)), sk);
      shade(hp, k, _sym(_thigh));
      fill(_shape(k, a, _shin, front ? null : n), sk);
      shade(k, a, [for (final e in _shin) [e[0], math.max(e[1], e[2]), math.max(e[1], e[2])]]);
      fill(_shape(hp, k, _sym(_shortsLeg)), col(_C.shorts, _C.shortsFar, far));
      shoe(k, a, far);
      end();
    }

    // Tronco: de perfil, pecho delante y espalda detrás; de frente, simétrico
    void torso() {
      final prof = front
          ? [[-.06, 7.5, 7.5], [.02, 11.0, 11.0], [.14, 11.4, 11.4], [.35, 10.2, 10.2], [.6, 8.4, 8.4], [.85, 8.8, 8.8], [1.05, 9.0, 9.0], [1.12, 6.5, 6.5]]
          : [[-.12, 3.0, 4.0], [-.02, 6.2, 7.0], [.15, 7.6, 7.2], [.32, 7.9, 6.6], [.55, 6.6, 5.6], [.75, 6.4, 5.4], [.92, 6.6, 7.0], [1.05, 6.2, 7.2], [1.13, 4.0, 5.0]];
      final n = front ? _perp(torsoDir) : fwd;
      begin();
      fill(_shape(shoulder, hip, prof, n), _C.shirt);
      shade(shoulder, hip, [for (final e in prof) [e[0], math.max(e[1], e[2]), math.max(e[1], e[2])]]);
      // Pantalón corto: la parte de abajo del tronco
      final low = [for (final e in prof.where((e) => e[0] >= .8)) [e[0], e[1] + .25, e[2] + .25]];
      fill(_shape(shoulder, hip, [[.8, low[0][1], low[0][2]], ...low], n), _C.shorts);
      end();
    }

    void head() {
      final hd = p['head']!;
      final hu = _unit(hd - neck); // arriba de la cabeza
      // Cuello
      fill(_shape(neck + hu * -1, neck + hu * 7, [[0, 3.6, 3.6], [.5, 3.2, 3.3], [1, 3.2, 3.3]]), _C.skinShade);
      if (front) {
        final sd = _perp(hu);
        Offset f(double x, double y) => hd + sd * x + hu * y;
        fill([f(-6.4, 1), f(-6.2, 5), f(-3.5, 7.6), f(0, 8.2), f(3.5, 7.6), f(6.2, 5), f(6.4, 1), f(5.6, -3.6), f(3.4, -6.4), f(0, -7.3), f(-3.4, -6.4), f(-5.6, -3.6)], _C.skin);
        for (final s in [-1.0, 1.0]) {
          c.drawCircle(f(s * 6.6, -.4), 1.5, Paint()..color = _C.skinShade);
          c.drawCircle(f(s * 6.6, -.4), 1.5, outline);
        }
        fill([f(-6.6, 1.5), f(-6.4, 6), f(-3, 8.9), f(0, 9.3), f(3, 8.9), f(6.4, 6), f(6.6, 1.5), f(5.2, 4.6), f(0, 5.6), f(-5.2, 4.6)], _C.hair);
        for (final s in [-1.0, 1.0]) {
          c.drawOval(Rect.fromCenter(center: f(s * 2.5, .6), width: 2.5, height: 1.9), Paint()..color = _white);
          c.drawCircle(f(s * 2.5, .5), .65, Paint()..color = _C.eye);
          final b0 = f(s * 1.4, 2.5), b1 = f(s * 2.6, 3.1), b2 = f(s * 3.8, 2.4);
          stroke(Path()..moveTo(b0.dx, b0.dy)..quadraticBezierTo(b1.dx, b1.dy, b2.dx, b2.dy), _C.hair, .8);
        }
        final n0 = f(0, 0), n1 = f(-.7, -2.4), n2 = f(.4, -2.6);
        stroke(Path()..moveTo(n0.dx, n0.dy)..lineTo(n1.dx, n1.dy)..lineTo(n2.dx, n2.dy), _ink, .6, alpha: .35);
        final m0 = f(-1.8, -4.4), m1 = f(0, -5.2), m2 = f(1.8, -4.4);
        stroke(Path()..moveTo(m0.dx, m0.dy)..quadraticBezierTo(m1.dx, m1.dy, m2.dx, m2.dy), _lip, .8);
        return;
      }
      final hf = Offset(-hu.dy, hu.dx) * face; // hacia donde mira
      Offset h(double x, double y) => hd + hf * x + hu * y;
      begin();
      // De perfil: nuca, coronilla, frente, nariz, labios, mentón y mandíbula
      fill([h(-6.4, .5), h(-5.8, 4.6), h(-2.5, 7.6), h(1.5, 7.8), h(4.9, 5.6), h(6.1, 2.4), h(6.2, .8), h(7.8, -1.3), h(6.3, -2.2), h(6.4, -3.4), h(6.0, -4.2), h(6.1, -5.2), h(4.6, -7.0), h(1.6, -7.2), h(-1.6, -5.4), h(-4.4, -4.6), h(-6.0, -2.6)], _C.skin);
      // Pelo: casquete por arriba y detrás, con patilla
      fill([h(-6.8, -1.4), h(-6.6, 3.6), h(-4.4, 7.4), h(-.4, 8.9), h(3.6, 8.4), h(6.3, 5.8), h(6.2, 4.1), h(3.0, 4.7), h(.6, 3.4), h(.4, 1.0), h(-1.2, .4), h(-3.3, 1.0), h(-4.6, -2.0)], _C.hair);
      end();
      // Oreja
      final ear = h(-1.0, -.2);
      c.save();
      c.translate(ear.dx, ear.dy);
      c.rotate(math.atan2(hu.dy, hu.dx) + math.pi / 2);
      final er = Rect.fromCenter(center: Offset.zero, width: 2.8, height: 4.2);
      c.drawOval(er, Paint()..color = _C.skinShade);
      c.drawOval(er, outline);
      c.restore();
      // Ojo y ceja
      final e0 = h(3.4, .9), e1 = h(4.4, 1.5), e2 = h(5.3, .9), e3 = h(4.4, .4);
      c.drawPath(
          Path()
            ..moveTo(e0.dx, e0.dy)
            ..quadraticBezierTo(e1.dx, e1.dy, e2.dx, e2.dy)
            ..quadraticBezierTo(e3.dx, e3.dy, e0.dx, e0.dy)
            ..close(),
          Paint()..color = _white);
      c.drawCircle(h(4.6, .9), .55, Paint()..color = _C.eye);
      final b0 = h(3.0, 2.4), b1 = h(4.4, 3.0), b2 = h(5.8, 2.3);
      stroke(Path()..moveTo(b0.dx, b0.dy)..quadraticBezierTo(b1.dx, b1.dy, b2.dx, b2.dy), _C.hair, .9);
      // Boca
      final m0 = h(5.0, -3.7), m1 = h(6.2, -3.6);
      stroke(Path()..moveTo(m0.dx, m0.dy)..lineTo(m1.dx, m1.dy), _lip, .7);
    }

    // Orden: lejanos, tronco, cabeza, cercanos
    if (!front) {
      leg(p['k2']!, p['f2']!, true);
      arm(p['e2']!, p['h2']!, true);
    } else {
      leg(p['k2']!, p['f2']!, false);
      leg(p['k1']!, p['f1']!, false);
    }
    torso();
    head();
    if (!front) {
      leg(p['k1']!, p['f1']!, false);
      arm(p['e1']!, p['h1']!, false);
    } else {
      arm(p['e1']!, p['h1']!, false);
      arm(p['e2']!, p['h2']!, false);
    }
  }

  @override
  bool shouldRepaint(FigurePainter old) => old.time != time || old.fig != fig;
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
  const ExerciseMedia({super.key, required this.id, this.img = false, this.pattern = '', this.compact = false, this.showTag = true});
  final String id;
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

  Figure? get _fig => widget.img ? null : Figure.all[widget.id];

  @override
  void initState() {
    super.initState();
    if (widget.img || _fig != null) _c.forward();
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
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(painter: FigurePainter(f, _paused ? _base : _time)),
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
        SizedBox(width: 96, child: ExerciseMedia(id: id ?? '', img: ex?.img == true, showTag: false)),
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
