import 'package:material_ui/material_ui.dart';

import '../logic/models.dart';
import '../logic/nutrition.dart';
import '../logic/plan.dart';
import '../state/store.dart';
import 'common.dart';

/// Tarjeta del objetivo recomendado según las medidas.
class GoalRecCard extends StatelessWidget {
  const GoalRecCard({super.key, required this.rec, required this.objetivo, required this.onUse, this.inForm = true});
  final GoalAdvice rec;
  final String? objetivo;
  final ValueChanged<String> onUse;
  final bool inForm;

  @override
  Widget build(BuildContext context) {
    final o = objetivo;
    final ok = o != null && (o == rec.target || !rec.conflict);
    final color = rec.goal == 'grasa'
        ? kWarn
        : rec.goal == 'recomp'
            ? kCyan
            : kOk;
    final label = kLabels['objetivo']![rec.target]!;
    return Panel(
      border: color.withValues(alpha: .45),
      color: Color.alphaBlend(color.withValues(alpha: .07), kSurface),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('🎯 Objetivo recomendado según tus medidas${rec.sure ? '' : ' (orientativo)'}', style: kMutedSmall),
        const SizedBox(height: 4),
        Text(rec.title, style: kH3),
        const SizedBox(height: 6),
        RichB(rec.why),
        if (rec.goal == 'recomp') ...[
          const SizedBox(height: 6),
          const RichB('En la app: elige <b>Ganar músculo</b> y te ajustamos las calorías a mantenimiento.', style: kMutedSmall),
        ],
        const SizedBox(height: 8),
        if (ok)
          Text('✓ ${o == rec.target ? 'Tu objetivo coincide con la recomendación.' : 'Tu objetivo es compatible con la recomendación.'}',
              style: const TextStyle(color: kOk, fontSize: 13.5, fontWeight: FontWeight.w600))
        else ...[
          if (o != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('⚠️ Has elegido «${kLabels['objetivo']![o]}». Puedes mantenerlo, pero según tus medidas te iría mejor «$label».',
                  style: const TextStyle(color: kWarn, fontSize: 13.5)),
            ),
          SizedBox(
            width: double.infinity,
            child: SoftButton(label: inForm ? 'Elegir «$label»' : 'Cambiar mi objetivo a «$label»', onPressed: () => onUse(rec.target)),
          ),
        ],
      ]),
    );
  }
}

