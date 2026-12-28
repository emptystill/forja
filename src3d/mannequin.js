// Maniquí 3D por piezas rígidas: cada parte del cuerpo es una pieza modelada (no hay piel que se estire),
// así nada se deforma ni se retuerce. Brazos, piernas y tronco son piezas de revolución con forma de músculo:
// son simétricas alrededor de su eje, por eso su giro no se nota. Las uniones quedan tapadas con esferas.
// Usa las mismas articulaciones que la pose 2D (js/figures.js): todo toca donde debe (barra, suelo…).
import {
  Mesh, MeshStandardMaterial, LatheGeometry, SphereGeometry, CylinderGeometry, BoxGeometry, Group,
  Vector2, Vector3, Quaternion, Matrix4, DoubleSide,
} from 'three';

const COLORS = { skin: '#dfa883', shirt: '#4f7cff', shorts: '#232a36', shoe: '#f1f3f6', sole: '#8b95a3', hair: '#2b1d14', eye: '#151515', white: '#f4f1ec', lip: '#b06a5f', lace: '#c9d1dc' };
const mats = {};
const M = (c, r = 0.6, side) => (mats[c + r + (side || '')] ||= new MeshStandardMaterial({ color: COLORS[c] || c, roughness: r, ...(side ? { side } : {}) }));
const Y = new Vector3(0, 1, 0);

function add(parent, geo, mat, shadow = true) {
  const m = new Mesh(geo, mat);
  m.castShadow = shadow; m.receiveShadow = true;
  parent.add(m);
  return m;
}
// Pieza de revolución a lo largo de Y en [0,1]; el radio va en unidades del lienzo (u) y no se estira con el largo
function lathe(profile, u, seg = 28) {
  return new LatheGeometry(profile.map(([t, r]) => new Vector2(r * u, t)), seg);
}
const sphere = (r, u, w = 24, h = 16) => new SphereGeometry(r * u, w, h);

// Coloca una pieza de revolución de a hacia b (estira solo el largo)
function placeSeg(m, a, b) {
  const d = new Vector3().subVectors(b, a);
  const L = d.length() || 1e-4;
  m.position.copy(a);
  m.quaternion.setFromUnitVectors(Y, d.divideScalar(L));
  m.scale.set(1, L, 1);
}
// Orienta una pieza con sus ejes locales X, Y, Z hacia los vectores dados
function setBasis(m, x, y, z) { m.quaternion.setFromRotationMatrix(new Matrix4().makeBasis(x, y, z)); }

// Perfiles (t a lo largo del segmento, radio en unidades del lienzo)
const PROFILE = {
  upperArm: [[0, 4.1], [0.12, 4.3], [0.32, 4.0], [0.6, 3.5], [0.85, 3.05], [1, 2.9]],
  sleeve: [[-0.02, 4.45], [0.1, 4.6], [0.3, 4.5], [0.42, 4.35], [0.43, 3.9]],
  forearm: [[0, 2.9], [0.12, 3.25], [0.3, 3.15], [0.65, 2.6], [1, 2.15]],
  thigh: [[0, 5.9], [0.15, 6.0], [0.45, 5.5], [0.8, 4.4], [1, 3.9]],
  shorts: [[-0.04, 6.1], [0.1, 6.35], [0.4, 6.1], [0.52, 5.95], [0.53, 5.3]],
  shin: [[0, 3.7], [0.12, 4.1], [0.3, 4.05], [0.6, 3.1], [0.9, 2.45], [1, 2.4]],
  // Tronco: de la cadera (0) a la línea de hombros (1). Ancho; la profundidad se reduce con la escala
  torso: [[0.16, 0], [0.16, 7.6], [0.24, 7.4], [0.4, 7.5], [0.58, 8.6], [0.75, 9.6], [0.9, 9.8], [1.0, 9.0], [1.06, 6.5], [1.09, 3.2], [1.095, 0]],
  pelvis: [[-0.06, 0], [-0.05, 5.5], [0.0, 7.7], [0.1, 8.0], [0.2, 7.7], [0.23, 0]],
};

