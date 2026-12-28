// Animaciones 3D de los ejercicios sin foto (Three.js).
// Usa las mismas poses que js/figures.js (lienzo 2D de 200×134, suelo en y=120) y las convierte a 3D:
// el plano de la pose es X/Y, la profundidad (Z) separa brazo/pierna cercanos y lejanos.
// Se empaqueta con esbuild en vendor/fig3d.js (ver README).
import {
  WebGLRenderer, Scene, PerspectiveCamera, HemisphereLight, DirectionalLight, Mesh, MeshStandardMaterial,
  CylinderGeometry, SphereGeometry, BoxGeometry, PlaneGeometry, Vector2, Vector3, PCFShadowMap,
  ACESFilmicToneMapping, SRGBColorSpace,
} from 'three';
import { buildPerson, posePerson } from './mannequin.js';

const U = 1 / 60; // 60 unidades del lienzo = 1 metro (persona de ~1,75 m)
const SHOULDER = 11, HIP = 5.5; // media anchura de hombros y cadera (unidades del lienzo)
const Y = new Vector3(0, 1, 0);

const mat = {};
const M = (c, r = 0.62, m = 0) => (mat[c + r] ||= new MeshStandardMaterial({ color: c, roughness: r, metalness: m }));

const to3 = (p, z = 0) => new Vector3((p[0] - 100) * U, (120 - p[1]) * U, z * U);

// ---------- Piezas ----------
function mesh(geo, material, parent, shadow = true) {
  const m = new Mesh(geo, material);
  m.castShadow = shadow; m.receiveShadow = shadow;
  parent.add(m);
  return m;
}
// Cilindro (cónico) de a hacia b. Geometría de altura 1 que se estira.
function seg(parent, ra, rb, material) {
  const m = mesh(new CylinderGeometry(rb * U, ra * U, 1, 20), material, parent);
  m.userData.place = (a, b) => {
    const d = new Vector3().subVectors(b, a);
    const L = d.length() || 1e-4;
    m.position.copy(a).addScaledVector(d, 0.5);
    m.quaternion.setFromUnitVectors(Y, d.divideScalar(L));
    m.scale.set(1, L, 1);
  };
  return m;
}
const ball = (parent, r, material) => mesh(new SphereGeometry(r * U, 24, 16), material, parent);

// ---------- Persona ----------
// Maniquí por piezas rígidas (ver mannequin.js): no se deforma ni se retuerce.

