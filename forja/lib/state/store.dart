/// Estado de Forja. Se guarda con la misma forma que `mirutina_v1` de la web,
/// así una copia de Mi Rutina se restaura en Forja y al revés.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../logic/models.dart';
import '../logic/nutrition.dart';
import '../logic/plan.dart';
import '../logic/training.dart';

class CycleInfo {
  const CycleInfo({required this.idx, required this.week, required this.block, required this.doneThisWeek, required this.perWeek});
  final int idx, week, block, doneThisWeek, perWeek;
  Cycle get cycle => Cycle(week: week, block: block);
}

class Photo {
  Photo({required this.id, required this.date, required this.pose, required this.file});
  final int id;
  final String date;
  final String pose; // frente | lado | espalda
  final File file;
  Map<String, dynamic> toIndex() => {'id': id, 'date': date, 'pose': pose};
}

/// Resultado de terminar un entrenamiento (para la pantalla final).
class WorkoutResult {
  const WorkoutResult({
    required this.dayName,
    required this.dayType,
    required this.minutes,
    required this.sets,
    required this.totalSets,
    required this.volume,
    required this.prs,
    required this.cycleMsg,
  });
  final String dayName, dayType;
  final int minutes, sets, totalSets, volume;
  final List<String> prs;
  final String cycleMsg;
}

class Store extends ChangeNotifier {
  Store(this.db, this.dir, this.s, this.photos);

  final ExerciseDb db;
  final Directory dir;

  /// Estado en bruto (forma de la web).
  Map<String, dynamic> s;
  final List<Photo> photos;

  /// Medallas nuevas por celebrar (la interfaz las muestra y vacía la lista).
  final List<Medal> freshMedals = [];

  static Map<String, dynamic> defaults() => {
        'profile': null,
        'swaps': <String, dynamic>{},
        'loads': <String, dynamic>{},
        'done': <String, dynamic>{},
        'history': <dynamic>[],
        'weights': <dynamic>[],
        'tab': 'rutina',
        'day': 0,
        'log': <String, dynamic>{},
        'session': null,
        'measures': <dynamic>[],
        'intake': null,
      };

  static Future<Store> open(ExerciseDb db, {Directory? at}) async {
    final dir = at ?? await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/forja_state.json');
    var s = defaults();
    if (f.existsSync()) {
      try {
        s = {...defaults(), ...jsonDecode(f.readAsStringSync()) as Map<String, dynamic>};
      } catch (_) {
        // Si el archivo se dañó, se conserva una copia y se empieza de cero.
        f.copySync('${dir.path}/forja_state.damaged.json');
      }
    }
    final photos = <Photo>[];
    final idx = File('${dir.path}/photos/index.json');
    if (idx.existsSync()) {
      try {
        for (final p in jsonDecode(idx.readAsStringSync()) as List) {
          final m = p as Map;
          final file = File('${dir.path}/photos/${m['id']}.jpg');
          if (file.existsSync()) {
            photos.add(Photo(id: (m['id'] as num).toInt(), date: m['date'] as String, pose: m['pose'] as String, file: file));
          }
        }
      } catch (_) {}
    }
    photos.sort((a, b) => a.date.compareTo(b.date) != 0 ? a.date.compareTo(b.date) : a.id - b.id);
    return Store(db, dir, s, photos);
  }

  // ---------- Guardado ----------

  Future<void>? _current;
  bool _again = false;

  /// Guarda en disco (escritura atómica: archivo temporal y renombrar).
  /// Si ya se está guardando, se vuelve a guardar al terminar.
  Future<void> save() {
    final cur = _current;
    if (cur != null) {
      _again = true;
      return cur;
    }
    return _current = _write();
  }

  Future<void> _write() async {
    try {
      do {
        _again = false;
        final tmp = File('${dir.path}/forja_state.tmp');
        await tmp.writeAsString(jsonEncode(s), flush: true);
        await tmp.rename('${dir.path}/forja_state.json');
      } while (_again);
    } finally {
      _current = null;
    }
  }

  /// Espera a que termine de guardarse en disco.
  Future<void> flush() => _current ?? Future.value();

  void changed() {
    _checkMedals();
    notifyListeners();
    save();
  }

  // ---------- Lectura ----------

  Profile? get profile {
    final p = s['profile'];
    return p is Map ? Profile.fromJson(Map<String, dynamic>.from(p)) : null;
  }

