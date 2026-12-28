// Lleva a Forja los datos de la versión web (../js): ejercicios, fotos y los casos
// de prueba que comprueban que la lógica en Dart da lo mismo que la de JavaScript.
//   node tool/sync_web.js
const fs = require('fs');
const path = require('path');

const WEB = path.join(__dirname, '..', '..');
const OUT = path.join(__dirname, '..');
const EX = require(path.join(WEB, 'js', 'exercises.js'));
const L = require(path.join(WEB, 'js', 'logic.js'));

// 1) Ejercicios
fs.mkdirSync(path.join(OUT, 'assets', 'data'), { recursive: true });
fs.writeFileSync(path.join(OUT, 'assets', 'data', 'exercises.json'), JSON.stringify(EX));

// 1b) Figuras animadas de los ejercicios sin foto (poses clave de js/figures.js)
const FIG = require(path.join(WEB, 'js', 'figures.js'));
fs.writeFileSync(path.join(OUT, 'assets', 'data', 'figures.json'), JSON.stringify(Object.fromEntries(FIG.ids.map((id) => [id, FIG.data(id)]))));

// 1b') Maniquí 3D: figures.js tal cual (assets/fig3d). El bundle fig3d.js se genera aparte desde src3d/
// con esbuild en formato iife (--format=iife --global-name=FIG3D), porque la vista web no carga módulos ES desde archivos.
fs.mkdirSync(path.join(OUT, 'assets', 'fig3d'), { recursive: true });
fs.copyFileSync(path.join(WEB, 'js', 'figures.js'), path.join(OUT, 'assets', 'fig3d', 'figures.js'));

// 1c) Pitido del temporizador de descanso: dos tonos de 880 Hz (WAV de 16 bits)
{
  const rate = 22050, tone = 0.2, gap = 0.05, n = Math.round(rate * (tone * 2 + gap));
  const buf = Buffer.alloc(44 + n * 2);
  buf.write('RIFF', 0); buf.writeUInt32LE(36 + n * 2, 4); buf.write('WAVEfmt ', 8);
  buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20); buf.writeUInt16LE(1, 22); buf.writeUInt32LE(rate, 24);
  buf.writeUInt32LE(rate * 2, 28); buf.writeUInt16LE(2, 32); buf.writeUInt16LE(16, 34); buf.write('data', 36); buf.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const t = i / rate, k = t < tone ? t : t - tone - gap;
    const v = k >= 0 && k < tone ? Math.sin(2 * Math.PI * 880 * k) * 0.5 * Math.exp(-k * 18) : 0;
    buf.writeInt16LE(Math.round(v * 32767), 44 + i * 2);
  }
  fs.mkdirSync(path.join(OUT, 'assets', 'sound'), { recursive: true });
  fs.writeFileSync(path.join(OUT, 'assets', 'sound', 'beep.wav'), buf);
}

// 2) Fotos (inicio y final de cada ejercicio)
const imgFrom = path.join(WEB, 'img', 'ex');
const imgTo = path.join(OUT, 'assets', 'ex');
fs.rmSync(imgTo, { recursive: true, force: true });
fs.mkdirSync(imgTo, { recursive: true });
for (const f of fs.readdirSync(imgFrom)) fs.copyFileSync(path.join(imgFrom, f), path.join(imgTo, f));

// 3) Casos de prueba: planes, nutrición y menús para muchos perfiles
let seed = 7;
const rnd = (n) => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n; };
const pick = (a) => a[rnd(a.length)];
const cases = [];
for (let i = 0; i < 400; i++) {
  const sexo = pick(['hombre', 'mujer']);
  const p = {
    sexo, edad: 14 + rnd(60), altura: 150 + rnd(50), peso: 45 + rnd(80),
    objetivo: pick(['grasa', 'musculo', 'fuerza', 'salud']), nivel: pick(['principiante', 'intermedio', 'avanzado']),
    dias: 2 + rnd(5), inicio: rnd(7), duracion: pick([30, 45, 60, 75]), lugar: pick(['gym', 'mancuernas', 'calistenia', 'corporal']),
    barra: rnd(2) === 1, paralelas: rnd(3) === 1, actividad: pick(['sedentaria', 'ligera', 'activa']),
    lesiones: [['rodilla'], ['espalda'], ['hombro'], [], [], []][rnd(6)],
  };
  if (rnd(2)) { p.cintura = 65 + rnd(50); p.cuello = 30 + rnd(12); if (sexo === 'mujer') p.cadera = 85 + rnd(35); }
  const cycle = { week: 1 + rnd(4), block: rnd(4) };
  const swaps = rnd(3) === 0 ? { [`${cycle.block}:0-1`]: 1 + rnd(3) } : {};
  const plan = L.generatePlan(p, swaps, cycle);
  const n = L.nutrition(p);
  const rec = L.recommendGoal(p);
  const menuOpts = { veg: rnd(4) === 0, seed: rnd(50) };
  const menu = L.mealPlan(Math.round(n.target), Math.round(n.protein), menuOpts);
  cases.push({
    profile: p, cycle, swaps,
    plan: {
      phase: plan.phase,
      days: plan.days.map((d) => ({
        key: d.key, name: d.name, type: d.type, weekday: d.weekday,
        exercises: d.exercises.map((e) => ({
          slot: e.slot, pattern: e.pattern, role: e.role, id: e.ex.id, alternatives: e.alternatives,
          sets: e.sets, unit: e.unit, reps: e.reps, rest: e.rest, restSec: e.restSec, rir: e.rir, group: e.group || null,
        })),
      })),
      cardio: plan.cardio, notes: plan.notes,
    },
    nutrition: {
      bmi: n.bmi, target: n.target, protein: n.protein, fat: n.fat, carbs: n.carbs, water: n.water, tdee: n.tdee,
      bf: n.bf, warnings: n.warnings, weeklyChange: n.weeklyChange,
    },
    recommend: rec,
    menu: { ...menuOpts, k: menu.k, p: menu.p, meals: menu.meals.map((m) => ({ slot: m.slot, name: m.name, items: m.items.map((x) => [x.id, x.g, x.text]) })) },
  });
}
fs.mkdirSync(path.join(OUT, 'test', 'fixtures'), { recursive: true });
fs.writeFileSync(path.join(OUT, 'test', 'fixtures', 'web_cases.json'), JSON.stringify(cases));
console.log(`Ejercicios: ${Object.values(EX).flat().length} · figuras: ${FIG.ids.length} · fotos: ${fs.readdirSync(imgTo).length} · casos de prueba: ${cases.length}`);