// ---------- Accesorios ----------
function buildProps(scene, fig) {
  const dyn = [];
  const floor = mesh(new PlaneGeometry(14, 14), M('#262c36', 0.95), scene);
  floor.rotation.x = -Math.PI / 2; floor.castShadow = false;
  for (const pr of fig.props) {
    if (pr.t === 'mat') {
      const w = (pr.x2 - pr.x1) * U;
      const m = mesh(new BoxGeometry(w, 0.012, 0.62), M('#2f6f5a', 0.9), scene);
      m.position.set(((pr.x1 + pr.x2) / 2 - 100) * U, 0.006, 0);
    } else if (pr.t === 'wall') {
      // Pared detrás de la persona; si está delante (a la derecha) es una columna angosta para no tapar la cámara
      const r = pr.side === 'r';
      const m = mesh(new BoxGeometry(0.1, r ? 2.3 : 3.2, r ? 0.6 : 3), M(r ? '#4a5262' : '#363d4a', 0.95), scene);
      m.position.set((pr.x - 100) * U + (r ? 0.12 : -0.12), r ? 1.15 : 1.6, 0);
    } else if (pr.t === 'door') {
      const x = (pr.x - 100) * U;
      const frame = mesh(new BoxGeometry(0.08, 2.15, 1.05), M('#4a5160'), scene); frame.position.set(x + 0.06, 1.075, 0);
      const panel = mesh(new BoxGeometry(0.05, 2.0, 0.86), M('#6b4f3b', 0.7), scene); panel.position.set(x + 0.02, 1.0, 0);
      const knob = ball(scene, 2.2, M('#d1d5db', 0.3, 0.8)); knob.position.copy(to3([pr.x, 66])).setX(x - 0.03);
    } else if (pr.t === 'chair') {
      const x0 = (pr.x - 100) * U, seatY = (120 - pr.y) * U, w = 40 * U;
      const seat = mesh(new BoxGeometry(w, 0.05, 0.46), M('#8a6548', 0.7), scene); seat.position.set(x0 + w / 2, seatY, 0);
      for (const [dx, dz] of [[0.03, 0.19], [w - 0.03, 0.19], [0.03, -0.19], [w - 0.03, -0.19]]) {
        const leg = mesh(new BoxGeometry(0.04, seatY, 0.04), M('#5e4433', 0.7), scene); leg.position.set(x0 + dx, seatY / 2, dz);
      }
      const back = mesh(new BoxGeometry(0.05, 0.5, 0.46), M('#7a5a43', 0.7), scene); back.position.set(x0 + w - 0.03, seatY + 0.27, 0);
    } else if (pr.t === 'bench') {
      const x0 = (pr.x - 100) * U, topY = (120 - pr.y) * U, w = pr.w * U;
      const top = mesh(new BoxGeometry(w, 0.08, 0.42), M('#8a6548', 0.7), scene); top.position.set(x0 + w / 2, topY - 0.04, 0);
      for (const [dx, dz] of [[0.04, 0.16], [w - 0.04, 0.16], [0.04, -0.16], [w - 0.04, -0.16]]) {
        const leg = mesh(new BoxGeometry(0.05, topY - 0.08, 0.05), M('#5e4433', 0.7), scene); leg.position.set(x0 + dx, (topY - 0.08) / 2, dz);
      }
    } else if (pr.t === 'rail') {
      // De perfil: dos paralelas a los lados de la persona. De frente: una barra fija delante de las manos.
      const x1 = (pr.x1 - 100) * U, x2 = (pr.x2 - 100) * U, y = (120 - pr.y) * U, len = x2 - x1;
      for (const z of fig.face === 0 ? [0] : [0.24, -0.24]) {
        const bar = mesh(new CylinderGeometry(0.02, 0.02, len + 0.1, 16), M('#cfd4dc', 0.35, 0.7), scene);
        bar.rotation.z = Math.PI / 2; bar.position.set((x1 + x2) / 2, y, z);
        for (const x of [x1, x2]) {
          const post = mesh(new CylinderGeometry(0.025, 0.025, y, 12), M('#4b5563', 0.6, 0.3), scene); post.position.set(x, y / 2, z);
        }
      }
    } else if (pr.t === 'bar') {
      // De perfil: barra que atraviesa la escena (de delante hacia atrás), con postes en los extremos.
      // En 3D los postes quedan a los lados y no tapan a la persona, así que van siempre.
      const x = (pr.x - 100) * U, y = (120 - pr.y) * U, r = (pr.r || 3) * U * 0.8;
      const bar = mesh(new CylinderGeometry(r, r, 1.1, 16), M('#cfd4dc', 0.35, 0.7), scene);
      bar.rotation.x = Math.PI / 2; bar.position.set(x, y, 0);
      {
        for (const z of [0.55, -0.55]) {
          const post = mesh(new CylinderGeometry(0.025, 0.025, y, 12), M('#4b5563', 0.6, 0.3), scene); post.position.set(x, y / 2, z);
        }
      }
    } else if (pr.t === 'towel') {
      const a = seg(scene, 1.8, 1.8, M('#f3f4f6', 0.95)), b = seg(scene, 1.8, 1.8, M('#f3f4f6', 0.95));
      const anchor = to3(pr.from).setX((174 - 100) * U - 0.02);
      dyn.push((P) => { a.userData.place(anchor, P.ha1.position); b.userData.place(anchor, P.ha2.position); });
    } else if (pr.t === 'bag') {
      const g = mesh(new BoxGeometry(0.2, 0.26, 0.3), M('#ef6b4a', 0.75), scene);
      const pocket = mesh(new BoxGeometry(0.03, 0.1, 0.2), M('#d85638', 0.75), g); pocket.position.set(0.11, -0.04, 0);
      dyn.push((P) => { g.position.copy(P.ha1.position).lerp(P.ha2.position, 0.5); g.position.y -= 0.1; g.position.x += 0.03; });
    } else if (pr.t === 'dumbbell') {
      const g = mesh(new CylinderGeometry(0.02, 0.02, 0.2, 12), M('#cfd4dc', 0.35, 0.7), scene);
      for (const y of [0.085, -0.085]) {
        const pl = mesh(new CylinderGeometry(0.065, 0.065, 0.06, 24), M('#e0533d', 0.55, 0.1), g); pl.position.y = y;
      }
      dyn.push((P) => { g.position.copy(P.ha1.position); g.position.z += 0.035; g.position.y -= 0.02; g.rotation.set(0, 0, Math.PI / 2); });
    }
  }
  return dyn;
}