  Map<String, dynamic> get _swapsRaw => (s['swaps'] as Map? ?? {}).cast<String, dynamic>();
  Map<String, int> get swaps => {for (final e in _swapsRaw.entries) e.key: (e.value as num).toInt()};

  List<HistoryEntry> get history => [for (final h in s['history'] as List? ?? const []) HistoryEntry(Map<String, dynamic>.from(h as Map))];

  List<(String, double)> get weights => [
        for (final w in s['weights'] as List? ?? const []) ((w as Map)['date'] as String, (w['kg'] as num).toDouble()),
      ];

  List<Map<String, dynamic>> get measures => [for (final m in s['measures'] as List? ?? const []) Map<String, dynamic>.from(m as Map)];

  Map<String, List<LoggedSession>> get log => {
        for (final e in (s['log'] as Map? ?? {}).entries)
          e.key as String: [for (final x in e.value as List) LoggedSession.fromJson(x as Map)],
      };

  List<LoggedSession> logOf(String id) => [for (final x in ((s['log'] as Map?)?[id] as List?) ?? const []) LoggedSession.fromJson(x as Map)];

  double? loadOf(String id) => ((s['loads'] as Map?)?[id] as num?)?.toDouble();

  int get day => (s['day'] as num? ?? 0).toInt();
  bool get quick => s['quick'] == true;
  bool get veg => s['veg'] == true;
  int get menuShift => (s['menuShift'] as num? ?? 0).toInt();
  double get barKg => (s['barKg'] as num? ?? 20).toDouble();
  int? get lastBackup => (s['lastBackup'] as num?)?.toInt();

  Set<int> doneOf(int day) => {for (final x in ((s['done'] as Map?)?['$day'] as List?) ?? const []) (x as num).toInt()};

  CycleInfo cycleInfo() {
    final p = profile!;
    var c = s['cycle'] as Map?;
    if (c == null) {
      c = {'startTs': DateTime.now().millisecondsSinceEpoch, 'shift': 0};
      s['cycle'] = c;
    }
    final startTs = (c['startTs'] as num).toInt();
    final shift = (c['shift'] as num? ?? 0).toInt();
    final perWeek = p.dias;
    final sessions = history.where((h) => h.ts != 0 && h.ts >= startTs).length;
    final idx = sessions ~/ perWeek + shift;
    return CycleInfo(idx: idx, week: idx % 4 + 1, block: idx ~/ 4, doneThisWeek: sessions % perWeek, perWeek: perWeek);
  }

  Plan planFor(Cycle cycle, {bool? quickVersion}) {
    final plan = db.generatePlan(profile!, swaps: swaps, cycle: cycle);
    if (!(quickVersion ?? quick)) return plan;
    return Plan(
      split: plan.split,
      styleName: plan.styleName,
      styleWhy: plan.styleWhy,
      phase: plan.phase,
      days: [for (final d in plan.days) quickDay(d)],
      warmup: plan.warmup,
      cooldown: plan.cooldown,
      cardio: plan.cardio,
      progression: plan.progression,
      notes: plan.notes,
    );
  }

  Plan currentPlan() => planFor(cycleInfo().cycle);

  Nutrition? get nutritionNow => profile == null ? null : nutrition(profile!);

  // ---------- Perfil ----------

  /// Guarda el perfil. Si cambia algo que afecta a la rutina, empieza un ciclo nuevo.
  void saveProfile(Profile p) {
    final old = profile;
    if (old == null || old.planDiffers(p)) _resetCycle();
    s['profile'] = p.toJson();
    logWeight(p.peso);
  }

  void _resetCycle() {
    s['swaps'] = <String, dynamic>{};
    s['done'] = <String, dynamic>{};
    s['day'] = 0;
    s['cycle'] = {'startTs': DateTime.now().millisecondsSinceEpoch, 'shift': 0};
  }

  void setGoal(String goal) {
    final p = Map<String, dynamic>.from(s['profile'] as Map);
    p['objetivo'] = goal;
    s['profile'] = p;
    _resetCycle();
    changed();
  }

  // ---------- Rutina ----------

  void setDay(int d) {
    s['day'] = d;
    changed();
  }

  void toggleQuick() {
    s['quick'] = !quick;
    changed();
  }

  void swap(int slot) {
    final k = '${cycleInfo().block}:$day-$slot';
    final m = _swapsRaw;
    m[k] = ((m[k] as num?) ?? 0) + 1;
    s['swaps'] = m;
    changed();
  }

