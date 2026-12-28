import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'common.dart';

/// Temporizador de descanso (uno para toda la app).
class RestTimer extends ChangeNotifier {
  RestTimer._();
  static final instance = RestTimer._();

  DateTime? _end;
  Duration _total = const Duration(seconds: 1);
  Timer? _tick;
  bool finished = false;
  final _player = AudioPlayer();

  bool get visible => _end != null;
  Duration get left {
    final e = _end;
    if (e == null) return Duration.zero;
    final d = e.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  double get fraction => _end == null ? 0 : (left.inMilliseconds / _total.inMilliseconds).clamp(0, 1);

  void start(int seconds) {
    _end = DateTime.now().add(Duration(seconds: seconds));
    _total = Duration(seconds: math.max(1, seconds));
    finished = false;
    _run();
  }

  void add15() {
    final base = _end == null || _end!.isBefore(DateTime.now()) ? DateTime.now() : _end!;
    _end = base.add(const Duration(seconds: 15));
    final l = _end!.difference(DateTime.now());
    if (l > _total) _total = l;
    finished = false;
    _run();
  }

  void stop() {
    _tick?.cancel();
    _end = null;
    finished = false;
    notifyListeners();
  }

  void _run() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) => _step());
    _step();
  }

  void _step() {
    if (_end == null) return;
    if (left == Duration.zero && !finished) {
      finished = true;
      _tick?.cancel();
      _alert();
      Future.delayed(const Duration(seconds: 4), () {
        if (finished && _end != null && DateTime.now().isAfter(_end!.add(const Duration(seconds: 3)))) stop();
      });
    }
    notifyListeners();
  }

  Future<void> _alert() async {
    HapticFeedback.heavyImpact();
    Future.delayed(const Duration(milliseconds: 450), HapticFeedback.heavyImpact);
    try {
      await _player.play(AssetSource('sound/beep.wav'));
    } catch (_) {}
  }
}

/// Barra flotante del descanso.
class RestTimerBar extends StatelessWidget {
  const RestTimerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final t = RestTimer.instance;
    return ListenableBuilder(
      listenable: t,
      builder: (context, _) {
        if (!t.visible) return const SizedBox.shrink();
        final s = t.left.inSeconds + (t.left.inMilliseconds % 1000 > 0 ? 1 : 0);
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
          decoration: BoxDecoration(
            color: t.finished ? Color.alphaBlend(kOk.withValues(alpha: .18), kSurface) : kSurface2,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: t.finished ? kOk : ink(.15)),
            boxShadow: [BoxShadow(color: pal.dark ? Colors.black54 : pal.shadow, blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: Row(children: [
            SizedBox(
              width: 40,
              height: 40,
              child: Stack(alignment: Alignment.center, children: [
                CircularProgressIndicator(value: t.fraction, strokeWidth: 4, color: kCyan, backgroundColor: ink(.13)),
                Icon(t.finished ? Icons.check : Icons.timer_outlined, size: 18, color: t.finished ? kOk : kText),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(t.finished ? '¡Siguiente serie!' : 'Descanso', style: kMutedSmall),
                Text('${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
              ]),
            ),
            TextButton(onPressed: t.add15, child: const Text('+15 s')),
            IconButton(onPressed: t.stop, icon: const Icon(Icons.close), tooltip: 'Quitar'),
          ]),
        );
      },
    );
  }
}
