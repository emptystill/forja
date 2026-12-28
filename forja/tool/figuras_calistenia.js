// Poses de las figuras de calistenia de js/figures.js (codos y rodillas por cinemática inversa).
// Uso: node forja/tool/figuras_calistenia.js > figs.txt y reemplazar el bloque "Calistenia" de js/figures.js.
const UA = 22, FA = 21, TH = 23, SH = 21, HEAD = 13;
const sub = (a, b) => [a[0] - b[0], a[1] - b[1]];
const add = (a, b) => [a[0] + b[0], a[1] + b[1]];
const mul = (a, k) => [a[0] * k, a[1] * k];
const len = (a) => Math.hypot(a[0], a[1]) || 1;
const unit = (a) => mul(a, 1 / len(a));
const r1 = (n) => Math.round(n * 10) / 10;
const HINT = { L: [-1, 0], R: [1, 0], U: [0, -1], D: [0, 1], UL: [-1, -1], UR: [1, -1], DL: [-1, 1], DR: [1, 1], S: null };

// Articulación intermedia entre a y c con segmentos l1, l2, doblada hacia `hint`
function ik(a, c, l1, l2, hint) {
  const d = len(sub(c, a));
  const u = unit(sub(c, a));
  if (hint === 'S' || d >= l1 + l2 - 0.5) return add(a, mul(u, d * l1 / (l1 + l2))); // recta (o estirada)
  const x = (l1 * l1 - l2 * l2 + d * d) / (2 * d);
  const h = Math.sqrt(Math.max(0, l1 * l1 - x * x));
  const n = [-u[1], u[0]];
  const p1 = add(add(a, mul(u, x)), mul(n, h)), p2 = add(add(a, mul(u, x)), mul(n, -h));
  const hv = HINT[hint];
  const dot = (p) => (p[0] - a[0]) * hv[0] + (p[1] - a[1]) * hv[1];
  return dot(p1) >= dot(p2) ? p1 : p2;
}

// o: { hip, neck, h1, f1, h2?, f2?, eb1, eb2, kb1, kb2, head? }
function pose(o) {
  const p = {};
  const up = unit(sub(o.neck, o.hip));
  p.head = o.head || add(o.neck, mul(up, HEAD));
  p.neck = o.neck; p.hip = o.hip;
  p.e1 = ik(o.neck, o.h1, UA, FA, o.eb1 || 'D'); p.h1 = o.h1;
  if (o.h2) { p.e2 = ik(o.neck, o.h2, UA, FA, o.eb2 || o.eb1 || 'D'); p.h2 = o.h2; }
  p.k1 = ik(o.hip, o.f1, TH, SH, o.kb1 || 'R'); p.f1 = o.f1;
  if (o.f2) { p.k2 = ik(o.hip, o.f2, TH, SH, o.kb2 || o.kb1 || 'R'); p.f2 = o.f2; }
  const tl = len(sub(o.neck, o.hip));
  if (Math.abs(tl - 43) > 6) console.error(`  torso ${r1(tl)} en`, JSON.stringify(o.neck));
  const out = {};
  for (const k of ['head', 'neck', 'hip', 'e1', 'h1', 'e2', 'h2', 'k1', 'f1', 'k2', 'f2']) if (p[k]) out[k] = [r1(p[k][0]), r1(p[k][1])];
  return out;
}