  void setLoad(String id, double? kg) {
    final m = (s['loads'] as Map? ?? {}).cast<String, dynamic>();
    if (kg == null || kg < 0) {
      m.remove(id);
    } else {
      m[id] = kg;
    }
    s['loads'] = m;
    save();
  }

  void toggleDone(int slot, bool on) {
    final d = doneOf(day);
    on ? d.add(slot) : d.remove(slot);
    final m = (s['done'] as Map? ?? {}).cast<String, dynamic>();
    m['$day'] = d.toList();
    s['done'] = m;
    if (on) {
      final ts = (s['doneTs'] as Map? ?? {}).cast<String, dynamic>();
      ts['$day'] = DateTime.now().millisecondsSinceEpoch;
      s['doneTs'] = ts;
    }
    changed();
  }

  void jumpToWeek(int idx) {
    s['cycle'] = {'startTs': DateTime.now().millisecondsSinceEpoch, 'shift': idx};
    s['done'] = <String, dynamic>{};
    s['day'] = 0;
    changed();
  }

  String _cycleMsg(CycleInfo before, CycleInfo after, {String? nextPhase}) => after.block != before.block
      ? '🎉 ¡Ciclo ${before.block + 1} completado! Tus ejercicios han cambiado.'
      : after.week != before.week
          ? '✅ ¡Semana ${before.week} completada!${nextPhase != null ? ' Empieza: $nextPhase' : ''}'
          : '';

  /// Registra la sesión marcada a mano (sin el modo Entrenar). Devuelve el mensaje.
  String completeMarked({int? dayIdx, int? ts}) {
    final d = dayIdx ?? day;
    final before = cycleInfo();
    final plan = planFor(before.cycle);
    final pd = d < plan.days.length ? plan.days[d] : null;
    final when = ts ?? DateTime.now().millisecondsSinceEpoch;
    (s['history'] as List).add({
      'date': tsIso(when),
      'ts': when,
      'name': pd?.name ?? 'Día ${d + 1}',
      'done': doneOf(d).length,
      'total': pd?.exercises.length ?? 0,
      'week': before.week,
      'block': before.block,
    });
    (s['history'] as List).sort((a, b) => ((a['ts'] as num?) ?? 0).compareTo((b['ts'] as num?) ?? 0));
    (s['done'] as Map)['$d'] = <int>[];
    (s['doneTs'] as Map?)?.remove('$d');
    if (day == d) s['day'] = (d + 1) % plan.days.length;
    final after = cycleInfo();
    final msg = _cycleMsg(before, after, nextPhase: ts == null ? planFor(after.cycle).phase.name : null);
    changed();
    return msg.isEmpty ? '¡Sesión registrada! Buen trabajo 💪' : msg;
  }

  /// Ejercicios marcados otro día sin tocar "Terminar".
  List<(int day, int n, int ts)> pendingMarks() {
    final out = <(int, int, int)>[];
    final ts = (s['doneTs'] as Map?) ?? {};
    for (final e in ((s['done'] as Map?) ?? {}).entries) {
      final arr = e.value as List?;
      final t = (ts[e.key] as num?)?.toInt();
      if (arr != null && arr.isNotEmpty && t != null && t < dayStart()) out.add((int.parse(e.key as String), arr.length, t));
    }
    return out;
  }

  void dropMarks(int d) {
    (s['done'] as Map)['$d'] = <int>[];
    (s['doneTs'] as Map?)?.remove('$d');
    changed();
  }

  int get lastSessionTs => history.fold(0, (a, h) => math.max(a, h.ts));
  int? get breakAck => (s['breakAck'] as num?)?.toInt();
  void ackBreak({bool resetWeek = false}) {
    s['breakAck'] = lastSessionTs;
    if (resetWeek) {
      jumpToWeek(cycleInfo().block * 4);
    } else {
      changed();
    }
  }

  // ---------- Sesión guiada ----------

  Map<String, dynamic>? get session => (s['session'] as Map?)?.cast<String, dynamic>();

  void startSession() {
    s['session'] = {'day': day, 'startTs': DateTime.now().millisecondsSinceEpoch, 'idx': 0, 'sets': <String, dynamic>{}};
    changed();
  }

  void discardSession() {
    s['session'] = null;
    changed();
  }