// ---------- Escena y dibujo ----------
let renderer = null;
const rigs = {};

export function init() {
  try {
    renderer = new WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true, powerPreference: 'low-power' });
    renderer.setPixelRatio(1);
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = PCFShadowMap;
    renderer.toneMapping = ACESFilmicToneMapping;
    renderer.outputColorSpace = SRGBColorSpace;
    return true;
  } catch (e) {
    renderer = null;
    return false;
  }
}

function rig(id, F) {
  if (rigs[id]) return rigs[id];
  const fig = F.data(id);
  const scene = new Scene();
  scene.add(new HemisphereLight('#e6ecff', '#3a3f4a', 1.25));
  const sun = new DirectionalLight('#ffffff', 2.4);
  sun.position.set(1.6, 3.2, 2.6);
  sun.castShadow = true;
  sun.shadow.mapSize.set(1024, 1024);
  Object.assign(sun.shadow.camera, { left: -2.2, right: 2.2, top: 2.2, bottom: -2.2, near: 0.5, far: 9 });
  sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.02;
  scene.add(sun);
  const fill = new DirectionalLight('#9fb4ff', 0.6); fill.position.set(-2, 1.5, -1.5); scene.add(fill);
  // Puño cerrado si agarra algo (barra, paralelas, mancuerna, toalla, mochila)
  const curl = fig.props.some((pr) => ['bar', 'rail', 'dumbbell', 'towel', 'bag'].includes(pr.t));
  const P = buildPerson(scene, fig.face, { U, curl });
  const dyn = buildProps(scene, fig);
  // Encuadre a partir del encuadre 2D de la figura
  const [x0, y0, w, h] = F.viewBox(id).split(' ').map(Number);
  const target = new Vector3((x0 + w / 2 - 100) * U, (120 - (y0 + h / 2)) * U, 0);
  const camera = new PerspectiveCamera(32, 1.5, 0.05, 50);
  const dist = (h * U / 2) / Math.tan((32 / 2) * Math.PI / 180) * 1.22;
  sun.target.position.copy(target); scene.add(sun.target);
  // Con pared a la derecha la cámara se queda casi de perfil para que la pared no tape a la persona
  const wallR = fig.props.some((pr) => pr.t === 'wall' && pr.side === 'r');
  return (rigs[id] = { scene, P, dyn, camera, target, dist, wallR });
}

// Dibuja la figura `id` en el instante `time` sobre el lienzo 2D `canvas`
export function draw(id, time, canvas, F) {
  if (!renderer) return false;
  const r = rig(id, F);
  posePerson(r.P, F.poseAt(id, time), to3, SHOULDER, HIP);
  r.dyn.forEach((fn) => fn(r.P));
  // Cámara a 3/4 que se balancea suavemente para mostrar el volumen
  const az = r.wallR ? 0.1 + 0.1 * Math.sin(time * 0.45) : (r.P.front ? 0.32 : 0.55) + 0.22 * Math.sin(time * 0.45);
  const el = 0.2;
  r.camera.position.set(
    r.target.x + Math.sin(az) * Math.cos(el) * r.dist,
    r.target.y + Math.sin(el) * r.dist,
    r.target.z + Math.cos(az) * Math.cos(el) * r.dist,
  );
  r.camera.lookAt(r.target);
  const w = canvas.width, h = canvas.height;
  r.camera.aspect = w / h; r.camera.updateProjectionMatrix();
  const size = renderer.getSize(new Vector2());
  if (size.x !== w || size.y !== h) renderer.setSize(w, h, false);
  renderer.render(r.scene, r.camera);
  const ctx = canvas.getContext('2d');
  ctx.clearRect(0, 0, w, h);
  ctx.drawImage(renderer.domElement, 0, 0);
  return true;
}
