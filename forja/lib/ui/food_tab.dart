import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/nutrition.dart';
import '../logic/plan.dart';
import '../logic/training.dart';
import '../state/store.dart';
import 'common.dart';
import 'profile_form.dart';

class FoodTab extends StatelessWidget {
  const FoodTab({super.key, required this.store, required this.onEditProfile});
  final Store store;
  final VoidCallback onEditProfile;

  @override
  Widget build(BuildContext context) {
    final p = store.profile!;
    final n = nutrition(p);
    final rec = recommendGoal(p);
    int pct(double g, int kcal) => (g * kcal / n.target * 100).round();
    final adjText = n.adj < 0
        ? 'un déficit del ${(-n.adj * 100).round()}%'
        : n.adj > 0
            ? 'un superávit del ${(n.adj * 100).round()}%'
            : 'mantenimiento';
    final pin = ((n.bmi - 15) / (40 - 15)).clamp(0.0, 1.0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      children: [
        if (rec != null && rec.conflict)
          GoalRecCard(
            rec: rec,
            objetivo: p.objetivo,
            inForm: false,
            onUse: (g) async {
              if (await confirm(context,
                  '¿Cambiar tu objetivo a «${kLabels['objetivo']![g]}»? Tu rutina y tus calorías se adaptarán y el ciclo empezará de nuevo en la semana 1.')) {
                store.setGoal(g);
                if (context.mounted) toast(context, '🎯 Objetivo cambiado: ${kLabels['objetivo']![g]}');
              }
            },
          ),
        if (n.warnings.isNotEmpty) Panel(border: kInfo.withValues(alpha: .35), child: Bullets(n.warnings)),
        _IntakeCard(store: store, n: n),
        Panel(
          gradient: LinearGradient(colors: [const Color(0xFF6D4AFF).withValues(alpha: .3), const Color(0xFF22D3EE).withValues(alpha: .1)]),
          border: const Color(0x33A78BFA),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Calorías diarias objetivo', style: kMutedSmall),
            Text.rich(TextSpan(children: [
              TextSpan(text: fmtNum((n.target / 10).round() * 10), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
              const TextSpan(text: ' kcal', style: TextStyle(color: kMuted)),
            ])),
            const SizedBox(height: 4),
            Text(
                'Tu gasto estimado es ${fmtNum((n.tdee / 10).round() * 10)} kcal; aplicamos $adjText para ${kLabels['objetivo']![p.objetivo]!.toLowerCase()}. Ritmo esperado: ${n.weeklyChange}.',
                style: kMutedSmall),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Macronutrientes al día', style: kH3),
            const SizedBox(height: 12),
            Row(children: [
              _macro('Proteína', n.protein, pct(n.protein, 4), const Color(0xFFFB7185)),
              const SizedBox(width: 8),
              _macro('Carbohidratos', n.carbs, pct(n.carbs, 4), const Color(0xFF22D3EE)),
              const SizedBox(width: 8),
              _macro('Grasas', n.fat, pct(n.fat, 9), const Color(0xFFFBBF24)),
            ]),
            const SizedBox(height: 12),
            Text(
                'Proteína: ${fmtNum(n.protPerKg, n.protPerKg % 1 == 0 ? 0 : 1)} g por kg${n.refWeight != p.peso ? ' de tu peso de referencia (${fmtNum(n.refWeight, 1)} kg, el correspondiente a un IMC de 25)' : ' de peso corporal'}. Repártela en 3–5 comidas de 25–40 g.',
                style: kMutedSmall),
            Fold(
              title: const Text('Ejemplos de alimentos', style: TextStyle(color: kAccent, fontSize: 14, fontWeight: FontWeight.w600)),
              children: const [
                Bullets([
                  '<b>Proteína:</b> pollo, pavo, huevos, atún, pescado, carne magra, yogur griego, queso fresco, lentejas, frijoles, tofu, proteína en polvo.',
                  '<b>Carbohidratos:</b> arroz, avena, papa, camote/batata, pasta, pan integral, arepa, tortilla, frutas, legumbres.',
                  '<b>Grasas:</b> aguacate, aceite de oliva, frutos secos, mantequilla de maní, semillas, yema de huevo.',
                  '<b>Siempre:</b> verduras en 2 comidas al día como mínimo (fibra y saciedad).',
                ]),
              ],
            ),
          ]),
        ),
        const SectionTitle('🍽️ Ideas de comidas'),
        _MenuCard(store: store, n: n),
        StatGrid([
          Stat(k: 'Agua al día', v: fmtNum(n.water / 1000, 1), unit: 'L', sub: const Text('Más si hace calor o sudas mucho', style: kMutedSmall)),
          Stat(k: 'Metabolismo basal', v: fmtNum(n.bmr.round()), unit: 'kcal', sub: const Text('Lo que gastas en reposo', style: kMutedSmall)),
        ]),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Índice de masa corporal (IMC)', style: kH3),
            const SizedBox(height: 6),
            Row(children: [
              Text(fmtNum(n.bmi, 1), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(width: 10),
              Tag(n.cat.label, color: n.cat.cls == 'ok' ? kOk : n.cat.cls == 'warn' ? kWarn : kBad),
            ]),
            const SizedBox(height: 10),
            LayoutBuilder(builder: (c, box) {
              return SizedBox(
                height: 18,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(
                    top: 5,
                    bottom: 5,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        gradient: const LinearGradient(
                          colors: [kInfo, kOk, kOk, kWarn, Color(0xFFF97316), kBad],
                          stops: [0, .14, .4, .6, .8, 1],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: pin * (box.maxWidth - 6),
                    top: 0,
                    bottom: 0,
                    child: Container(width: 6, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(3))),
                  ),
                ]),
              );
            }),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (final t in const ['15', '18,5', '25', '30', '35', '40']) Text(t, style: const TextStyle(color: kMuted, fontSize: 11)),
            ]),
            const SizedBox(height: 10),
            RichB(
                'Para tu altura (${fmtNum(p.altura)} cm), el rango de peso "normal" según el IMC es <b>${fmtNum(n.healthyMin, 1)} – ${fmtNum(n.healthyMax, 1)} kg</b>. Ojo: el IMC no distingue músculo de grasa; si entrenas fuerza desde hace tiempo, puede darte "sobrepeso" estando en forma. Por eso conviene mirar también la cintura.',
                style: kMutedSmall),
          ]),
        ),
        if (n.bf != null || n.whtr != null) ...[
          StatGrid([
            if (n.bf != null)
              Stat(k: 'Grasa corporal estimada', v: fmtNum(n.bf!.value, 1), unit: '%', sub: Tag(n.bf!.label, color: n.bf!.label == 'Elevado' ? kBad : kOk)),
            if (n.whtr != null)
              Stat(
                k: 'Cintura / altura',
                v: fmtNum(n.whtr!, 2),
                sub: Tag(n.whtr! < .5 ? 'Saludable' : n.whtr! < .6 ? 'Riesgo aumentado' : 'Riesgo alto', color: n.whtr! < .5 ? kOk : n.whtr! < .6 ? kWarn : kBad),
              ),
          ]),
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
                'La grasa corporal se estima con el método de la Marina de EE. UU. (margen de error de ±3–4%). Un índice cintura/altura por debajo de 0,5 se asocia a menor riesgo cardiovascular.',
                style: kMutedSmall),
          ),
        ] else
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('💡 Añade tu cintura y cuello en el perfil para estimar tu % de grasa corporal y tu índice cintura/altura, que son mejores indicadores que el IMC.',
                  style: kMutedSmall),
              const SizedBox(height: 10),
              SoftButton(label: 'Añadir medidas', onPressed: onEditProfile),
            ]),
          ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Cómo se calcula', style: kH3),
            const SizedBox(height: 8),
            Bullets([
              'Metabolismo basal con la fórmula de Mifflin-St Jeor, la más precisa para la población general.',
              'Gasto total = basal × ${fmtNum(n.factor, 2)} (según tu actividad diaria y ${p.dias} días de entrenamiento).',
              'Son estimaciones: pésate 2–3 veces por semana en ayunas. Si en 2–3 semanas tu peso no va en la dirección esperada, ajusta ±150–200 kcal.',
            ], style: kMutedSmall),
          ]),
        ),
        const Text(
          'Proteína de los alimentos: valores aproximados. Si tienes diabetes, enfermedad renal, estás embarazada o tienes antecedentes de trastornos alimentarios, consulta con un profesional antes de seguir un plan de calorías.',
          style: kMutedSmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _macro(String label, double g, int pct, Color c) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(color: c.withValues(alpha: .1), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.withValues(alpha: .35))),
          child: Column(children: [
            Text('${fmtNum(g)} g', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c)),
            const SizedBox(height: 2),
            Text('$label · $pct%', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: kMuted)),
          ]),
        ),
      );
}