export function buildPerson(scene, face, opts = {}) {
  const u = opts.U;
  const P = { u, front: face === 0, face, curl: !!opts.curl };
  P.torso = add(scene, lathe(PROFILE.torso, u, 36), M('shirt'));
  P.pelvis = add(scene, lathe(PROFILE.pelvis, u, 36), M('shorts'));
  P.neck = add(scene, lathe([[0, 3.9], [0.5, 3.5], [1, 3.4]], u, 20), M('skin'));
  // Cabeza: cráneo algo alargado + mandíbula, pelo, cara y orejas, todo en un grupo que se orienta junto
  const head = new Group(); scene.add(head); P.head = head;
  const skull = add(head, sphere(1, 1, 32, 24), M('skin')); skull.scale.set(6.2 * u, 7.2 * u, 6.9 * u);
  const jaw = add(head, sphere(1, 1, 28, 20), M('skin')); jaw.scale.set(4.9 * u, 4.2 * u, 5.4 * u); jaw.position.set(0, -2.6 * u, 0.9 * u);
  const hair = add(head, new SphereGeometry(1, 32, 20, 0, Math.PI * 2, 0, Math.PI * 0.56), M('hair', 0.9));
  hair.scale.set(6.55 * u, 7.5 * u, 7.25 * u); hair.rotation.x = -0.78; hair.position.set(0, 0.55 * u, -0.7 * u);
  for (const s of [-1, 1]) {
    const ew = add(head, sphere(1, 1, 16, 12), M('white', 0.4), false); ew.scale.set(1.05 * u, 0.8 * u, 0.5 * u); ew.position.set(s * 2.25 * u, 0.4 * u, 6.35 * u);
    const ep = add(head, sphere(1, 1, 14, 10), M('eye', 0.3), false); ep.scale.set(0.58 * u, 0.62 * u, 0.35 * u); ep.position.set(s * 2.25 * u, 0.35 * u, 6.72 * u);
    const br = add(head, sphere(1, 1, 14, 8), M('hair', 0.9), false); br.scale.set(1.3 * u, 0.32 * u, 0.45 * u); br.position.set(s * 2.3 * u, 1.75 * u, 6.35 * u); br.rotation.z = -s * 0.08;
    const ear = add(head, sphere(1, 1, 14, 10), M('skin')); ear.scale.set(0.8 * u, 1.75 * u, 1.25 * u); ear.position.set(s * 6.1 * u, -0.2 * u, 0.2 * u);
  }
  const nose = add(head, sphere(1, 1, 14, 10), M('skin'), false); nose.scale.set(0.85 * u, 1.35 * u, 0.95 * u); nose.position.set(0, -0.9 * u, 6.9 * u); nose.rotation.x = 0.25;
  const lip = add(head, sphere(1, 1, 14, 8), M('lip', 0.6), false); lip.scale.set(1.45 * u, 0.32 * u, 0.4 * u); lip.position.set(0, -3.4 * u, 6.0 * u);

  for (const s of ['1', '2']) {
    P['sh' + s] = add(scene, sphere(4.3, u), M('shirt'));
    P['ua' + s] = add(scene, lathe(PROFILE.upperArm, u), M('skin'));
    P['sl' + s] = add(scene, lathe(PROFILE.sleeve, u), M('shirt', 0.6, DoubleSide));
    P['el' + s] = add(scene, sphere(2.95, u), M('skin'));
    P['fa' + s] = add(scene, lathe(PROFILE.forearm, u), M('skin'));
    P['wr' + s] = add(scene, sphere(2.15, u), M('skin'));
    // Mano: palma con dedos juntos y pulgar (abierta) o puño (agarrando)
    const hand = new Group(); scene.add(hand); P['hand' + s] = hand;
    if (P.curl) {
      const fist = add(hand, new BoxGeometry(1, 1, 1), M('skin')); fist.scale.set(3.3 * u, 3.4 * u, 2.6 * u); fist.position.y = 2.0 * u;
      const fr = add(hand, sphere(1, 1, 16, 12), M('skin')); fr.scale.set(1.75 * u, 1.9 * u, 1.45 * u); fr.position.y = 2.2 * u;
      const th = add(hand, sphere(1, 1, 12, 10), M('skin')); th.scale.set(0.9 * u, 1.5 * u, 0.9 * u); th.position.set(-1.6 * u, 1.9 * u, 0.8 * u);
    } else {
      const palm = add(hand, sphere(1, 1, 20, 14), M('skin')); palm.scale.set(2.05 * u, 2.4 * u, 0.95 * u); palm.position.y = 2.1 * u;
      const fing = add(hand, sphere(1, 1, 20, 14), M('skin')); fing.scale.set(1.85 * u, 2.3 * u, 0.7 * u); fing.position.set(0, 5.0 * u, 0.15 * u);
      const th = add(hand, sphere(1, 1, 12, 10), M('skin')); th.scale.set(0.75 * u, 1.7 * u, 0.7 * u); th.position.set(-2.1 * u, 2.9 * u, 0.4 * u); th.rotation.z = 0.5;
    }
    P['ha' + s] = { position: new Vector3() };
    P['hp' + s] = add(scene, sphere(5.0, u), M('shorts'));
    P['th' + s] = add(scene, lathe(PROFILE.thigh, u), M('skin'));
    P['so' + s] = add(scene, lathe(PROFILE.shorts, u), M('shorts', 0.6, DoubleSide));
    P['kn' + s] = add(scene, sphere(3.95, u), M('skin'));
    P['sn' + s] = add(scene, lathe(PROFILE.shin, u), M('skin'));
    P['an' + s] = add(scene, sphere(2.45, u), M('skin'));
    // Zapatilla: parte de arriba redondeada, suela y cordones
    const shoe = new Group(); scene.add(shoe); P['shoe' + s] = shoe;
    const up = add(shoe, sphere(1, 1, 24, 14), M('shoe', 0.5)); up.scale.set(5.0 * u, 2.9 * u, 2.35 * u); up.position.set(2.5 * u, 1.6 * u, 0);
    const heel = add(shoe, sphere(1, 1, 18, 12), M('shoe', 0.5)); heel.scale.set(2.5 * u, 3.0 * u, 2.25 * u); heel.position.set(-0.4 * u, 2.0 * u, 0);
    const sole = add(shoe, new BoxGeometry(1, 1, 1), M('sole', 0.8)); sole.scale.set(9.4 * u, 1.0 * u, 4.4 * u); sole.position.set(2.3 * u, 0.1 * u, 0);
    const lace = add(shoe, sphere(1, 1, 12, 8), M('lace', 0.6), false); lace.scale.set(2.2 * u, 0.5 * u, 1.1 * u); lace.position.set(3.0 * u, 4.0 * u, 0); lace.rotation.z = -0.35;
  }
  return P;
}