  /// Series de un ejercicio en la sesión (se crean con la sugerencia la primera vez).
  List<Map<String, dynamic>> sessionSets(PlanExercise e, bool deload) {
    final ses = session!;
    final sets = (ses['sets'] as Map).cast<String, dynamic>();
    if (sets['${e.slot}'] == null) {
      final sug = suggest(e, deload, logOf(e.ex.id), loadOf(e.ex.id));
      sets['${e.slot}'] = [
        for (var i = 0; i < e.sets; i++) {'kg': sug.kg ?? '', 'reps': sug.reps ?? '', 'done': false},
      ];
      ses['sets'] = sets;
      s['session'] = ses;
    }
    return [for (final x in sets['${e.slot}'] as List) (x as Map).cast<String, dynamic>()];
  }

  void setSessionSets(PlanExercise e, List<Map<String, dynamic>> list) {
    final ses = session!;
    final sets = (ses['sets'] as Map).cast<String, dynamic>();
    sets['${e.slot}'] = list;
    ses['sets'] = sets;
    s['session'] = ses;
  }

  void setSessionIdx(int i) {
    final ses = session!;
    ses['idx'] = i;
    s['session'] = ses;
    changed();
  }

  void touchSession() {
    final ses = session!;
    ses['lastTs'] = DateTime.now().millisecondsSinceEpoch;
    s['session'] = ses;
  }

  (int done, int total) sessionCount(PlanDay day) {
    final ses = session;
    var done = 0, total = 0;
    for (final e in day.exercises) {
      total += e.sets;
      final l = (ses?['sets'] as Map?)?['${e.slot}'] as List?;
      if (l != null) done += l.where((x) => (x as Map)['done'] == true).length;
    }
    return (done, total);
  }

  WorkoutResult finishSession() {
    final ses = session!;
    final before = cycleInfo();
    final plan = planFor(before.cycle);
    final sd = (ses['day'] as num).toInt();
    final day = plan.days[sd];
    final (cntDone, cntTotal) = sessionCount(day);
    final startTs = (ses['startTs'] as num).toInt();
    final lastTs = (ses['lastTs'] as num?)?.toInt();
    final old = (lastTs ?? startTs) < dayStart();
    final ts = old ? math.max(lastTs ?? 0, startTs) : DateTime.now().millisecondsSinceEpoch;
    final date = tsIso(ts);
    final prs = <String>[];
    var volume = 0.0;
    final logRaw = (s['log'] as Map? ?? {}).cast<String, dynamic>();
    for (final e in day.exercises) {
      final raw = ((ses['sets'] as Map)['${e.slot}'] as List?) ?? const [];
      final done = [
        for (final x in raw)
          if ((x as Map)['done'] == true)
            LoggedSet(hasLoad(e) ? (_num(x['kg']) ?? 0) : 0, (_num(x['reps']) ?? 0).round()),
      ];
      if (done.isEmpty) continue;
      final hist = logOf(e.ex.id);
      if (kindOf(e) == SetKind.reps && hasLoad(e) && hist.isNotEmpty) {
        final prevKg = hist.expand((h) => h.sets).fold<double>(0, (a, x) => math.max(a, x.kg));
        final prev1 = hist.expand((h) => h.sets).fold<double>(0, (a, x) => math.max(a, e1rm(x.kg, x.reps)));
        final kg = done.fold<double>(0, (a, x) => math.max(a, x.kg));
        final r1 = done.fold<double>(0, (a, x) => math.max(a, e1rm(x.kg, x.reps)));
        if (kg > prevKg) {
          prs.add('${e.ex.name}: nuevo peso máximo, ${kgFmt(kg)} kg');
        } else if (r1 > prev1 + 0.01) {
          prs.add('${e.ex.name}: mejor marca (1RM estimado ${kgFmt((r1 * 2).round() / 2)} kg)');
        }
      }
      final list = (logRaw[e.ex.id] as List?) ?? [];
      list.add({'ts': ts, 'date': date, 'sets': [for (final x in done) x.toJson()]});
      logRaw[e.ex.id] = list;
      volume += done.fold<double>(0, (a, x) => a + x.kg * x.reps);
    }
    s['log'] = logRaw;
    final doneSlots = day.exercises.where((e) => (((ses['sets'] as Map)['${e.slot}'] as List?) ?? const []).any((x) => (x as Map)['done'] == true)).length;
    final minutes = ((ts - startTs) / 60000).round();
    (s['history'] as List).add({
      'date': date,
      'ts': ts,
      'name': day.name,
      'done': doneSlots,
      'total': day.exercises.length,
      'week': before.week,
      'block': before.block,
      'sets': cntDone,
      'volume': volume.round(),
      'min': minutes,
    });
    (s['history'] as List).sort((a, b) => ((a['ts'] as num?) ?? 0).compareTo((b['ts'] as num?) ?? 0));
    (s['done'] as Map)['$sd'] = <int>[];
    s['day'] = (sd + 1) % plan.days.length;
    s['session'] = null;
    final after = cycleInfo();
    changed();
    return WorkoutResult(
      dayName: day.name,
      dayType: day.type,
      minutes: math.max(1, minutes),
      sets: cntDone,
      totalSets: cntTotal,
      volume: volume.round(),
      prs: prs,
      cycleMsg: _cycleMsg(before, after),
    );
  }