class _IntakeCard extends StatelessWidget {
  const _IntakeCard({required this.store, required this.n});
  final Store store;
  final Nutrition n;

  static const _foods = [('🥚', 'Huevo', 6), ('🍗', 'Pechuga 100 g', 31), ('🐟', 'Atún (lata)', 25), ('🥛', 'Vaso de leche', 8), ('🥣', 'Yogur griego', 10), ('🫘', 'Lentejas (taza)', 18), ('🧀', 'Queso 30 g', 7), ('🥤', 'Batido de proteína', 24)];

  void _add(BuildContext context, {double water = 0, double protein = 0}) {
    final (w0, p0) = store.intake;
    final wGoal = (n.water / 250).round() * 250.0, pGoal = n.protein.roundToDouble();
    store.addIntake(water: water, protein: protein);
    HapticFeedback.lightImpact();
    final (w, p) = store.intake;
    if (water > 0 && w >= wGoal && w0 < wGoal) toast(context, '💧 ¡Meta de agua cumplida!');
    if (protein > 0 && p >= pGoal && p0 < pGoal) toast(context, '🥩 ¡Meta de proteína cumplida!');
  }

  @override
  Widget build(BuildContext context) {
    final (w, p) = store.intake;
    final wGoal = (n.water / 250).round() * 250.0, pGoal = n.protein.round();
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [Expanded(child: Text('Hoy', style: kH3)), Text('Se reinicia cada día', style: kMutedSmall)]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _Ring(frac: w / wGoal, big: '${fmtNum(w / 1000, w % 1000 != 0 ? 2 : 0)} L', small: 'de ${fmtNum(wGoal / 1000, 1)} L', label: '💧 Agua', color: kCyan)),
          Expanded(child: _Ring(frac: p / pGoal, big: '${fmtNum(p)} g', small: 'de $pGoal g', label: '🥩 Proteína', color: const Color(0xFFFB7185))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: SoftButton(label: '+ Vaso 250 ml', onPressed: () => _add(context, water: 250))),
          const SizedBox(width: 6),
          Expanded(child: SoftButton(label: '+ Botella 500', onPressed: () => _add(context, water: 500))),
          const SizedBox(width: 6),
          IconButton.outlined(onPressed: () => _add(context, water: -250), icon: const Icon(Icons.remove), tooltip: 'Quitar 250 ml'),
        ]),
        const SizedBox(height: 12),
        const Text('Suma proteína tocando lo que comiste:', style: kMutedSmall),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: .82,
          children: [
            for (final (e, l, g) in _foods)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _add(context, protein: g.toDouble()),
                child: Container(
                  decoration: BoxDecoration(color: kSurface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: kBorder)),
                  padding: const EdgeInsets.all(4),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(e, style: const TextStyle(fontSize: 22)),
                    Text(l, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 11, height: 1.15)),
                    Text('+$g g', style: const TextStyle(fontSize: 11, color: kMuted)),
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: SoftButton(label: '+5 g', onPressed: () => _add(context, protein: 5))),
          const SizedBox(width: 6),
          Expanded(child: SoftButton(label: '+20 g', onPressed: () => _add(context, protein: 20))),
          const SizedBox(width: 6),
          IconButton.outlined(onPressed: () => _add(context, protein: -5), icon: const Icon(Icons.remove), tooltip: 'Quitar 5 g'),
        ]),
      ]),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.frac, required this.big, required this.small, required this.label, required this.color});
  final double frac;
  final String big, small, label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final f = frac.isFinite ? math.min(1.0, frac) : 0.0;
    return Column(children: [
      SizedBox(
        width: 118,
        height: 118,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: f),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Stack(alignment: Alignment.center, children: [
            SizedBox.expand(child: CircularProgressIndicator(value: v, strokeWidth: 10, color: color, backgroundColor: const Color(0x1AFFFFFF), strokeCap: StrokeCap.round)),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(big, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(small, style: const TextStyle(fontSize: 11.5, color: kMuted)),
            ]),
            if (frac >= 1) const Positioned(top: 6, right: 10, child: Icon(Icons.check_circle, color: kOk, size: 20)),
          ]),
        ),
      ),
      const SizedBox(height: 6),
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
    ]);
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.store, required this.n});
  final Store store;
  final Nutrition n;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dayIdx = (now.millisecondsSinceEpoch + now.timeZoneOffset.inMilliseconds) ~/ 86400000;
    final m = mealPlan(n.target, n.protein, veg: store.veg, seed: dayIdx + store.menuShift);
    final dk = m.macros.k - n.target, dp = m.macros.p - n.protein;
    final tip = dk < -n.target * .06
        ? 'Te faltan unas ${fmtNum((-dk / 10).round() * 10)} kcal: añade un puñado de frutos secos, un plátano o algo más de arroz.'
        : dk > n.target * .06
            ? 'Se pasa unas ${fmtNum((dk / 10).round() * 10)} kcal: reduce un poco el pan, el arroz o el aceite.'
            : '';
    final ptip = dp < -n.protein * .1 ? 'Te faltan unos ${(-dp).round()} g de proteína: añade un yogur griego o un batido de proteína.' : '';
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Switch(value: store.veg, onChanged: (_) => store.toggleVeg()),
          const SizedBox(width: 6),
          const Expanded(child: Text('🌱 Vegetariano', style: TextStyle(fontWeight: FontWeight.w600))),
          TextButton.icon(onPressed: store.nextMenu, icon: const Icon(Icons.refresh, size: 18), label: const Text('Otro menú')),
        ]),
        RichB('Un ejemplo de día que cuadra con tus <b>${fmtNum((n.target / 10).round() * 10)} kcal</b> y <b>${fmtNum(n.protein)} g de proteína</b>. Cambia cada día; puedes repetir el que más te guste.',
            style: kMutedSmall),
        const SizedBox(height: 6),
        for (final meal in m.meals)
          Fold(
            title: Row(children: [
              Text(meal.icon, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(meal.label, style: const TextStyle(fontSize: 11.5, color: kMuted)),
                  Text(meal.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${fmtNum((meal.macros.k / 10).round() * 10)} kcal', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                Text('${meal.macros.p.round()} g prot.', style: const TextStyle(fontSize: 11.5, color: kMuted)),
              ]),
            ]),
            children: [
              for (final it in meal.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text(it.name, style: kSmall)),
                    const SizedBox(width: 10),
                    Flexible(child: Text(it.text, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
                  ]),
                ),
            ],
          ),
        const Divider(),
        const Text('Total del día', style: kMutedSmall),
        const SizedBox(height: 2),
        Text('${fmtNum((m.macros.k / 10).round() * 10)} kcal · ${m.macros.p.round()} g prot. · ${m.macros.c.round()} g hidr. · ${m.macros.f.round()} g grasa',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        if (tip.isNotEmpty || ptip.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text('💡 ${[tip, ptip].where((t) => t.isNotEmpty).join(' ')}', style: const TextStyle(color: kWarn, fontSize: 13))),
        const SizedBox(height: 8),
        const Text(
            'Pesos de arroz, pasta, legumbres y carnes: ya cocinados. Puedes cambiar un alimento por otro parecido (pollo por pavo, arroz por papa…). Verduras: todas las que quieras.',
            style: kMutedSmall),
      ]),
    );
  }
}