// Mueve las piezas a la pose 2D p
export function posePerson(P, p, to3, SHOULDER, HIP) {
  const u = P.u, front = P.front, face = front ? 1 : P.face;
  const neck = to3(p.neck), hip = to3(p.hip), head = to3(p.head);
  const spineDir = new Vector3().subVectors(hip, neck).normalize();
  const shoulderC = neck.clone().addScaledVector(spineDir, 3 * u);
  // Ejes del tronco: arriba (cadera→hombros), derecha (fuera del plano de perfil / −X de frente) y delante
  const up = shoulderC.clone().sub(hip).normalize();
  const right = front ? new Vector3(-1, 0, 0) : new Vector3(0, 0, face);
  right.addScaledVector(up, -right.dot(up)).normalize();
  const fwd = new Vector3().crossVectors(up, right);
  const side = (k, s, ref, c) => (!front ? new Vector3(0, 0, (s === '1' ? 1 : -1) * k * u) : new Vector3((ref[0] < c ? -1 : 1) * k * u, 0, 0));

  // Tronco y pelvis: ancho a lo largo de "derecha", más estrechos de delante a atrás
  const L = shoulderC.distanceTo(hip);
  for (const [m, depth] of [[P.torso, 0.66], [P.pelvis, 0.7]]) {
    setBasis(m, right.clone().negate(), up, fwd); // base de mano derecha (el tronco es simétrico)
    m.position.copy(hip);
    m.scale.set(1, L, depth);
  }
  // Cuello y cabeza (la cabeza mira hacia delante del tronco, inclinada según la pose)
  const hUp = head.clone().sub(neck).normalize();
  placeSeg(P.neck, neck.clone().addScaledVector(hUp, -1 * u), neck.clone().addScaledVector(hUp, 7 * u));
  const hRight = right.clone().addScaledVector(hUp, -right.dot(hUp)).normalize();
  const hFwd = new Vector3().crossVectors(hUp, hRight);
  // El grupo de la cabeza usa X = derecha… pero la cara está en +Z, así que +Z debe ser "delante"
  setBasis(P.head, hRight.clone().negate(), hUp, hFwd);
  P.head.position.copy(head).addScaledVector(hUp, -0.6 * u).addScaledVector(hFwd, -0.6 * u);

  for (const s of ['1', '2']) {
    // Brazo
    const o = side(SHOULDER, s, p['e' + s], p.neck[0]);
    const sh = shoulderC.clone().add(o);
    const el = to3(p['e' + s]).add(o), wr = to3(p['h' + s]).add(o.clone().multiplyScalar(0.9));
    P['sh' + s].position.copy(sh);
    placeSeg(P['ua' + s], sh, el);
    placeSeg(P['sl' + s], sh, el);
    P['el' + s].position.copy(el);
    placeSeg(P['fa' + s], el, wr);
    P['wr' + s].position.copy(wr);
    // Mano: sigue al antebrazo; el ancho de la mano va a lo largo de "derecha" (palmas hacia delante o abajo).
    // Apoyada en el suelo: plana y con los dedos hacia delante.
    const hand = P['hand' + s];
    const onFloor = p['h' + s][1] >= 112 && !P.curl;
    let hy = onFloor ? (front ? new Vector3(0, 0, 1) : new Vector3(face, 0, 0)) : wr.clone().sub(el).normalize();
    let hx = right.clone().addScaledVector(hy, -right.dot(hy));
    if (hx.lengthSq() < 1e-4) hx = fwd.clone().addScaledVector(hy, -fwd.dot(hy));
    hx.normalize();
    // El pulgar (−X local) va hacia el centro del cuerpo
    const toMid = shoulderC.clone().sub(sh);
    if (toMid.dot(hx) > 0) hx.negate();
    hx.negate();
    let hz = new Vector3().crossVectors(hx, hy).normalize();
    if (onFloor) { hz = new Vector3(0, 1, 0); hx = new Vector3().crossVectors(hy, hz).normalize(); }
    setBasis(hand, hx, hy, hz);
    // Agarrando: el puño se centra en el tubo (la pose marca la mano sobre la barra), así lo envuelve
    hand.position.copy(onFloor ? wr.clone().setY(Math.max(wr.y, 1.0 * u)) : wr).addScaledVector(hy, P.curl ? -2.2 * u : -0.6 * u);
    P['ha' + s].position.copy(wr);

    // Pierna
    const ol = side(HIP, s, p['f' + s], p.hip[0]);
    const hp = hip.clone().add(ol), kn = to3(p['k' + s]).add(ol), an = to3(p['f' + s]).add(ol);
    P['hp' + s].position.copy(hp);
    placeSeg(P['th' + s], hp, kn);
    placeSeg(P['so' + s], hp, kn);
    P['kn' + s].position.copy(kn);
    placeSeg(P['sn' + s], kn, an);
    P['an' + s].position.copy(an);
    // Zapatilla: hacia delante y apoyada si el pie está en el suelo; si no, perpendicular a la espinilla
    const shin = new Vector3().subVectors(an, kn).normalize();
    const lat = front ? new Vector3(ol.x > 0 ? 1 : -1, 0, 0) : new Vector3(0, 0, 1);
    let dir;
    const footFloor = p['f' + s][1] >= 104, prone = footFloor && Math.abs(shin.y) < 0.6;
    // Tumbado (flexiones, plancha): apoyado en la punta, con el talón hacia arriba
    if (prone) dir = new Vector3(0, -1, 0).addScaledVector(shin, 0.45);
    else if (footFloor) dir = front ? new Vector3(ol.x > 0 ? 0.25 : -0.25, 0, 1) : new Vector3(face, 0, 0);
    else {
      dir = front ? new Vector3(ol.x > 0 ? 0.25 : -0.25, -0.2, 1) : new Vector3(-shin.y, shin.x, 0).multiplyScalar(-face);
      if (!front && dir.length() < 0.5) dir = new Vector3(face, 0, 0);
      dir.addScaledVector(shin, 0.3);
    }
    dir.normalize();
    let sz = lat.clone().addScaledVector(dir, -lat.dot(dir)).normalize();
    const sy = new Vector3().crossVectors(sz, dir).normalize();
    if (footFloor && !prone && sy.y < 0) { sy.negate(); sz.negate(); }
    if (prone && sy.dot(shin) > 0) { sy.negate(); sz.negate(); } // la suela mira hacia los pies, no hacia la cabeza
    setBasis(P['shoe' + s], dir, sy, sz);
    P['shoe' + s].position.copy(an).addScaledVector(sy, -2.2 * u).addScaledVector(dir, -0.6 * u);
  }
}