class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key, required this.store});
  final Store store;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final _nombre = TextEditingController();
  final _edad = TextEditingController();
  final _altura = TextEditingController();
  final _peso = TextEditingController();
  final _cintura = TextEditingController();
  final _cuello = TextEditingController();
  final _cadera = TextEditingController();
  String? sexo, objetivo;
  String nivel = 'principiante', actividad = 'sedentaria';
  final lugares = <String>{'gym'};
  int dias = 3, inicio = 0, duracion = 60;
  bool barra = false, paralelas = false;
  final lesiones = <String>{};
  String? error;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final p = widget.store.profile;
    if (p != null) {
      String t(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toInt().toString() : v.toString().replaceAll('.', ','));
      _nombre.text = p.nombre;
      _edad.text = t(p.edad);
      _altura.text = t(p.altura);
      _peso.text = t(p.peso);
      _cintura.text = t(p.cintura);
      _cuello.text = t(p.cuello);
      _cadera.text = t(p.cadera);
      sexo = p.sexo;
      objetivo = p.objetivo;
      nivel = p.nivel;
      lugares
        ..clear()
        ..addAll(p.lugares);
      actividad = p.actividad;
      dias = p.dias;
      inicio = p.inicio;
      duracion = p.duracion;
      barra = p.barra;
      paralelas = p.paralelas;
      lesiones.addAll(p.lesiones);
    }
    for (final c in [_altura, _peso, _cintura, _cuello, _cadera, _edad]) {
      c.addListener(() => setState(() {}));
    }
  }

  double? _n(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  /// En el orden del formulario, para que el plan no dependa del orden en que se tocaron.
  List<String> get _places => [for (final l in const ['gym', 'mancuernas', 'calistenia', 'corporal']) if (lugares.contains(l)) l];

  void _togglePlace(String l) => setState(() {
        if (lugares.contains(l)) {
          if (lugares.length > 1) lugares.remove(l); // siempre queda al menos uno
        } else if (l == 'corporal') {
          lugares
            ..clear()
            ..add(l); // "Sin equipo" no se combina con lo demás
        } else {
          lugares
            ..remove('corporal')
            ..add(l);
        }
      });

  Profile? _read() {
    final edad = _n(_edad), altura = _n(_altura), peso = _n(_peso);
    if (sexo == null || edad == null || altura == null || peso == null) return null;
    return Profile(
      nombre: _nombre.text.trim(),
      sexo: sexo!,
      edad: edad,
      altura: altura,
      peso: peso,
      cintura: _n(_cintura),
      cuello: _n(_cuello),
      cadera: _n(_cadera),
      objetivo: objetivo ?? '',
      nivel: nivel,
      dias: dias,
      inicio: inicio,
      duracion: duracion,
      lugar: _places.first,
      lugares: _places,
      barra: barra,
      paralelas: paralelas,
      actividad: actividad,
      lesiones: [for (final l in const ['rodilla', 'espalda', 'hombro']) if (lesiones.contains(l)) l],
    );
  }

  String? _validate() {
    final edad = _n(_edad), altura = _n(_altura), peso = _n(_peso);
    if (sexo == null) return 'Selecciona tu sexo (se usa para calcular tu metabolismo).';
    if (edad == null || edad < 12 || edad > 100) return 'Introduce una edad entre 12 y 100 años.';
    if (altura == null || altura < 120 || altura > 230) return 'Introduce tu altura en centímetros (por ejemplo 172).';
    if (peso == null || peso < 30 || peso > 300) return 'Introduce tu peso en kilogramos (por ejemplo 75).';
    if (objetivo == null) return 'Elige tu objetivo principal.';
    return null;
  }

  void _submit() {
    final e = _validate();
    if (e != null) {
      setState(() => error = e);
      _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      return;
    }
    final isNew = widget.store.profile == null;
    widget.store.saveProfile(_read()!);
    Navigator.of(context).pop(isNew ? '¡Tu plan está listo!' : 'Plan actualizado');
  }

  Widget _field(String label, TextEditingController c, {bool decimal = true}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: kMutedSmall),
          const SizedBox(height: 5),
          TextField(controller: c, keyboardType: TextInputType.numberWithOptions(decimal: decimal), textInputAction: TextInputAction.next),
        ]),
      );

  Widget _q(String label, Widget child, {String? help}) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
          const SizedBox(height: 8),
          child,
          if (help != null) ...[const SizedBox(height: 6), Text(help, style: kMutedSmall)],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final isNew = widget.store.profile == null;
    final p = _read();
    final rec = p == null ? null : recommendGoal(p);
    return Scaffold(
      appBar: AppBar(title: Text(isNew ? 'Crea tu plan' : 'Tu perfil')),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (isNew)
            const Panel(
              child: Text('Responde estas preguntas y te armamos una rutina, un plan de calorías y macros a tu medida. Todo es gratis y tus datos se guardan solo en tu teléfono.',
                  style: kSmall),
            ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _q('Nombre (opcional)', TextField(controller: _nombre, textCapitalization: TextCapitalization.words)),
              _q('Sexo', Seg(options: const [('hombre', 'Hombre'), ('mujer', 'Mujer')], value: sexo, onChanged: (v) => setState(() => sexo = v))),
              Row(children: [
                _field('Edad', _edad, decimal: false),
                const SizedBox(width: 10),
                _field('Altura (cm)', _altura),
                const SizedBox(width: 10),
                _field('Peso (kg)', _peso),
              ]),
              const SizedBox(height: 6),
              Fold(
                initiallyExpanded: _cintura.text.isNotEmpty,
                title: const Text('+ Medidas para estimar tu % de grasa (opcional)', style: TextStyle(color: kAccent, fontSize: 14, fontWeight: FontWeight.w600)),
                children: [
                  const Text(
                      'Mide con cinta métrica, sin apretar. Cintura: a la altura del ombligo. Cuello: justo debajo de la nuez. Cadera (solo mujeres): en la parte más ancha de los glúteos.',
                      style: kMutedSmall),
                  const SizedBox(height: 10),
                  Row(children: [
                    _field('Cintura (cm)', _cintura),
                    const SizedBox(width: 10),
                    _field('Cuello (cm)', _cuello),
                    const SizedBox(width: 10),
                    _field('Cadera (cm)', _cadera),
                  ]),
                ],
              ),
            ]),
          ),
          if (rec != null) GoalRecCard(rec: rec, objetivo: objetivo, onUse: (g) => setState(() => objetivo = g)),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _q(
                  'Objetivo principal',
                  Seg(
                    options: const [('grasa', 'Perder grasa'), ('musculo', 'Ganar músculo'), ('fuerza', 'Ganar fuerza'), ('salud', 'Salud general')],
                    value: objetivo,
                    onChanged: (v) => setState(() => objetivo = v),
                  )),
              _q(
                  'Experiencia entrenando',
                  Seg(
                    options: const [('principiante', 'Menos de 6 meses'), ('intermedio', '6 meses – 2 años'), ('avanzado', 'Más de 2 años')],
                    value: nivel,
                    onChanged: (v) => setState(() => nivel = v),
                  )),
              _q('Días por semana', Seg(options: [for (var d = 2; d <= 6; d++) (d, '$d')], value: dias, onChanged: (v) => setState(() => dias = v))),
              _q(
                'Empiezo la semana el',
                Seg(options: [for (var i = 0; i < 7; i++) (i, kWeekdays[i].substring(0, 3))], value: inicio, onChanged: (v) => setState(() => inicio = v)),
                help: 'Los demás días se acomodan dejando los descansos entre sesiones.',
              ),
              _q('Tiempo por sesión',
                  Seg(options: const [(30, '30 min'), (45, '45 min'), (60, '60 min'), (75, '75+ min')], value: duracion, onChanged: (v) => setState(() => duracion = v))),
              _q(
                '¿Con qué entrenas?',
                Seg<String>(
                  options: const [('gym', 'Gimnasio'), ('mancuernas', 'Casa con mancuernas'), ('calistenia', 'Parque / calistenia'), ('corporal', 'Sin equipo')],
                  value: null,
                  isSelected: lugares.contains,
                  onChanged: _togglePlace,
                ),
                help: 'Puedes marcar varios. Con mancuernas y calistenia a la vez, la rutina alterna ejercicios con pesas y con barra o paralelas.',
              ),
              if (!lugares.contains('gym') && !lugares.contains('calistenia')) ...[
              CheckboxListTile(
                value: barra,
                onChanged: (v) => setState(() => barra = v == true),
                title: const Text('Tengo barra de dominadas'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
              ),
              CheckboxListTile(
                value: paralelas,
                onChanged: (v) => setState(() => paralelas = v == true),
                title: const Text('Tengo paralelas para fondos'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
              ),
              ],
              const SizedBox(height: 8),
              _q(
                  'Actividad fuera del gym',
                  Seg(
                    options: const [('sedentaria', 'Sedentaria (oficina)'), ('ligera', 'Ligera (de pie, caminas)'), ('activa', 'Activa (trabajo físico)')],
                    value: actividad,
                    onChanged: (v) => setState(() => actividad = v),
                  )),
              _q(
                '¿Molestias o lesiones? (marca las que apliquen)',
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (v, l) in const [('rodilla', 'Rodilla'), ('espalda', 'Espalda baja'), ('hombro', 'Hombro')])
                    FilterChip(
                      label: Text(l),
                      selected: lesiones.contains(v),
                      onSelected: (on) => setState(() => on ? lesiones.add(v) : lesiones.remove(v)),
                      backgroundColor: kSurface2,
                      selectedColor: const Color(0xFF6D4AFF),
                      side: const BorderSide(color: kBorder),
                    ),
                ]),
              ),
            ]),
          ),
          if (error != null)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(error!, style: const TextStyle(color: kBad, fontWeight: FontWeight.w600))),
          GradButton(label: isNew ? 'Crear mi plan' : 'Actualizar mi plan', onPressed: _submit, big: true),
          const SizedBox(height: 18),
          const Text(
            'Esta app da recomendaciones generales y no sustituye a un médico, nutricionista o entrenador. Si tienes una condición médica, consulta antes de empezar.',
            style: kMutedSmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