  static double? _num(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v.replaceAll(',', '.')) : null);

  void cycleBarKg() {
    s['barKg'] = barKg == 20 ? 15 : barKg == 15 ? 10 : 20;
    changed();
  }

  // ---------- Nutrición ----------

  void toggleVeg() {
    s['veg'] = !veg;
    changed();
  }

  void nextMenu() {
    s['menuShift'] = menuShift + 1;
    changed();
  }

  (double water, double protein) get intake {
    final it = s['intake'] as Map?;
    if (it == null || it['date'] != todayIso()) return (0, 0);
    return ((it['water'] as num? ?? 0).toDouble(), (it['protein'] as num? ?? 0).toDouble());
  }

  void addIntake({double water = 0, double protein = 0}) {
    final (w, p) = intake;
    s['intake'] = {'date': todayIso(), 'water': math.max(0, w + water), 'protein': math.max(0, p + protein)};
    changed();
  }

  // ---------- Progreso ----------

  void logWeight(double kg) {
    final d = todayIso();
    final list = (s['weights'] as List);
    final i = list.indexWhere((w) => (w as Map)['date'] == d);
    if (i >= 0) {
      (list[i] as Map)['kg'] = kg;
    } else {
      list.add({'date': d, 'kg': kg});
    }
    list.sort((a, b) => (a['date'] as String).compareTo(b['date'] as String));
    final p = s['profile'] as Map?;
    if (p != null) p['peso'] = kg;
    changed();
  }

  static const kMeasures = [('cintura', 'Cintura'), ('cadera', 'Cadera'), ('pecho', 'Pecho'), ('brazo', 'Brazo'), ('muslo', 'Muslo'), ('cuello', 'Cuello')];

  void saveMeasures(Map<String, double> values) {
    final entry = <String, dynamic>{'date': todayIso(), ...values};
    final list = s['measures'] as List;
    final i = list.indexWhere((x) => (x as Map)['date'] == entry['date']);
    if (i >= 0) {
      list[i] = {...(list[i] as Map), ...entry};
    } else {
      list.add(entry);
    }
    list.sort((a, b) => (a['date'] as String).compareTo(b['date'] as String));
    final p = s['profile'] as Map?;
    if (p != null) {
      for (final k in const ['cintura', 'cadera', 'cuello']) {
        if (values[k] != null) p[k] = values[k];
      }
    }
    changed();
  }

  double? weightAt(String date) {
    double? w;
    for (final x in weights) {
      if (x.$1.compareTo(date) <= 0) w = x.$2;
    }
    return w;
  }

  StreakInfo streak() => streakInfo(history, profile?.dias ?? 3);

  List<Medal> medals() {
    final h = history;
    final lg = log;
    final ups = lg.values
        .where((l) => l.length > 1 && l.last.sets.fold<double>(0, (a, x) => math.max(a, x.kg)) > l.first.sets.fold<double>(0, (a, x) => math.max(a, x.kg)))
        .length;
    return medalList(
      sessions: h.length,
      bestStreak: streak().best,
      tons: h.fold<int>(0, (x, e) => x + e.volume) / 1000,
      ups: ups,
      cycles: profile != null ? cycleInfo().idx ~/ 4 : 0,
      photos: photos.length,
      measures: measures.length,
      backup: lastBackup != null,
    );
  }

  void _checkMedals() {
    if (profile == null) return;
    final got = medals().where((m) => m.ok).toList();
    final seen = s['medals'] as List?;
    if (seen == null) {
      // Primera vez: sin celebrar las que ya estaban conseguidas.
      s['medals'] = <dynamic>[for (final m in got) m.id];
      return;
    }
    final fresh = got.where((m) => !seen.contains(m.id)).toList();
    if (fresh.isEmpty) return;
    s['medals'] = <dynamic>[...seen, for (final m in fresh) m.id];
    freshMedals.addAll(fresh);
  }

  /// auto | light | dark
  String get themeMode => s['theme'] as String? ?? 'auto';

  void setPref(String key, Object? value) {
    s[key] = value;
    changed();
  }

  // ---------- Fotos ----------

  Future<void> _savePhotoIndex() async {
    final d = Directory('${dir.path}/photos');
    if (!d.existsSync()) d.createSync(recursive: true);
    await File('${d.path}/index.json').writeAsString(jsonEncode([for (final p in photos) p.toIndex()]));
  }

  Future<void> addPhoto(List<int> jpeg, String pose) async {
    final d = Directory('${dir.path}/photos');
    if (!d.existsSync()) d.createSync(recursive: true);
    final id = DateTime.now().millisecondsSinceEpoch;
    final f = File('${d.path}/$id.jpg');
    await f.writeAsBytes(jpeg, flush: true);
    photos.add(Photo(id: id, date: todayIso(), pose: pose, file: f));
    final cmp = (s['photoCmp'] as Map? ?? {}).cast<String, dynamic>();
    cmp[pose] = null;
    s['photoCmp'] = cmp;
    await _savePhotoIndex();
    changed();
  }

  Future<void> deletePhoto(int id) async {
    final i = photos.indexWhere((p) => p.id == id);
    if (i < 0) return;
    try {
      photos[i].file.deleteSync();
    } catch (_) {}
    photos.removeAt(i);
    await _savePhotoIndex();
    changed();
  }

  // ---------- Copia de seguridad (mismo formato que la web) ----------

  Future<String> exportJson() async {
    s['lastBackup'] = DateTime.now().millisecondsSinceEpoch;
    s['backupSnooze'] = null;
    final ph = <Map<String, dynamic>>[];
    for (final p in photos) {
      final bytes = await p.file.readAsBytes();
      ph.add({'id': p.id, 'date': p.date, 'pose': p.pose, 'data': 'data:image/jpeg;base64,${base64Encode(bytes)}'});
    }
    final json = jsonEncode({'app': 'mi-rutina', 'version': 2, 'created': DateTime.now().toUtc().toIso8601String(), 'state': {...s}..remove('drive'), 'photos': ph}); // la cuenta de Drive no viaja en la copia
    changed();
    return json;
  }

  /// Lee una copia sin aplicarla, para pedir confirmación.
  static ({Map<String, dynamic> state, List<dynamic>? photos, String? created})? parseBackup(String text) {
    Object? data;
    try {
      data = jsonDecode(text);
    } catch (_) {
      return null;
    }
    if (data is! Map) return null;
    final st = data['app'] == 'mi-rutina' ? data['state'] : data;
    if (st is! Map || !st.containsKey('profile')) return null;
    final ph = data['app'] == 'mi-rutina' && data['photos'] is List ? data['photos'] as List : null;
    return (state: Map<String, dynamic>.from(st), photos: ph, created: data['created'] as String?);
  }

  Future<int> restore(({Map<String, dynamic> state, List<dynamic>? photos, String? created}) b) async {
    final drive = s['drive']; // la conexión con Drive es de este teléfono
    s = {...defaults(), ...b.state}..remove('drive');
    if (drive != null) s['drive'] = drive;
    s['lastBackup'] ??= DateTime.now().millisecondsSinceEpoch;
    var failed = 0;
    if (b.photos != null) {
      for (final p in [...photos]) {
        try {
          p.file.deleteSync();
        } catch (_) {}
      }
      photos.clear();
      final d = Directory('${dir.path}/photos');
      if (!d.existsSync()) d.createSync(recursive: true);
      for (final x in b.photos!) {
        try {
          final m = x as Map;
          final data = m['data'] as String;
          final bytes = base64Decode(data.substring(data.indexOf(',') + 1));
          final id = (m['id'] as num).toInt();
          final f = File('${d.path}/$id.jpg');
          await f.writeAsBytes(bytes, flush: true);
          photos.add(Photo(id: id, date: m['date'] as String, pose: m['pose'] as String? ?? 'frente', file: f));
        } catch (_) {
          failed++;
        }
      }
      photos.sort((a, b) => a.date.compareTo(b.date) != 0 ? a.date.compareTo(b.date) : a.id - b.id);
      await _savePhotoIndex();
    }
    changed();
    return failed;
  }

  Future<void> resetAll() async {
    s = defaults();
    for (final p in photos) {
      try {
        p.file.deleteSync();
      } catch (_) {}
    }
    photos.clear();
    await _savePhotoIndex();
    changed();
  }
}