const F = {};
// ---------- Empuje ----------
F.fondos_pecho = {
  label: 'En paralelas con el torso inclinado hacia delante; baja hasta que el hombro quede a la altura del codo',
  face: 1, props: [{ t: 'floor' }, { t: 'rail', x1: 72, x2: 150, y: 60 }],
  poses: [
    pose({ h1: [116, 60], neck: [116, 17], hip: [103, 58], f1: [80, 94], kb1: 'DR', eb1: 'L' }),
    pose({ h1: [116, 60], neck: [128, 44], hip: [105, 81], f1: [82, 108], kb1: 'DR', eb1: 'UL' }),
  ],
};
F.flexiones_arquero = {
  label: 'Manos muy abiertas; baja hacia una mano mientras el otro brazo queda casi estirado',
  face: 1, props: [{ t: 'floor' }, { t: 'mat', x1: 30, x2: 186 }],
  poses: [
    pose({ h1: [140, 117], h2: [166, 117], neck: [140, 78], hip: [102, 98], f1: [60, 116], eb1: 'UL', eb2: 'UR', kb1: 'U' }),
    pose({ h1: [140, 117], h2: [166, 117], neck: [136, 99], hip: [96, 107], f1: [60, 116], eb1: 'UL', eb2: 'UR', kb1: 'U' }),
  ],
};
F.pica_elevada = {
  label: 'Pies sobre un banco y cadera arriba; baja la cabeza hacia el suelo delante de las manos',
  face: 1, props: [{ t: 'floor' }, { t: 'bench', x: 40, y: 78, w: 40 }],
  poses: [
    pose({ h1: [130, 117], neck: [124, 77], hip: [100, 41], f1: [68, 74], kb1: 'U', eb1: 'L' }),
    pose({ h1: [130, 117], neck: [126, 99], hip: [104, 62], f1: [68, 74], kb1: 'U', eb1: 'L' }),
  ],
};
F.pino_pared = {
  label: 'Cabeza abajo con los pies apoyados en la pared; baja la cabeza hacia el suelo y vuelve a subir',
  face: -1, props: [{ t: 'floor' }, { t: 'wall', x: 154, side: 'r' }],
  poses: [
    pose({ h1: [136, 117], neck: [138, 75], hip: [142, 32], f1: [148, -11], kb1: 'L', eb1: 'L' }),
    pose({ h1: [136, 117], neck: [140, 96], hip: [143, 53], f1: [148, 10], kb1: 'L', eb1: 'L' }),
  ],
};
F.pica_banco = {
  label: 'Manos sobre un banco y cadera arriba; baja la cabeza hacia el borde del banco',
  face: 1, props: [{ t: 'floor' }, { t: 'bench', x: 118, y: 96, w: 44 }],
  poses: [
    pose({ h1: [134, 94], neck: [126, 70], hip: [94, 44], f1: [64, 116], kb1: 'R', eb1: 'L' }),
    pose({ h1: [134, 94], neck: [128, 84], hip: [97, 52], f1: [64, 116], kb1: 'R', eb1: 'L' }),
  ],
};
// ---------- Tirón ----------
F.remo_australiano_pies = {
  label: 'Debajo de una barra baja con los pies en un banco; tira hasta tocar la barra con el pecho',
  face: 1, props: [{ t: 'floor' }, { t: 'bar', x: 74, y: 62 }, { t: 'bench', x: 150, y: 96, w: 40 }],
  poses: [
    pose({ h1: [74, 62], neck: [76, 105], hip: [119, 100], f1: [166, 93], kb1: 'U', eb1: 'D' }),
    pose({ h1: [74, 62], neck: [80, 73], hip: [121, 84], f1: [166, 93], kb1: 'U', eb1: 'D' }),
  ],
};
F.remo_australiano_abierto = {
  label: 'Debajo de una barra baja, codos abiertos; tira la barra hacia la parte alta del pecho',
  face: 1, props: [{ t: 'floor' }, { t: 'bar', x: 80, y: 56 }],
  poses: [
    pose({ h1: [80, 56], neck: [80, 99], hip: [122, 107], f1: [166, 116], kb1: 'U', eb1: 'D' }),
    pose({ h1: [80, 56], neck: [84, 66], hip: [120, 88], f1: [166, 116], kb1: 'U', eb1: 'D' }),
  ],
};
F.curl_barra_baja = {
  label: 'Agarre con las palmas hacia ti; dobla solo los codos y acerca la frente a la barra',
  face: 1, props: [{ t: 'floor' }, { t: 'bar', x: 100, y: 50 }],
  poses: [
    pose({ h1: [100, 50], neck: [86, 90], hip: [125, 106], f1: [166, 116], kb1: 'U', eb1: 'D' }),
    pose({ h1: [100, 50], neck: [97, 72], hip: [134, 94], f1: [166, 116], kb1: 'U', eb1: 'UR' }),
  ],
};
F.ext_triceps_barra_baja = {
  label: 'Manos en una barra baja y cuerpo recto; dobla los codos llevando la cabeza bajo la barra',
  face: 1, props: [{ t: 'floor' }, { t: 'bar', x: 140, y: 58 }],
  poses: [
    pose({ h1: [140, 58], neck: [110, 86], hip: [70, 102], f1: [30, 116], kb1: 'D', eb1: 'D' }),
    pose({ h1: [140, 58], neck: [128, 92], hip: [88, 106], f1: [30, 116], kb1: 'D', eb1: 'D' }),
  ],
};
F.dominadas_escapulares = {
  label: 'Colgado con los brazos estirados; baja los hombros y junta las escápulas sin doblar los codos',
  face: 1, seg: 1.4, props: [{ t: 'floor' }, { t: 'bar', x: 104, y: -16, post: false }],
  poses: [
    pose({ h1: [104, -16], neck: [102, 28], hip: [100, 71], f1: [84, 102], kb1: 'R', eb1: 'S' }),
    pose({ h1: [104, -16], neck: [102, 21], hip: [100, 64], f1: [84, 95], kb1: 'R', eb1: 'S' }),
  ],
};
F.dominadas_explosivas = {
  label: 'Desde colgado, tira con fuerza y rapidez hasta llevar el pecho a la barra',
  face: 1, seg: 0.8, props: [{ t: 'floor' }, { t: 'bar', x: 104, y: -16, post: false }],
  poses: [
    pose({ h1: [104, -16], neck: [102, 28], hip: [100, 71], f1: [84, 102], kb1: 'R', eb1: 'S' }),
    pose({ h1: [104, -16], neck: [100, -6], hip: [98, 37], f1: [84, 68], kb1: 'R', eb1: 'R' }),
    pose({ h1: [104, -16], neck: [101, 4], hip: [99, 47], f1: [84, 78], kb1: 'R', eb1: 'R' }),
  ],
};
F.dominadas_ancho = {
  label: 'Manos más abiertas que los hombros; sube hasta pasar la barbilla por encima de la barra',
  face: 0, props: [{ t: 'floor' }, { t: 'rail', x1: 50, x2: 150, y: -16 }],
  poses: [
    pose({ h1: [70, -16], h2: [130, -16], neck: [100, 24], hip: [100, 67], f1: [96, 109], f2: [104, 109], eb1: 'L', eb2: 'R', kb1: 'S', kb2: 'S' }),
    pose({ h1: [70, -16], h2: [130, -16], neck: [100, -4], hip: [100, 39], f1: [96, 81], f2: [104, 81], eb1: 'DL', eb2: 'DR', kb1: 'S', kb2: 'S' }),
  ],
};
F.dominadas_arquero = {
  label: 'Manos muy abiertas; sube hacia una mano con el otro brazo casi estirado, alternando',
  face: 0, props: [{ t: 'floor' }, { t: 'rail', x1: 50, x2: 150, y: -16 }],
  poses: [
    pose({ h1: [70, -16], h2: [130, -16], neck: [100, 24], hip: [100, 67], f1: [96, 109], f2: [104, 109], eb1: 'L', eb2: 'R', kb1: 'S', kb2: 'S' }),
    pose({ h1: [70, -16], h2: [130, -16], neck: [82, -2], hip: [86, 41], f1: [84, 83], f2: [92, 83], eb1: 'DL', eb2: 'S', kb1: 'S', kb2: 'S' }),
    pose({ h1: [70, -16], h2: [130, -16], neck: [100, 24], hip: [100, 67], f1: [96, 109], f2: [104, 109], eb1: 'L', eb2: 'R', kb1: 'S', kb2: 'S' }),
    pose({ h1: [70, -16], h2: [130, -16], neck: [118, -2], hip: [114, 41], f1: [108, 83], f2: [116, 83], eb1: 'S', eb2: 'DR', kb1: 'S', kb2: 'S' }),
  ],
};
F.colgarse = {
  label: 'Cuélgate con los brazos estirados y el cuerpo quieto; respira y aguanta',
  face: 0, seg: 1.8, props: [{ t: 'floor' }, { t: 'rail', x1: 60, x2: 140, y: -18 }],
  poses: [
    pose({ h1: [86, -18], h2: [114, -18], neck: [100, 24], hip: [100, 67], f1: [96, 109], f2: [104, 109], eb1: 'S', eb2: 'S', kb1: 'S', kb2: 'S' }),
    pose({ h1: [86, -18], h2: [114, -18], neck: [100, 25], hip: [100.5, 68], f1: [97, 110], f2: [105, 110], eb1: 'S', eb2: 'S', kb1: 'S', kb2: 'S' }),
  ],
};
// ---------- Piernas ----------
F.pistol_caja = {
  label: 'Sobre una pierna, la otra estirada al frente; baja despacio hasta sentarte en la caja y sube',
  face: 1, props: [{ t: 'floor' }, { t: 'bench', x: 56, y: 90, w: 32 }],
  poses: [
    pose({ hip: [100, 72], neck: [101, 29], h1: [138, 40], f1: [100, 116], f2: [138, 98], kb1: 'R', kb2: 'U', eb1: 'D' }),
    pose({ hip: [80, 86], neck: [106, 52], h1: [146, 54], f1: [100, 116], f2: [124, 96], kb1: 'R', kb2: 'S', eb1: 'D' }),
  ],
};
F.pistol = {
  label: 'Sobre una pierna, la otra estirada al frente; baja todo lo que puedas con el talón apoyado',
  face: 1, props: [{ t: 'floor' }],
  poses: [
    pose({ hip: [100, 72], neck: [101, 29], h1: [138, 40], f1: [100, 116], f2: [138, 98], kb1: 'R', kb2: 'U', eb1: 'D' }),
    pose({ hip: [86, 100], neck: [112, 66], h1: [150, 66], f1: [100, 116], f2: [130, 104], kb1: 'R', kb2: 'S', eb1: 'D' }),
  ],
};
F.sentadilla_patinador = {
  label: 'Sobre una pierna, baja llevando la rodilla de atrás hacia el suelo, con el torso inclinado',
  face: 1, props: [{ t: 'floor' }, { t: 'mat', x1: 40, x2: 150 }],
  poses: [
    pose({ hip: [100, 72], neck: [102, 29], h1: [124, 44], f1: [100, 116], f2: [80, 98], kb1: 'R', kb2: 'D', eb1: 'D' }),
    pose({ hip: [88, 94], neck: [114, 59], h1: [148, 62], f1: [100, 116], f2: [62, 110], kb1: 'R', kb2: 'D', eb1: 'D' }),
  ],
};
F.bulgara_corporal = {
  label: 'Pie de atrás sobre un banco; baja en vertical hasta que la rodilla de atrás casi toque el suelo',
  face: 1, props: [{ t: 'floor' }, { t: 'bench', x: 24, y: 88, w: 40 }],
  poses: [
    pose({ hip: [92, 70], neck: [94, 27], h1: [97, 70], f1: [114, 116], f2: [54, 86], kb1: 'R', kb2: 'D', eb1: 'R' }),
    pose({ hip: [88, 92], neck: [92, 49], h1: [95, 92], f1: [114, 116], f2: [54, 86], kb1: 'R', kb2: 'D', eb1: 'R' }),
  ],
};
F.hip_thrust_una_banco = {
  label: 'Espalda alta en el banco y una pierna estirada; sube la cadera con el talón que queda apoyado',
  face: 1, props: [{ t: 'floor' }, { t: 'bench', x: 28, y: 84, w: 40 }],
  poses: [
    pose({ neck: [64, 82], hip: [96, 108], h1: [74, 104], f1: [126, 116], f2: [138, 86], kb1: 'U', kb2: 'S', eb1: 'D' }),
    pose({ neck: [64, 80], hip: [104, 80], h1: [74, 98], f1: [126, 116], f2: [146, 72], kb1: 'U', kb2: 'S', eb1: 'D' }),
  ],
};
F.nordico_asistido = {
  label: 'De rodillas con los talones sujetos; inclínate despacio hacia delante y frena con las manos',
  face: 1, seg: 1.5, props: [{ t: 'floor' }, { t: 'mat', x1: 54, x2: 180 }, { t: 'bar', x: 70, y: 108, r: 5, post: false }],
  poses: [
    pose({ hip: [92, 94], neck: [93, 51], h1: [108, 62], f1: [71, 116], kb1: 'D', eb1: 'D' }),
    pose({ hip: [105, 97], neck: [130, 62], h1: [146, 74], f1: [71, 116], kb1: 'D', eb1: 'D' }),
    pose({ hip: [113, 106], neck: [152, 88], h1: [162, 117], f1: [71, 116], kb1: 'D', eb1: 'U' }),
  ],
};
// ---------- Hombros, brazos y abdomen ----------
F.fondos_negativos = {
  label: 'Empieza arriba en las paralelas y baja muy despacio, en 3 a 5 segundos',
  face: 1, seg: 1.3, props: [{ t: 'floor' }, { t: 'rail', x1: 72, x2: 140, y: 64 }],
  poses: [
    pose({ h1: [104, 64], neck: [104, 21], hip: [102, 64], f1: [84, 96], kb1: 'DR', eb1: 'L' }),
    pose({ h1: [104, 64], neck: [107, 33], hip: [103, 76], f1: [85, 106], kb1: 'DR', eb1: 'L' }),
    pose({ h1: [104, 64], neck: [110, 46], hip: [104, 88], f1: [86, 112], kb1: 'DR', eb1: 'L' }),
  ],
};
F.rodillas_paralelas = {
  label: 'Apoyado en las paralelas con los brazos estirados; sube las rodillas al pecho sin balancearte',
  face: 1, props: [{ t: 'floor' }, { t: 'rail', x1: 72, x2: 140, y: 64 }],
  poses: [
    pose({ h1: [102, 64], neck: [102, 21], hip: [100, 64], f1: [100, 106], kb1: 'R', eb1: 'S' }),
    pose({ h1: [102, 64], neck: [100, 21], hip: [100, 64], f1: [114, 84], kb1: 'UR', eb1: 'S' }),
  ],
};
F.l_sit = {
  label: 'Brazos estirados en las paralelas; sube las piernas rectas al frente y aguanta',
  face: 1, seg: 1.5, props: [{ t: 'floor' }, { t: 'rail', x1: 72, x2: 140, y: 64 }],
  poses: [
    pose({ h1: [102, 64], neck: [102, 21], hip: [100, 64], f1: [100, 106], kb1: 'S', eb1: 'S' }),
    pose({ h1: [102, 64], neck: [100, 21], hip: [100, 64], f1: [144, 66], kb1: 'S', eb1: 'S' }),
    pose({ h1: [102, 64], neck: [100, 21], hip: [100, 64], f1: [144, 66], kb1: 'S', eb1: 'S' }),
  ],
};
F.hollow = {
  label: 'Boca arriba, lumbar pegada al suelo; despega hombros y piernas con los brazos estirados atrás',
  face: 1, seg: 1.5, props: [{ t: 'floor' }, { t: 'mat', x1: 8, x2: 186 }],
  poses: [
    pose({ hip: [100, 113], neck: [58, 113], h1: [14, 114], f1: [144, 114], kb1: 'S', eb1: 'S' }),
    pose({ hip: [100, 113], neck: [60, 104], h1: [18, 92], f1: [142, 98], kb1: 'S', eb1: 'S' }),
    pose({ hip: [100, 113], neck: [60, 104], h1: [18, 92], f1: [142, 98], kb1: 'S', eb1: 'S' }),
  ],
};
F.limpiaparabrisas = {
  label: 'Colgado con las piernas arriba y juntas; llévalas de un lado al otro controlando el giro',
  face: 0, seg: 1.2, props: [{ t: 'floor' }, { t: 'rail', x1: 60, x2: 140, y: -18 }],
  poses: [
    pose({ h1: [84, -18], h2: [116, -18], neck: [100, 24], hip: [100, 67], f1: [97, 80], f2: [103, 80], eb1: 'S', eb2: 'S', kb1: 'S', kb2: 'S' }),
    pose({ h1: [84, -18], h2: [116, -18], neck: [100, 24], hip: [100, 67], f1: [58, 58], f2: [60, 64], eb1: 'S', eb2: 'S', kb1: 'S', kb2: 'S' }),
    pose({ h1: [84, -18], h2: [116, -18], neck: [100, 24], hip: [100, 67], f1: [97, 80], f2: [103, 80], eb1: 'S', eb2: 'S', kb1: 'S', kb2: 'S' }),
    pose({ h1: [84, -18], h2: [116, -18], neck: [100, 24], hip: [100, 67], f1: [140, 64], f2: [142, 58], eb1: 'S', eb2: 'S', kb1: 'S', kb2: 'S' }),
  ],
};

const j = (v) => JSON.stringify(v).replace(/"(\w+)":/g, '$1: ').replace(/,(?=\w+: )/g, ', ').replace(/'/g, "\\'").replace(/"/g, "'");
let s = '    // ---------- Calistenia (barra, paralelas y banco) ----------\n';
for (const [id, f] of Object.entries(F)) {
  s += `    ${id}: {\n      label: '${f.label}',\n      face: ${f.face},${f.seg ? ` seg: ${f.seg},` : ''} props: ${j(f.props)},\n      poses: [\n`;
  for (const p of f.poses) s += `        ${j(p)},\n`;
  s += '      ],\n    },\n';
}
process.stdout.write(s);
