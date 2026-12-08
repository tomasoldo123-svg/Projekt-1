// Perica – 3D scene i overlay za vertikalni video.
// Sve je determinističko: window.renderAt(t) iscrta točno trenutak t (sekunde).
import * as THREE from '/node_modules/three/build/three.module.js';

const W = 1080, H = 1920;
const canvas = document.getElementById('c');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(1);
renderer.setSize(W, H, false);
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(38, W / H, 0.05, 100);

// ---------- pomoćne funkcije ----------
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const lerp = (a, b, k) => a + (b - a) * k;
const ease = k => k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2;
const easeOutBack = k => { const c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(k - 1, 3) + c1 * Math.pow(k - 1, 2); };
// deterministički "random"
const hash = n => { const x = Math.sin(n * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); };

function mat(color, o = {}) {
  return new THREE.MeshStandardMaterial({ color, flatShading: true, roughness: 0.85, metalness: 0, ...o });
}
function mesh(geo, material, x = 0, y = 0, z = 0, shadow = true) {
  const m = new THREE.Mesh(geo, material);
  m.position.set(x, y, z);
  m.castShadow = shadow; m.receiveShadow = true;
  return m;
}
const box = (w, h, d, c, o) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof c === 'object' ? c : mat(c, o));

function canvasTex(w, h, draw) {
  const cv = document.createElement('canvas'); cv.width = w; cv.height = h;
  draw(cv.getContext('2d'), w, h);
  const t = new THREE.CanvasTexture(cv); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4;
  return t;
}

// ---------- LIK ----------
function makeChar(o) {
  const g = new THREE.Group();
  const skin = mat(o.skin ?? '#e9b48f');
  const shirt = mat(o.shirt);
  const dark = mat('#1a1a1f');

  const body = mesh(new THREE.CylinderGeometry(0.5, 0.68, 1.3, 7), shirt, 0, 0.65, 0);
  g.add(body);
  if (o.apron) {
    const ap = mesh(new THREE.BoxGeometry(0.72, 0.95, 0.08), mat(o.apron), 0, 0.6, 0.52);
    ap.rotation.x = -0.12; g.add(ap);
    const strap1 = mesh(new THREE.BoxGeometry(0.06, 0.5, 0.05), mat(o.apron), -0.24, 1.15, 0.42); strap1.rotation.x = -0.35; g.add(strap1);
    const strap2 = strap1.clone(); strap2.position.x = 0.24; g.add(strap2);
  }
  if (o.collar) { const c = mesh(new THREE.CylinderGeometry(0.36, 0.44, 0.12, 7), mat(o.collar), 0, 1.3, 0); g.add(c); }

  // ruke
  const arms = [];
  for (const s of [-1, 1]) {
    const pivot = new THREE.Group(); pivot.position.set(s * 0.6, 1.2, 0);
    const arm = mesh(new THREE.CylinderGeometry(0.13, 0.11, 0.75, 6), shirt, 0, -0.37, 0);
    const hand = mesh(new THREE.IcosahedronGeometry(0.14, 0), skin, 0, -0.8, 0);
    pivot.add(arm, hand); pivot.rotation.z = s * 0.18;
    g.add(pivot); arms.push(pivot);
  }

  // glava
  const head = new THREE.Group(); head.position.set(0, 1.95, 0); g.add(head);
  const skull = mesh(new THREE.IcosahedronGeometry(0.62, 1), skin);
  skull.scale.set(1, 1.08, 0.95); head.add(skull);
  for (const s of [-1, 1]) head.add(mesh(new THREE.IcosahedronGeometry(0.13, 0), skin, s * 0.6, -0.02, 0));
  const nose = mesh(new THREE.ConeGeometry(0.07, 0.16, 4), mat(o.skinDark ?? '#d9946c'), 0, -0.05, 0.62);
  nose.rotation.x = Math.PI / 2; head.add(nose);
  // pjegice
  if (o.freckles) {
    const fm = mat('#c0704f');
    for (let i = 0; i < 10; i++) {
      const s = i < 5 ? -1 : 1, k = i % 5;
      const f = mesh(new THREE.CircleGeometry(0.018, 5), fm, s * (0.2 + hash(i) * 0.18), -0.08 - hash(i + 9) * 0.1, 0.565 - hash(i) * 0.05, false);
      f.lookAt(f.position.clone().multiplyScalar(2)); head.add(f);
    }
  }
  // oči
  const eyes = [], lids = [], pupils = [], brows = [];
  for (const s of [-1, 1]) {
    const e = new THREE.Group(); e.position.set(s * 0.22, 0.09, 0.5); head.add(e);
    const white = mesh(new THREE.SphereGeometry(0.14, 12, 10), new THREE.MeshStandardMaterial({ color: '#ffffff', roughness: 0.3 }), 0, 0, 0, false);
    white.scale.set(1, 1.15, 0.6);
    const pupil = mesh(new THREE.SphereGeometry(0.075, 10, 8), new THREE.MeshStandardMaterial({ color: '#111', roughness: 0.2 }), 0, 0, 0.07, false);
    pupil.scale.set(1, 1.15, 0.5);
    const shine = mesh(new THREE.SphereGeometry(0.022, 6, 6), new THREE.MeshBasicMaterial({ color: '#fff' }), 0.03, 0.04, 0.1, false);
    pupil.add(shine);
    const lid = mesh(new THREE.SphereGeometry(0.155, 12, 8, 0, Math.PI * 2, 0, Math.PI / 2), skin, 0, 0, 0, false);
    lid.scale.set(1.02, 1.17, 0.68); lid.rotation.x = -1.4;
    e.add(white, pupil, lid);
    const brow = mesh(new THREE.BoxGeometry(0.22, 0.05, 0.05), mat(o.hair), s * 0.22, 0.32, 0.52, false);
    head.add(brow);
    eyes.push(e); lids.push(lid); pupils.push(pupil); brows.push(brow);
  }
  // usta
  const mouth = new THREE.Group(); mouth.position.set(0, -0.3, 0.55); head.add(mouth);
  const mouthIn = mesh(new THREE.SphereGeometry(0.12, 10, 8), new THREE.MeshStandardMaterial({ color: '#3a0d12', roughness: 0.6 }), 0, 0, 0, false);
  const teeth = mesh(new THREE.BoxGeometry(0.17, 0.045, 0.06), new THREE.MeshStandardMaterial({ color: '#fff' }), 0, 0.045, 0.06, false);
  mouth.add(mouthIn, teeth);
  const smile = mesh(new THREE.TorusGeometry(0.11, 0.025, 6, 12, Math.PI), new THREE.MeshStandardMaterial({ color: '#3a0d12' }), 0, 0.03, 0.03, false);
  smile.rotation.z = Math.PI; mouth.add(smile);

  // kosa
  const hairM = mat(o.hair);
  if (o.hairStyle === 'bun') {
    const cap = mesh(new THREE.IcosahedronGeometry(0.66, 1), hairM, 0, 0.16, -0.06); cap.scale.set(1.02, 0.9, 1); head.add(cap);
    head.add(mesh(new THREE.IcosahedronGeometry(0.3, 0), hairM, 0, 0.78, -0.18));
    const fringe = mesh(new THREE.BoxGeometry(1.05, 0.2, 0.3), hairM, 0, 0.47, 0.38); fringe.rotation.x = 0.4; head.add(fringe);
  } else if (o.hairStyle === 'bald') {
    for (const s of [-1, 1]) { const t = mesh(new THREE.IcosahedronGeometry(0.24, 0), hairM, s * 0.52, 0.12, -0.12); t.scale.set(0.6, 1, 1.3); head.add(t); }
    const back = mesh(new THREE.IcosahedronGeometry(0.5, 1), hairM, 0, 0.05, -0.32); back.scale.set(1.1, 0.7, 0.6); head.add(back);
  } else {
    const base = mesh(new THREE.IcosahedronGeometry(0.64, 1), hairM, 0, 0.2, -0.08); base.scale.set(1.03, 0.85, 1); head.add(base);
    for (let i = 0; i < 9; i++) {
      const a = (i / 9) * Math.PI * 1.2 - Math.PI * 0.1;
      const sp = mesh(new THREE.ConeGeometry(0.16, 0.42, 4), hairM, Math.cos(a) * 0.38, 0.62 + hash(i) * 0.08, 0.15 - Math.sin(a) * 0.25);
      sp.rotation.set(-0.5 + hash(i + 3) * 0.4, 0, (Math.cos(a)) * -0.7); head.add(sp);
    }
    const fringe = mesh(new THREE.BoxGeometry(1.0, 0.18, 0.3), hairM, 0, 0.47, 0.4); fringe.rotation.x = 0.5; head.add(fringe);
  }
  if (o.cap) {
    const band = mesh(new THREE.CylinderGeometry(0.67, 0.67, 0.16, 9, 1, true), mat(o.cap, { side: THREE.DoubleSide }), 0, 0.42, 0); head.add(band);
    const visor = mesh(new THREE.CylinderGeometry(0.55, 0.55, 0.04, 9, 1, false, -Math.PI / 2, Math.PI), mat(o.cap), 0, 0.36, 0.45);
    visor.rotation.x = 0.12; head.add(visor);
  }

  if (o.glasses) {
    const gm = new THREE.MeshStandardMaterial({ color: '#08080a', roughness: 0.12, metalness: 0.7 });
    for (const s of [-1, 1]) {
      head.add(mesh(new THREE.BoxGeometry(0.38, 0.3, 0.05), gm, s * 0.22, 0.09, 0.66, false));
      head.add(mesh(new THREE.BoxGeometry(0.04, 0.04, 0.55), gm, s * 0.44, 0.18, 0.4, false));
    }
    head.add(mesh(new THREE.BoxGeometry(0.14, 0.05, 0.05), gm, 0, 0.17, 0.67, false));
  }
  if (o.chain) {
    const gold = new THREE.MeshStandardMaterial({ color: '#ffcc33', metalness: 0.9, roughness: 0.25 });
    const ch = mesh(new THREE.TorusGeometry(0.46, 0.04, 6, 18), gold, 0, 1.08, 0.12); ch.rotation.x = Math.PI / 2 + 0.55; g.add(ch);
    const pend = mesh(new THREE.CylinderGeometry(0.13, 0.13, 0.04, 10), gold, 0, 0.78, 0.55); pend.rotation.x = Math.PI / 2 - 0.2; g.add(pend);
  }
  if (o.mustache) {
    for (const s of [-1, 1]) { const m = mesh(new THREE.BoxGeometry(0.24, 0.08, 0.08), mat(o.mustache), s * 0.11, -0.19, 0.6, false); m.rotation.z = s * -0.25; head.add(m); }
  }
  if (o.tie) {
    g.add(mesh(new THREE.BoxGeometry(0.14, 0.6, 0.05), mat(o.tie), 0, 0.98, 0.55));
    g.add(mesh(new THREE.BoxGeometry(0.18, 0.12, 0.06), mat(o.tie), 0, 1.25, 0.5));
  }
  g.traverse(m => { if (m.isMesh) m.castShadow = true; });
  return { group: g, head, arms, eyes, lids, pupils, brows, mouth, mouthIn, teeth, smile, body, skinMat: skin, skinBase: skin.color.clone(), seed: hash(o.shirt.length + (o.seed || 0)) * 10 };
}

// Animacija lika: mood = bored | neutral | shock | happy | angry | smug
function animChar(c, t, mood, talking, gesture) {
  const s = c.seed;
  c.skinMat.color.copy(c.skinBase);
  if (mood === 'sick') c.skinMat.color.lerp(new THREE.Color('#8fcf5a'), 0.55);
  // disanje i lagano njihanje
  c.body.scale.y = 1 + Math.sin(t * 2.2 + s) * 0.015;
  c.head.position.y = 1.95 + Math.sin(t * 2.2 + s) * 0.01;
  let hx = Math.sin(t * 0.9 + s) * 0.05, hy = Math.sin(t * 0.6 + s) * 0.12, hz = Math.sin(t * 0.7 + s) * 0.04;
  if (talking) { hx += Math.sin(t * 9) * 0.04; hy += Math.sin(t * 4.3) * 0.06; }
  if (mood === 'bored') { hx += 0.12; hz += 0.08; }
  if (mood === 'shock') { hx -= 0.12; }
  c.head.rotation.set(hx, hy, hz);

  // oči
  let eyeS = 1, lid = -1.4, pupS = 1, browY = 0.32, browR = 0;
  if (mood === 'bored') { lid = -0.35; browY = 0.28; pupS = 0.95; }
  if (mood === 'smug') { lid = -0.6; browR = -0.15; }
  if (mood === 'shock') { eyeS = 1.3; pupS = 0.7; browY = 0.42; }
  if (mood === 'happy') { browY = 0.36; }
  if (mood === 'angry') { browY = 0.27; browR = 0.35; lid = -0.9; }
  if (mood === 'sick') { lid = -0.45; browY = 0.3; browR = -0.25; pupS = 0.9; hx += 0.15 + Math.sin(t * 2) * 0.06; hz += Math.sin(t * 1.6) * 0.1; c.head.rotation.set(hx, hy, hz); }
  // treptanje
  const bp = (t + s) % 3.4;
  if (bp < 0.13 && mood !== 'shock') lid = 0.2;
  c.eyes.forEach((e, i) => {
    e.scale.setScalar(eyeS);
    c.lids[i].rotation.x = lid;
    c.pupils[i].scale.set(pupS, pupS * 1.15, 0.5);
    c.pupils[i].position.x = Math.sin(t * 0.5 + s) * 0.015;
    c.brows[i].position.y = browY;
    c.brows[i].rotation.z = (i === 0 ? -1 : 1) * browR;
  });

  // usta
  let open = 0.15;
  if (talking) open = 0.25 + 0.75 * Math.abs(Math.sin(t * 15) * Math.sin(t * 6.3 + 1));
  if (mood === 'shock' && !talking) open = 1.1;
  const showSmile = (mood === 'happy' || mood === 'smug') && !talking;
  c.mouthIn.visible = !showSmile; c.teeth.visible = !showSmile && open > 0.3;
  c.smile.visible = showSmile;
  c.mouthIn.scale.set(mood === 'shock' ? 0.8 : 1.1, Math.max(0.12, open * 0.75), 0.5);
  if ((mood === 'bored' || mood === 'sick') && !talking) c.mouthIn.scale.set(0.9, 0.1, 0.5);

  // ruke
  const [l, r] = c.arms;
  let lz = -0.18, rz = 0.18, lx = 0, rx = 0;
  if (mood === 'shock') { lz = -2.3; rz = 2.3; lx = -0.3; rx = -0.3; }
  if (gesture === 'phone') { rx = -1.3; rz = 0.35; lx = -1.2; lz = -0.35; }
  if (gesture === 'type') { lx = -1.2 + Math.sin(t * 14) * 0.05; rx = -1.2 + Math.cos(t * 13) * 0.05; lz = -0.25; rz = 0.25; }
  if (gesture === 'wave') { rz = 2.4 + Math.sin(t * 8) * 0.3; }
  if (gesture === 'point') { rx = -1.5; rz = 0.1; }
  if (talking && !gesture && mood !== 'shock') { rx = -0.4 + Math.sin(t * 3) * 0.25; rz = 0.3; }
  l.rotation.set(lx, 0, lz); r.rotation.set(rx, 0, rz);
}

// ---------- SVJETLA ----------
const hemi = new THREE.HemisphereLight('#ffffff', '#443355', 1.4); scene.add(hemi);
const sun = new THREE.DirectionalLight('#fff3e0', 2.4);
sun.position.set(3, 7, 6); sun.castShadow = true;
sun.shadow.mapSize.set(1024, 1024);
Object.assign(sun.shadow.camera, { left: -6, right: 6, top: 6, bottom: -6, near: 1, far: 25 });
sun.shadow.bias = -0.0005; scene.add(sun);
const fill = new THREE.PointLight('#ffb070', 8, 12); fill.position.set(-2.5, 3, 2.5); scene.add(fill);

// ---------- SCENE ----------
const scenes = {};

function floorTex(a, b, n = 8) {
  const t = canvasTex(512, 512, (x, w, h) => {
    const s = w / n;
    for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) { x.fillStyle = (i + j) % 2 ? a : b; x.fillRect(i * s, j * s, s, s); }
  });
  t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(3, 3); return t;
}

// 1) KUHINJA fast food
{
  const g = new THREE.Group();
  g.add(mesh(new THREE.PlaneGeometry(20, 20).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ map: floorTex('#d8d2c8', '#b9b2a6'), roughness: 0.7 })));
  const wall = mesh(new THREE.BoxGeometry(20, 8, 0.3), mat('#8f2a22'), 0, 4, -2.6); g.add(wall);
  const tiles = mesh(new THREE.BoxGeometry(20, 1.6, 0.32), new THREE.MeshStandardMaterial({ map: floorTex('#f1ece4', '#e3ddd2', 16), roughness: 0.5 }), 0, 0.8, -2.58);
  g.add(tiles);
  // meni ploče
  const items = [['BURGER', '4,20'], ['POMFRIT', '2,10'], ['MENU XL', '7,90']];
  items.forEach(([n, p], i) => {
    const tx = canvasTex(512, 300, (x, w, h) => {
      x.fillStyle = '#16130f'; x.fillRect(0, 0, w, h);
      x.strokeStyle = '#ffb020'; x.lineWidth = 10; x.strokeRect(12, 12, w - 24, h - 24);
      x.fillStyle = '#fff'; x.font = '900 72px Inter'; x.textAlign = 'center'; x.fillText(n, w / 2, 130);
      x.fillStyle = '#ffb020'; x.font = '900 88px Inter'; x.fillText(p + ' €', w / 2, 240);
    });
    const p1 = new THREE.Mesh(new THREE.PlaneGeometry(1.5, 0.88), new THREE.MeshBasicMaterial({ map: tx }));
    p1.position.set(-1.8 + i * 1.8, 4.1, -2.42); g.add(p1);
  });
  // pult
  const steel = mat('#b9bec7', { metalness: 0.55, roughness: 0.35, flatShading: false });
  g.add(mesh(new THREE.BoxGeometry(5, 1.05, 1), steel, 0, 0.52, 1.1));
  g.add(mesh(new THREE.BoxGeometry(5.1, 0.06, 1.1), mat('#8e939c', { metalness: 0.6, roughness: 0.3 }), 0, 1.06, 1.1));
  // roštilj i pljeskavice
  g.add(mesh(new THREE.BoxGeometry(1.6, 0.05, 0.8), mat('#26262b', { roughness: 0.4 }), 0.2, 1.1, 1.1));
  for (let i = 0; i < 4; i++) {
    const p = mesh(new THREE.CylinderGeometry(0.15, 0.15, 0.06, 9), mat('#5a3220'), -0.35 + (i % 2) * 0.5 + 0.2, 1.15, 0.9 + Math.floor(i / 2) * 0.35);
    g.add(p);
  }
  // friteza
  const fr = new THREE.Group(); fr.position.set(-1.9, 0, 1.1);
  fr.add(mesh(new THREE.BoxGeometry(0.9, 1.2, 0.9), steel, 0, 0.6, 0));
  fr.add(mesh(new THREE.BoxGeometry(0.7, 0.03, 0.7), mat('#d9a520', { emissive: '#5a3a00' }), 0, 1.19, 0));
  const basket = mesh(new THREE.BoxGeometry(0.5, 0.25, 0.4), mat('#666', { metalness: 0.6, wireframe: true }), 0, 1.35, 0); fr.add(basket);
  g.add(fr);
  // lampe
  for (const x of [-1.6, 1.6]) {
    g.add(mesh(new THREE.CylinderGeometry(0.01, 0.01, 2), mat('#111'), x, 6, 0.5));
    g.add(mesh(new THREE.ConeGeometry(0.35, 0.35, 8, 1, true), mat('#222', { side: THREE.DoubleSide }), x, 5, 0.5));
    g.add(mesh(new THREE.SphereGeometry(0.12, 8, 6), new THREE.MeshBasicMaterial({ color: '#ffe2a0' }), x, 4.9, 0.5, false));
  }
  g.userData = { bg: '#2a0d0b', fog: ['#4a1712', 9, 22], fill: '#ffb070', hemi: 1.4 };
  scenes.kitchen = g;
}

// 2) SVLAČIONICA
const clockHands = [];
{
  const g = new THREE.Group();
  g.add(mesh(new THREE.PlaneGeometry(20, 20).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ map: floorTex('#a5493c', '#8e3d33', 10), roughness: 0.8 })));
  g.add(mesh(new THREE.BoxGeometry(20, 8, 0.3), mat('#47506b'), 0, 4, -2.1));
  for (let i = -4; i <= 4; i++) {
    const lk = new THREE.Group(); lk.position.set(i * 0.72, 0, -1.6);
    lk.add(mesh(new THREE.BoxGeometry(0.68, 2.6, 0.6), mat(i % 2 ? '#5f78a8' : '#5872a2'), 0, 1.3, 0));
    for (let v = 0; v < 4; v++) lk.add(mesh(new THREE.BoxGeometry(0.4, 0.03, 0.02), mat('#2c3650'), 0, 2.3 - v * 0.08, 0.31, false));
    lk.add(mesh(new THREE.BoxGeometry(0.05, 0.25, 0.05), mat('#cfd3da', { metalness: 0.6 }), 0.24, 1.3, 0.32));
    g.add(lk);
  }
  g.add(mesh(new THREE.BoxGeometry(3, 0.12, 0.6), mat('#b27b45'), 0, 0.55, 0.4));
  for (const x of [-1.3, 1.3]) g.add(mesh(new THREE.BoxGeometry(0.1, 0.55, 0.5), mat('#555'), x, 0.27, 0.4));
  // sat
  const clock = new THREE.Group(); clock.position.set(0, 3.55, -1.25);
  const face = mesh(new THREE.CylinderGeometry(0.42, 0.42, 0.08, 20), mat('#f5f5f0', { flatShading: false }), 0, 0, 0); face.rotation.x = Math.PI / 2;
  const rim = mesh(new THREE.TorusGeometry(0.43, 0.05, 6, 20), mat('#222'), 0, 0, 0.02);
  clock.add(face, rim);
  for (const [len, w] of [[0.32, 0.03], [0.22, 0.05]]) {
    const pv = new THREE.Group(); pv.position.z = 0.06;
    pv.add(mesh(new THREE.BoxGeometry(w, len, 0.02), mat('#111'), 0, len / 2, 0, false));
    clock.add(pv); clockHands.push(pv);
  }
  g.add(clock);
  g.userData = { bg: '#1a2033', fog: ['#262f4a', 8, 20], fill: '#9fb4ff', hemi: 1.3 };
  scenes.locker = g;
}

// 3) SOBA (noć, laptop)
const laptopScreen = { tex: null, mesh: null };
{
  const g = new THREE.Group();
  g.add(mesh(new THREE.PlaneGeometry(20, 20).rotateX(-Math.PI / 2), mat('#5a4a8a')));
  g.add(mesh(new THREE.BoxGeometry(20, 8, 0.3), mat('#3b2f8f'), 0, 4, -2.4));
  // prozor s gradom
  const city = canvasTex(512, 400, (x, w, h) => {
    const gr = x.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, '#0b1030'); gr.addColorStop(1, '#2a2160'); x.fillStyle = gr; x.fillRect(0, 0, w, h);
    for (let i = 0; i < 14; i++) {
      const bw = 30 + hash(i) * 50, bh = 120 + hash(i + 5) * 220, bx = i * 38 - 10;
      x.fillStyle = '#141433'; x.fillRect(bx, h - bh, bw, bh);
      for (let k = 0; k < 30; k++) if (hash(i * 31 + k) > 0.55) { x.fillStyle = '#ffd98a'; x.fillRect(bx + 6 + (k % 3) * 12, h - bh + 10 + Math.floor(k / 3) * 22, 7, 10); }
    }
  });
  const win = new THREE.Mesh(new THREE.PlaneGeometry(2.4, 1.9), new THREE.MeshBasicMaterial({ map: city }));
  win.position.set(1.9, 3.4, -2.24); g.add(win);
  g.add(mesh(new THREE.BoxGeometry(2.55, 0.1, 0.1), mat('#ddd'), 1.9, 2.42, -2.2));
  g.add(mesh(new THREE.BoxGeometry(0.08, 1.95, 0.1), mat('#ddd'), 1.9, 3.4, -2.2));
  // plakati
  [['#ff5a3c', -2.2, 3.6], ['#ffd23f', -1.1, 4.0]].forEach(([c, x, y], i) => {
    const p = canvasTex(256, 360, (k, w, h) => {
      k.fillStyle = c; k.fillRect(0, 0, w, h); k.fillStyle = '#111'; k.font = '900 64px Inter'; k.textAlign = 'center';
      k.fillText(i ? 'GO' : 'NO', w / 2, 150); k.fillText(i ? 'BIG' : 'LIMIT', w / 2, 230);
    });
    const pm = new THREE.Mesh(new THREE.PlaneGeometry(0.75, 1.05), new THREE.MeshBasicMaterial({ map: p }));
    pm.position.set(x, y, -2.23); pm.rotation.z = (i ? -1 : 1) * 0.05; g.add(pm);
  });
  // lampice
  const bulbM = new THREE.MeshBasicMaterial({ color: '#ffe9a8' });
  for (let i = 0; i <= 24; i++) {
    const k = i / 24, x = -4 + k * 8, y = 5.0 - Math.sin(k * Math.PI * 3) ** 2 * 0.35;
    g.add(mesh(new THREE.SphereGeometry(0.05, 6, 5), bulbM, x, y, -2.2, false));
  }
  // stol i laptop
  g.add(mesh(new THREE.BoxGeometry(3.2, 0.1, 1.2), mat('#f2f2f5'), 0, 1.15, 1.0));
  for (const x of [-1.5, 1.5]) g.add(mesh(new THREE.BoxGeometry(0.08, 1.15, 1.0), mat('#d0d0d8'), x, 0.57, 1.0));
  const lap = new THREE.Group(); lap.position.set(0, 1.21, 1.15); lap.rotation.y = Math.PI;
  lap.add(mesh(new THREE.BoxGeometry(1.0, 0.04, 0.68), mat('#9aa0aa', { metalness: 0.5, roughness: 0.4 }), 0, 0, 0));
  const lid = new THREE.Group(); lid.position.set(0, 0.02, 0.33); lid.rotation.x = -0.25;
  lid.add(mesh(new THREE.BoxGeometry(1.0, 0.66, 0.03), mat('#9aa0aa', { metalness: 0.5, roughness: 0.4 }), 0, 0.33, 0));
  lap.add(lid); g.add(lap);
  // logo na poleđini laptopa (prema kameri)
  const logo = mesh(new THREE.CircleGeometry(0.07, 12), new THREE.MeshBasicMaterial({ color: '#fff' }), 0, 0.33, -0.02, false);
  logo.rotation.y = Math.PI; lid.add(logo);
  // ekran laptopa (gleda prema liku)
  laptopScreen.tex = canvasTex(512, 340, (x, w, h) => {
    x.fillStyle = '#1e1e24'; x.fillRect(0, 0, w, h);
    x.fillStyle = '#d97757'; x.fillRect(30, 30, 40, 40);
    x.fillStyle = '#eee'; for (let i = 0; i < 7; i++) x.fillRect(30, 100 + i * 30, 200 + hash(i) * 250, 12);
  });
  const scr = new THREE.Mesh(new THREE.PlaneGeometry(0.92, 0.58), new THREE.MeshBasicMaterial({ map: laptopScreen.tex }));
  scr.position.set(0, 0.33, 0.02); lid.add(scr);
  // šalica
  g.add(mesh(new THREE.CylinderGeometry(0.1, 0.09, 0.22, 10), mat('#2f7cf6'), -1.0, 1.31, 0.8));
  g.userData = { bg: '#120c2e', fog: ['#221a52', 8, 20], fill: '#b49cff', hemi: 1.2, screenGlow: true };
  scenes.room = g;
}

// 4) FRIZERSKI SALON
{
  const g = new THREE.Group();
  g.add(mesh(new THREE.PlaneGeometry(20, 20).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ map: floorTex('#f4f0f2', '#222226', 10), roughness: 0.6 })));
  g.add(mesh(new THREE.BoxGeometry(20, 8, 0.3), mat('#eaa3b8'), 0, 4, -2.4));
  // ogledalo
  const mir = new THREE.Mesh(new THREE.CircleGeometry(0.9, 24), new THREE.MeshStandardMaterial({ color: '#cfe6f2', metalness: 0.9, roughness: 0.1 }));
  mir.position.set(-1.6, 2.9, -2.22); g.add(mir);
  g.add(mesh(new THREE.TorusGeometry(0.92, 0.07, 6, 24), mat('#d4a944', { metalness: 0.6, roughness: 0.3 }), -1.6, 2.9, -2.2));
  // natpis
  const sign = canvasTex(600, 160, (x, w, h) => { x.fillStyle = '#fff'; x.font = 'italic 900 96px Inter'; x.textAlign = 'center'; x.fillText('Salon Ana', w / 2, 115); });
  const sm = new THREE.Mesh(new THREE.PlaneGeometry(2.2, 0.6), new THREE.MeshBasicMaterial({ map: sign, transparent: true }));
  sm.position.set(1.4, 4.3, -2.22); g.add(sm);
  // polica s bočicama
  g.add(mesh(new THREE.BoxGeometry(2, 0.08, 0.4), mat('#fff'), 1.4, 2.8, -2.05));
  ['#7b5cff', '#ff5a3c', '#19a463', '#ffd23f', '#2f7cf6', '#ff8fb1'].forEach((c, i) =>
    g.add(mesh(new THREE.CylinderGeometry(0.08, 0.1, 0.35 + hash(i) * 0.2, 8), mat(c), 0.6 + i * 0.3, 3.0, -2.0)));
  // stolica
  g.add(mesh(new THREE.CylinderGeometry(0.1, 0.4, 0.5, 8), mat('#333', { metalness: 0.5 }), -1.6, 0.25, -0.9));
  g.add(mesh(new THREE.BoxGeometry(0.9, 0.2, 0.8), mat('#2b2b33'), -1.6, 0.6, -0.9));
  g.add(mesh(new THREE.BoxGeometry(0.9, 0.9, 0.15), mat('#2b2b33'), -1.6, 1.1, -1.25));
  g.userData = { bg: '#3a1424', fog: ['#7a3a52', 8, 20], fill: '#ffc0d0', hemi: 1.5 };
  scenes.salon = g;
}

// 5) STUDIO – jednobojna pozadina (profilna, thumbnail)
{
  const g = new THREE.Group();
  g.add(mesh(new THREE.PlaneGeometry(40, 40), new THREE.MeshStandardMaterial({ color: '#ffd23f', roughness: 1 }), 0, 0, -3, false));
  g.userData = { bg: '#ffd23f', fog: ['#ffd23f', 30, 60], fill: '#ffffff', hemi: 1.6 };
  scenes.studio = g;
}


// ---------- BOGATE SCENE ----------
function skyTex(stops, draw) {
  return canvasTex(1024, 1024, (x, w, h) => {
    const g = x.createLinearGradient(0, 0, 0, h); stops.forEach(([p, c]) => g.addColorStop(p, c));
    x.fillStyle = g; x.fillRect(0, 0, w, h); if (draw) draw(x, w, h);
  });
}
function backdrop(g, tex, z, w, h, y) {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map: tex, fog: false }));
  m.position.set(0, y, z); g.add(m); return m;
}
const gold = () => new THREE.MeshStandardMaterial({ color: '#ffcc33', metalness: 0.9, roughness: 0.25 });

// bengalska mačka
function makeCat() {
  const g = new THREE.Group();
  const fur = new THREE.MeshStandardMaterial({ flatShading: true, roughness: 0.8, map: canvasTex(256, 256, (x, w, h) => {
    x.fillStyle = '#dc9440'; x.fillRect(0, 0, w, h);
    for (let i = 0; i < 46; i++) { x.fillStyle = i % 3 ? '#3b200c' : '#6b3a14'; x.beginPath(); x.ellipse(hash(i) * w, hash(i + 7) * h, 9 + hash(i + 3) * 9, 6 + hash(i + 4) * 4, hash(i) * 3, 0, 7); x.fill(); }
  }) });
  const body = mesh(new THREE.SphereGeometry(0.3, 10, 8), fur, 0, 0.32, 0); body.scale.set(1.45, 0.95, 0.9); g.add(body);
  for (const [x, z] of [[0.28, 0.15], [0.28, -0.15], [-0.28, 0.15], [-0.28, -0.15]]) g.add(mesh(new THREE.CylinderGeometry(0.05, 0.045, 0.22, 6), fur, x, 0.1, z));
  const head = new THREE.Group(); head.position.set(0.4, 0.58, 0.05); g.add(head);
  const sk = mesh(new THREE.IcosahedronGeometry(0.2, 1), fur); sk.scale.set(1, 0.9, 0.95); head.add(sk);
  for (const s of [-1, 1]) {
    const ear = mesh(new THREE.ConeGeometry(0.07, 0.15, 4), fur, s * 0.11, 0.18, -0.02); ear.rotation.z = s * -0.3; head.add(ear);
  }
  const eyes = [];
  for (const s of [-1, 1]) {
    const e = new THREE.Group(); e.position.set(s * 0.075, 0.03, 0.165); head.add(e);
    e.add(mesh(new THREE.SphereGeometry(0.045, 10, 8), new THREE.MeshStandardMaterial({ color: '#9be03a', roughness: 0.2, emissive: '#2a4a00' }), 0, 0, 0, false));
    e.add(mesh(new THREE.BoxGeometry(0.014, 0.065, 0.02), new THREE.MeshBasicMaterial({ color: '#000' }), 0, 0, 0.038, false));
    eyes.push(e);
  }
  head.add(mesh(new THREE.ConeGeometry(0.025, 0.04, 3), mat('#e58a9a'), 0, -0.04, 0.19, false).rotateX(Math.PI / 2 + Math.PI));
  const tail = new THREE.Group(); tail.position.set(-0.4, 0.35, 0); g.add(tail);
  const tm = mesh(new THREE.CylinderGeometry(0.035, 0.05, 0.55, 6), fur, 0, 0.27, 0); tail.add(tm);
  tail.rotation.z = 0.7;
  return { group: g, head, tail, eyes };
}
const cat = makeCat();

// 6) JAHTA na zalasku sunca
const anims = {};
{
  const g = new THREE.Group();
  const sky = skyTex([[0, '#1f2d7a'], [0.38, '#8a3f8f'], [0.55, '#f0645a'], [0.66, '#ffb347'], [0.7, '#ffe08a'], [1, '#ffb347']], (x, w, h) => {
    x.fillStyle = '#fff1b8'; x.beginPath(); x.arc(w * 0.62, h * 0.68, 70, 0, 7); x.fill();
  });
  backdrop(g, sky, -45, 140, 80, 8);
  const seaTex = canvasTex(512, 512, (x, w, h) => {
    x.fillStyle = '#1d6fa8'; x.fillRect(0, 0, w, h);
    for (let i = 0; i < 300; i++) { x.fillStyle = hash(i) > 0.5 ? 'rgba(255,230,190,.35)' : 'rgba(8,40,90,.45)'; x.fillRect(hash(i + 1) * w, hash(i + 2) * h, 16 + hash(i + 3) * 40, 3); }
  });
  seaTex.wrapS = seaTex.wrapT = THREE.RepeatWrapping; seaTex.repeat.set(14, 14);
  g.add(mesh(new THREE.PlaneGeometry(140, 140).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ map: seaTex, roughness: 0.2, metalness: 0.3 }), 0, -1.3, 0, false));
  for (let i = 0; i < 4; i++) g.add(mesh(new THREE.ConeGeometry(3 + hash(i) * 4, 2 + hash(i + 2) * 3, 6), mat('#4a2e5c'), -20 + i * 13, -1, -38, false));
  // paluba
  const wood = canvasTex(512, 512, (x, w, h) => { for (let i = 0; i < 16; i++) { x.fillStyle = i % 2 ? '#b07a48' : '#a06c3e'; x.fillRect(0, i * 32, w, 32); x.fillStyle = '#5a3a20'; x.fillRect(0, i * 32, w, 2); } });
  wood.wrapS = wood.wrapT = THREE.RepeatWrapping; wood.repeat.set(2, 3);
  g.add(mesh(new THREE.BoxGeometry(8, 0.2, 9), new THREE.MeshStandardMaterial({ map: wood, roughness: 0.6 }), 0, -0.1, 2.3));
  g.add(mesh(new THREE.BoxGeometry(8.2, 1.3, 0.3), mat('#f4f6f8'), 0, -0.75, -2.25));
  for (const sx of [-4.05, 4.05]) g.add(mesh(new THREE.BoxGeometry(0.3, 1.3, 9), mat('#f4f6f8'), sx, -0.75, 2.3));
  const steel = mat('#d8dde3', { metalness: 0.8, roughness: 0.2, flatShading: false });
  for (let i = 0; i <= 13; i++) g.add(mesh(new THREE.CylinderGeometry(0.03, 0.03, 1.1, 6), steel, -3.9 + i * 0.6, 0.55, -2.15));
  g.add(mesh(new THREE.CylinderGeometry(0.04, 0.04, 8, 6).rotateZ(Math.PI / 2), steel, 0, 1.1, -2.15));
  // bijeli kauč + mačka, stolić sa šampanjcem
  g.add(mesh(new THREE.BoxGeometry(1.8, 0.45, 0.8), mat('#fafafa'), 1.9, 0.22, -1.2));
  g.add(mesh(new THREE.BoxGeometry(1.8, 0.6, 0.2), mat('#fafafa'), 1.9, 0.6, -1.55));
  cat.group.position.set(1.65, 0.45, -1.15); cat.group.rotation.y = 0.15; g.add(cat.group);
  g.add(mesh(new THREE.CylinderGeometry(0.4, 0.4, 0.06, 12), mat('#ffffff'), -1.9, 0.75, -0.6));
  g.add(mesh(new THREE.CylinderGeometry(0.05, 0.05, 0.75, 6), steel, -1.9, 0.37, -0.6));
  g.add(mesh(new THREE.CylinderGeometry(0.14, 0.11, 0.24, 10), steel, -1.9, 0.9, -0.6));
  g.add(mesh(new THREE.CylinderGeometry(0.06, 0.06, 0.3, 8), mat('#1f4d2a', { roughness: 0.2 }), -1.9, 1.08, -0.6));
  g.add(mesh(new THREE.CylinderGeometry(0.025, 0.05, 0.14, 8), gold(), -1.9, 1.29, -0.6));
  g.userData = { bg: '#f0645a', fog: ['#f59a6a', 20, 70], fill: '#ffc38a', hemi: 1.5, cat: true };
  anims.yacht = t => { seaTex.offset.set(t * 0.02, t * 0.05); g.position.y = Math.sin(t * 1.1) * 0.03; g.rotation.z = Math.sin(t * 0.8) * 0.008; };
  scenes.yacht = g;
}

// 7) LAMBO u vožnji noću
const wheels = [];
{
  const g = new THREE.Group();
  const cityTex = skyTex([[0, '#070a24'], [0.6, '#1c1450'], [1, '#3a1f6e']], (x, w, h) => {
    for (let i = 0; i < 40; i++) {
      const bw = 40 + hash(i) * 70, bh = 200 + hash(i + 5) * 520, bx = i * 27 - 20;
      x.fillStyle = i % 2 ? '#120f33' : '#171340'; x.fillRect(bx, h - bh, bw, bh);
      for (let k = 0; k < 60; k++) if (hash(i * 31 + k) > 0.6) { x.fillStyle = hash(k + i) > 0.5 ? '#ffd98a' : '#7fd4ff'; x.fillRect(bx + 6 + (k % 4) * 14, h - bh + 12 + Math.floor(k / 4) * 26, 7, 12); }
    }
  });
  cityTex.wrapS = THREE.RepeatWrapping; cityTex.repeat.set(2, 1);
  backdrop(g, cityTex, -16, 60, 30, 9);
  const roadTex = canvasTex(512, 512, (x, w, h) => {
    x.fillStyle = '#26262c'; x.fillRect(0, 0, w, h);
    x.fillStyle = '#f2f2f2'; for (let i = 0; i < 4; i++) x.fillRect(i * 128 + 10, 250, 70, 12);
    x.fillStyle = '#ffd23f'; x.fillRect(0, 470, w, 8); x.fillRect(0, 34, w, 8);
  });
  roadTex.wrapS = roadTex.wrapT = THREE.RepeatWrapping; roadTex.repeat.set(6, 1);
  g.add(mesh(new THREE.PlaneGeometry(40, 8).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ map: roadTex, roughness: 0.5, metalness: 0.2 }), 0, 0, 0.5));
  g.add(mesh(new THREE.PlaneGeometry(60, 30).rotateX(-Math.PI / 2), mat('#121218'), 0, -0.01, -10));
  const lamps = new THREE.Group(); g.add(lamps);
  for (let i = 0; i < 8; i++) {
    const l = new THREE.Group(); l.position.set(-14 + i * 4, 0, -3.5);
    l.add(mesh(new THREE.CylinderGeometry(0.06, 0.08, 4.5, 6), mat('#333'), 0, 2.25, 0));
    l.add(mesh(new THREE.BoxGeometry(0.8, 0.1, 0.2), mat('#333'), 0.35, 4.5, 0));
    l.add(mesh(new THREE.SphereGeometry(0.14, 8, 6), new THREE.MeshBasicMaterial({ color: '#ffe9b0' }), 0.65, 4.4, 0, false));
    lamps.add(l);
  }
  // auto
  const car = new THREE.Group(); car.position.set(0, 0, 0.15); g.add(car);
  const paint = new THREE.MeshStandardMaterial({ color: '#ffc400', metalness: 0.55, roughness: 0.25, flatShading: true });
  const black = mat('#111114', { roughness: 0.4 });
  car.add(mesh(new THREE.BoxGeometry(4.0, 0.5, 1.9), paint, 0, 0.55, 0));
  const hood = mesh(new THREE.BoxGeometry(1.5, 0.22, 1.86), paint, 1.4, 0.83, 0); hood.rotation.z = -0.16; car.add(hood);
  const rear = mesh(new THREE.BoxGeometry(1.3, 0.4, 1.86), paint, -1.35, 0.95, 0); rear.rotation.z = 0.08; car.add(rear);
  car.add(mesh(new THREE.BoxGeometry(0.7, 0.24, 1.94), black, -0.7, 0.58, 0));
  car.add(mesh(new THREE.BoxGeometry(0.25, 0.08, 1.7), black, -2.0, 1.2, 0));
  const ws = mesh(new THREE.BoxGeometry(0.06, 0.55, 1.6), new THREE.MeshStandardMaterial({ color: '#1a2a3a', roughness: 0.05, metalness: 0.6, transparent: true, opacity: 0.55 }), 0.55, 1.08, 0);
  ws.rotation.z = -0.95; car.add(ws);
  for (const z of [-0.6, 0.6]) car.add(mesh(new THREE.BoxGeometry(0.06, 0.1, 0.4), new THREE.MeshBasicMaterial({ color: '#ffffff' }), 2.02, 0.7, z, false));
  for (const z of [-0.6, 0.6]) car.add(mesh(new THREE.BoxGeometry(0.06, 0.08, 0.5), new THREE.MeshBasicMaterial({ color: '#ff2030' }), -2.02, 0.85, z, false));
  for (const [x, z] of [[1.35, 0.9], [1.35, -0.9], [-1.3, 0.9], [-1.3, -0.9]]) {
    const wh = new THREE.Group(); wh.position.set(x, 0.38, z); wh.rotation.x = Math.PI / 2;
    wh.add(mesh(new THREE.CylinderGeometry(0.38, 0.38, 0.3, 14), black));
    const rim = mesh(new THREE.CylinderGeometry(0.22, 0.22, 0.32, 5), gold()); wh.add(rim);
    car.add(wh); wheels.push(wh);
  }
  const head = new THREE.PointLight('#fff2c0', 6, 8); head.position.set(3, 0.8, 0.8); car.add(head);
  g.userData = { bg: '#070a24', fog: ['#120f33', 14, 40], fill: '#ff4fd8', hemi: 1.1, seated: true };
  anims.lambo = t => {
    roadTex.offset.x = t * 1.6; cityTex.offset.x = t * 0.012;
    lamps.children.forEach((l, i) => { l.position.x = 18 - ((t * 9 + i * 4) % 32); });
    wheels.forEach(w => w.rotation.y = -t * 14);
    car.position.y = Math.abs(Math.sin(t * 9)) * 0.015;
  };
  scenes.lambo = g;
}

// 8) DUBAI – krov s bazenom
{
  const g = new THREE.Group();
  const sky = skyTex([[0, '#3b2a7a'], [0.35, '#e0577a'], [0.62, '#ffa94d'], [0.72, '#ffd780'], [1, '#c47a4a']], (x, w, h) => {
    x.fillStyle = '#fff4c2'; x.beginPath(); x.arc(w * 0.3, h * 0.6, 80, 0, 7); x.fill();
    const base = h * 0.78;
    for (let i = 0; i < 30; i++) { const bw = 20 + hash(i) * 50, bh = 60 + hash(i + 2) * 200; x.fillStyle = '#4a2a52'; x.fillRect(i * 36 - 10, base - bh, bw, bh + 300); }
    // Burj
    x.fillStyle = '#3a1f45'; const cx = w * 0.56;
    [[60, 120], [48, 220], [36, 320], [24, 420], [14, 500], [6, 600], [2, 690]].forEach(([hw, hh]) => x.fillRect(cx - hw, base - hh, hw * 2, hh));
    for (let k = 0; k < 120; k++) { x.fillStyle = 'rgba(255,220,140,.8)'; x.fillRect(hash(k) * w, base - hash(k + 3) * 160, 4, 6); }
  });
  backdrop(g, sky, -30, 90, 60, 6);
  g.add(mesh(new THREE.PlaneGeometry(30, 20).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ map: floorTex('#efe6d6', '#e2d6c0', 10), roughness: 0.6 }), 0, 0, 3));
  const poolTex = canvasTex(256, 256, (x, w, h) => {
    x.fillStyle = '#25b6d9'; x.fillRect(0, 0, w, h);
    for (let i = 0; i < 70; i++) { x.strokeStyle = 'rgba(255,255,255,.45)'; x.lineWidth = 3; x.beginPath(); const px = hash(i) * w, py = hash(i + 1) * h; x.moveTo(px, py); x.quadraticCurveTo(px + 15, py - 8, px + 30, py); x.stroke(); }
  });
  poolTex.wrapS = poolTex.wrapT = THREE.RepeatWrapping; poolTex.repeat.set(4, 2);
  g.add(mesh(new THREE.BoxGeometry(7, 0.05, 2.4), new THREE.MeshStandardMaterial({ map: poolTex, roughness: 0.1, metalness: 0.1, emissive: '#0a4a60' }), 0, 0.02, -2.2, false));
  const glass = new THREE.MeshStandardMaterial({ color: '#bfe8ff', transparent: true, opacity: 0.25, roughness: 0.05 });
  g.add(mesh(new THREE.BoxGeometry(12, 1.1, 0.05), glass, 0, 0.55, -3.6, false));
  g.add(mesh(new THREE.BoxGeometry(12, 0.06, 0.08), mat('#c8ccd2', { metalness: 0.8 }), 0, 1.1, -3.6));
  // palma
  const palm = new THREE.Group(); palm.position.set(2.6, 0, -0.8);
  for (let i = 0; i < 7; i++) { const sg = mesh(new THREE.CylinderGeometry(0.11, 0.14, 0.55, 6), mat(i % 2 ? '#8a5a2b' : '#7a4f25'), Math.sin(i * 0.25) * 0.25, 0.28 + i * 0.52, 0); sg.rotation.z = -0.06 * i; palm.add(sg); }
  for (let i = 0; i < 7; i++) {
    const lf = mesh(new THREE.ConeGeometry(0.22, 1.7, 4), mat(i % 2 ? '#2f9e44' : '#37b24d'), 0, 0, 0);
    const pv = new THREE.Group(); pv.position.set(0.45, 3.75, 0); pv.rotation.y = i / 7 * Math.PI * 2;
    lf.rotation.z = -1.25; lf.position.set(0.75, -0.25, 0); pv.add(lf); palm.add(pv);
  }
  g.add(palm);
  // ležaljka
  g.add(mesh(new THREE.BoxGeometry(0.8, 0.12, 1.9), mat('#ffffff'), -2.4, 0.35, -0.4));
  const back = mesh(new THREE.BoxGeometry(0.8, 0.12, 0.8), mat('#ffffff'), -2.4, 0.65, -1.35); back.rotation.x = 0.9; g.add(back);
  g.add(mesh(new THREE.BoxGeometry(0.85, 0.3, 0.05), mat('#ff8fb1'), -2.4, 0.48, -0.1));
  g.userData = { bg: '#e0577a', fog: ['#f3a070', 16, 50], fill: '#ffc38a', hemi: 1.6 };
  anims.dubai = t => { poolTex.offset.set(t * 0.03, Math.sin(t * 0.7) * 0.05); };
  scenes.dubai = g;
}

// kiša novca
const money = new THREE.Group();
{
  const billTex = canvasTex(256, 128, (x, w, h) => {
    x.fillStyle = '#7fcf8a'; x.fillRect(0, 0, w, h); x.strokeStyle = '#2f7a3a'; x.lineWidth = 8; x.strokeRect(6, 6, w - 12, h - 12);
    x.fillStyle = '#2f7a3a'; x.font = '900 80px Inter'; x.textAlign = 'center'; x.fillText('€', w / 2, 96);
  });
  const bm = new THREE.MeshBasicMaterial({ map: billTex, side: THREE.DoubleSide });
  for (let i = 0; i < 70; i++) money.add(new THREE.Mesh(new THREE.PlaneGeometry(0.36, 0.18), bm));
  scene.add(money);
}

// 9) ZELENI EKRAN – Perica za umetanje preko pravih snimki
{
  const g = new THREE.Group();
  g.userData = { bg: '#00ff00', fog: ['#00ff00', 50, 90], fill: '#ffffff', hemi: 1.6 };
  scenes.zeleno = g;
}
Object.values(scenes).forEach(s => { s.visible = false; scene.add(s); });

// likovi
const perica = makeChar({ shirt: '#f0b429', apron: '#202024', cap: '#d62e2e', hair: '#3b2416', freckles: true, collar: '#d62e2e' });
const pericaHome = makeChar({ shirt: '#2e6be6', hair: '#3b2416', freckles: true, collar: '#1f4fb0' });
const pericaRich = makeChar({ shirt: '#f7f3ea', hair: '#3b2416', freckles: true, collar: '#ffffff', glasses: true, chain: true, seed: 3 });
const sef = makeChar({ shirt: '#2a2d36', collar: '#ffffff', hair: '#8a8a8a', hairStyle: 'bald', mustache: '#3a2a1e', tie: '#d62e2e', skin: '#e8a98a', skinDark: '#cf8a68', seed: 7 });
const ana = makeChar({ shirt: '#ff8fb1', hair: '#6a2fb8', hairStyle: 'bun', skin: '#f1c3a3', skinDark: '#e0a07c', collar: '#ffffff' });
const phoneProp = new THREE.Group();
phoneProp.add(mesh(new THREE.BoxGeometry(0.2, 0.36, 0.03), mat('#111'), 0, 0, 0));
phoneProp.add(mesh(new THREE.PlaneGeometry(0.17, 0.32), new THREE.MeshBasicMaterial({ color: '#7fb0ff' }), 0, 0, -0.017, false).rotateY(Math.PI));
[perica, pericaHome, pericaRich, sef, ana].forEach(c => scene.add(c.group));

// raspored likova po sceni
const LAYOUT = {
  kitchen: { perica: [0, 0, 0.1] },
  locker: { perica: [0, 0, 0.9] },
  room: { pericaHome: [0, 0.05, 0.05] },
  salon: { ana: [-0.7, 0, 0], pericaHome: [1.0, 0, 0.3] },
  studio: { perica: [0, 0, 0] },
  yacht: { pericaRich: [-0.2, 0, 0.3] },
  lambo: { pericaRich: [-0.15, -0.5, 0.15] },
  dubai: { pericaRich: [0, 0, 0.2] },
  zeleno: { perica: [0, 0, 0] },
};
const CHARS = { perica, pericaHome, pericaRich, sef, ana };

// kadrovi: [kamera x,y,z, cilj x,y,z, fov]
const SHOTS = {
  wide: [0, 2.4, 7.4, 0, 2.15, 0, 42],
  medium: [0.4, 2.3, 4.2, 0, 1.85, 0, 38],
  close: [0.2, 2.2, 3.7, 0, 1.85, 0, 36],
  low: [0.2, 1.2, 2.8, 0, 2.0, 0, 40],
  side: [2.4, 2.4, 3.4, 0, 1.8, 0, 38],
  over: [-0.9, 2.85, -1.2, 0, 1.5, 1.3, 42],
  portrait: [0.9, 2.3, 5.4, 0, 1.95, 0, 44],
  auto: [1.2, 1.9, 10.5, 0.2, 1.15, 0, 40, true],
  macka: [0.8, 1.35, 2.0, 1.75, 0.8, -1.15, 34, true],
  dvoje: [0.1, 2.5, 8.2, 0.05, 1.9, 0.1, 40, true],
};

// ---------- TIMELINE ----------
let TL = null;
const ui = {
  title: document.getElementById('title'), big: document.getElementById('big'), tag: document.getElementById('tag'),
  cap: document.getElementById('cap'), card: document.getElementById('card'), phone: document.getElementById('phone'),
  cta: document.getElementById('cta'), flash: document.getElementById('flash'),
};

const PAUSE_WORDS = /[.,!?:;…]$/;
const SWEAR = /jeb|kurac|kurc|pičk|sranj|mater|fuck|shit|bitch|damn|\bass\b/i;
function chunkWords(text) {
  const words = text.split(/\s+/).filter(Boolean);
  if (TL && TL.titlovi === 'rijec') return words.map(w => [w]);
  const chunks = []; let cur = [];
  for (const w of words) {
    cur.push(w);
    if (cur.length >= 3 || PAUSE_WORDS.test(w) || (cur.length >= 2 && w.length > 9)) { chunks.push(cur); cur = []; }
  }
  if (cur.length) chunks.push(cur);
  return chunks;
}
const wordWeight = w => 0.16 + w.replace(/[^\p{L}\d*]/gu, '').length * 0.035 + (PAUSE_WORDS.test(w) ? 0.16 : 0);

function setup(tl) {
  TL = tl;
  document.getElementById('ui').style.display = tl.bezOverlaya ? 'none' : '';

  let t = 0;
  const cues = [];
  for (const seg of tl.segments) {
    const chunks = chunkWords(seg.text || '');
    const weights = chunks.map(c => c.reduce((a, w) => a + wordWeight(w), 0));
    const speech = weights.reduce((a, b) => a + b, 0);
    const lead = 0.15;
    if (tl._voice && seg._words && seg._words.length) {
      // jedna snimka glasa: segment počinje malo prije svoje prve riječi
      const VO = 0.2;  // glas kreće 0.2 s nakon početka videa
      const nextSeg = tl.segments[tl.segments.indexOf(seg) + 1];
      const myStart = t;
      const nextStart = nextSeg && nextSeg._words ? VO + nextSeg._words[0].t0 - 0.1 : VO + tl._voice.dur + (seg.cta ? 1.8 : 0.4);
      seg.dur = Math.max(0.8, nextStart - myStart);
      let wi = 0;
      seg._chunks = chunks.map(c => { const o = { words: c, t0: VO + seg._words[wi].t0 }; wi += c.length; return o; });
      seg._chunks.forEach((c, i) => { c.t1 = seg._chunks[i + 1] ? seg._chunks[i + 1].t0 : VO + seg._words.at(-1).t1 + 0.15; });
    } else {
      seg.dur = seg.dur ?? Math.max(1.5, lead + speech + 0.25);
      const scale = seg.dur < lead + speech + 0.2 ? (seg.dur - lead - 0.2) / speech : 1;
      let ct = t + lead;
      seg._chunks = chunks.map((c, i) => { const d = weights[i] * scale; const o = { words: c, t0: ct, t1: ct + d }; ct += d; return o; });
    }
    seg.t0 = t; seg.t1 = t + seg.dur;
    cues.push({ t0: seg.t0, t1: seg.t1, text: seg.text, chunks: seg._chunks.map(c => ({ t0: c.t0, t1: c.t1, text: c.words.join(' ') })) });
    t += seg.dur;
  }
  TL.duration = t;
  // zvučni efekti: whoosh na rez, pop na karticu/mobitel, ding na CTA
  const events = [];
  tl.segments.forEach((s, i) => {
    if (i > 0 && s.scene !== tl.segments[i - 1].scene) events.push({ t: s.t0, type: 'whoosh' });
    if (s.card || s.phone || s.big || s.title) events.push({ t: s.t0 + 0.05, type: 'pop' });
    if (s.cta) events.push({ t: s.t0 + 0.6, type: 'ding' });
    s._chunks.forEach(c => { if (c.words.some(w => SWEAR.test(w))) events.push({ t: c.t0, type: 'boom' }); });
  });
  return { duration: t, cues, events, voice: tl._voice ? { file: tl._voice.file, t: 0.2 } : null, music: tl.glazba || null };
}

function hlWords(words, hl) {
  const hls = (hl || []).map(h => h.toLowerCase());
  return words.map(w => {
    const clean = w.toLowerCase().replace(/[^\p{L}\d*-]/gu, '');
    const isHl = hls.some(h => h.split(/\s+/).some(p => p.replace(/[^\p{L}\d*-]/gu, '') === clean));
    const swear = SWEAR.test(w);
    let ww = w.replace(/-/g, '\u2011');
    if (TL && TL.cenzura !== false) ww = ww.replace(/(j)e(b)/gi, '$1*$2').replace(/(k)u(r[ac])/gi, '$1*$2').replace(/(p)i(čk)/gi, '$1*$2')
      .replace(/(f)u(ck)/gi, '$1*$2').replace(/(sh)i(t)/gi, '$1*$2').replace(/(b)i(tch)/gi, '$1*$2');
    if (TL && TL.titlovi === 'rijec') ww = ww.toUpperCase().replace(/[.,!?:;…]+$/, m => m.includes('?') ? '?' : '');
    return isHl || swear ? `<span class="${swear ? 'hl2' : 'hl'}">${ww}</span>` : ww;
  }).join(' ');
}

function phoneHTML(p) {
  if (p.type === 'video') return `<div class="vid"><div class="vt">${p.title}</div><div class="bot"></div><div class="vs">${p.views}</div></div>`;
  if (p.type === 'chat') return `<div class="ph-head">CLAUDE</div><div class="chat-u">${p.prompt}</div>
    <div class="chat-a"><div class="who"><i></i>Claude</div>${p.answer || 'Može! Evo plana: 1) čitam račun, 2) pretvaram ga u e-račun, 3) šaljem ga u sustav…'}</div>`;
  if (p.type === 'code') return `<div class="ph-head">bot_poruke.py</div><div class="code"><span class="c"># Claude: bot koji odgovara kupcima</span>
<span class="k">import</span> claude, poruke

<span class="k">def</span> <span class="f">odgovori</span>(poruka):
  r = claude.<span class="f">pitaj</span>(
    <span class="s">"Odgovori kupcu ljubazno"</span>,
    poruka.tekst)
  poruke.<span class="f">posalji</span>(poruka.od, r)

<span class="k">for</span> p <span class="k">in</span> poruke.<span class="f">nove</span>():
  <span class="f">odgovori</span>(p)
  <span class="f">print</span>(<span class="s">"✓ odgovoreno"</span>)</div>`;
  if (p.type === 'invoice') return `<div class="ph-head">E-RAČUN</div><div class="inv"><div class="h">${p.title || 'Salon Ana'}</div>
    <div class="r"><span>Šišanje</span><span>25,00 €</span></div><div class="r"><span>Bojanje</span><span>60,00 €</span></div>
    <div class="r"><span>PDV 25%</span><span>21,25 €</span></div><div class="r" style="border:0;font-weight:900"><span>Ukupno</span><span>106,25 €</span></div></div>
    <div class="ok">✓ e-Račun poslan</div>`;
  if (p.type === 'notify') return `<div class="ph-head">OBAVIJESTI</div>${(p.items || []).map((it, i) =>
    `<div class="ntf"><div class="ic ${it.blue ? 'b' : ''}">${it.icon || '€'}</div><div class="tx"><b>${it.title}</b><span>${it.text}</span></div></div>`).join('')}`;
  return '';
}

function show(el, on) { el.classList.toggle('hide', !on); }
let lastPhoneKey = null;

function renderAt(t) {
  const segs = TL.segments;
  let idx = segs.findIndex(s => t >= s.t0 && t < s.t1);
  if (idx < 0) idx = segs.length - 1;
  const seg = segs[idx];
  const lt = t - seg.t0, k = clamp(lt / seg.dur, 0, 1);

  // scena
  for (const [n, g] of Object.entries(scenes)) g.visible = n === seg.scene;
  const ud = scenes[seg.scene].userData;
  scene.background = new THREE.Color(ud.bg);
  scene.fog = new THREE.Fog(ud.fog[0], ud.fog[1], ud.fog[2]);
  fill.color.set(ud.fill); hemi.intensity = ud.hemi;

  // likovi (seg.likovi dodaje/miče likove: {"sef":[x,y,z,rotY]} ili {"perica":null})
  const lay = { ...LAYOUT[seg.scene], ...(seg.likovi || {}) };
  for (const k of Object.keys(lay)) if (!lay[k]) delete lay[k];
  const activeChunk = seg._chunks.find(c => t >= c.t0 && t < c.t1);
  const defSpeaker = seg.scene === 'salon' ? 'pericaHome' : (Object.keys(lay).find(k => k.startsWith('perica')) || Object.keys(lay)[0]);
  const speaker = seg.speaker || defSpeaker;
  for (const [n, c] of Object.entries(CHARS)) {
    const p = lay[n];
    c.group.visible = !!p;
    if (!p) continue;
    c.group.position.set(p[0], p[1], p[2]);
    c.group.rotation.y = p[3] ?? (seg.scene === 'salon' ? (n === 'ana' ? 0.35 : -0.45) : 0);
    const talking = !!activeChunk && speaker === n && !(seg.silent);
    const mood = n === speaker ? (seg.mood || 'neutral') : (seg.otherMood || 'neutral');
    animChar(c, t, mood, talking, n === speaker ? seg.gesture : null);
  }
  // mobitel u ruci
  if (seg.gesture === 'phone' && CHARS[speaker]) {
    CHARS[speaker].arms[1].add(phoneProp); phoneProp.position.set(-0.12, -0.85, 0.12); phoneProp.rotation.set(1.2, 0, 0);
    phoneProp.visible = true;
  } else phoneProp.visible = false;

  // animacije scena (more, cesta, bazen)
  anims[seg.scene]?.(t);
  // mačka: gleda okolo; "macka":"osuda" = bijesno gleda Pericu
  if (seg.scene === 'yacht') {
    const judge = seg.macka === 'osuda';
    cat.head.rotation.y = judge ? -0.35 + Math.sin(t * 0.8) * 0.04 : Math.sin(t * 0.7) * 0.4;
    cat.head.rotation.z = judge ? 0.18 : 0;
    cat.head.rotation.x = judge ? 0.15 : Math.sin(t * 0.5) * 0.08;
    const blink = (t % 3.1) < 0.12 ? 0.1 : 1;
    cat.eyes.forEach(e => e.scale.set(1, (judge ? 0.45 : 1) * blink, 1));
    cat.tail.rotation.x = Math.sin(t * (judge ? 6 : 2)) * 0.35;
  }
  // kiša novca
  money.visible = !!seg.novac;
  // sat u svlačionici ide brzo
  if (clockHands.length) { clockHands[0].rotation.z = -t * 2.5; clockHands[1].rotation.z = -t * 0.21; }

  // kamera: lagani dolly + "punch" na rezu + lagana trešnja
  const sh = SHOTS[seg.shot || 'medium'];
  const off = (seg.kamera && lay[seg.kamera]) || lay[speaker] || lay.perica || lay.pericaHome || [0, 0, 0];
  const abs = sh[7] === true;
  const centerX = abs ? 0 : (seg.scene === 'salon' && !seg.kamera ? 0.15 : off[0]), centerZ = abs ? 0 : off[2], centerY = abs ? 0 : (off[1] || 0);
  const dolly = 1 - 0.08 * ease(k);
  const look = new THREE.Vector3(sh[3] + centerX, sh[4] + centerY, sh[5] + centerZ);
  const pos = new THREE.Vector3(sh[0] + centerX, sh[1] + centerY, sh[2] + centerZ);
  pos.sub(look).multiplyScalar(dolly).add(look);
  pos.x += Math.sin(t * 1.3) * 0.03; pos.y += Math.sin(t * 1.7) * 0.02;
  // trešnja kamere na psovkama
  if (activeChunk && activeChunk.words.some(w => SWEAR.test(w))) {
    const sk = Math.max(0, 1 - (t - activeChunk.t0) / 0.45);
    pos.x += Math.sin(t * 71) * 0.07 * sk; pos.y += Math.cos(t * 83) * 0.05 * sk;
  }
  if (money.visible) money.children.forEach((b, i) => {
    const fall = (t * (0.9 + hash(i + 40) * 0.6) + hash(i + 50) * 6) % 6;
    b.position.set(look.x + (hash(i) * 2 - 1) * 2.4, look.y + 3 - fall, off[2] + 0.4 + hash(i + 90) * 2.2);
    b.rotation.set(t * (1 + hash(i + 7)) + i, t * 1.4 + i * 0.3, Math.sin(t * 2 + i) * 0.6);
  });
  camera.position.copy(pos); camera.lookAt(look);
  const punch = lt < 0.25 ? (1 - ease(lt / 0.25)) * 6 : 0;
  camera.fov = sh[6] + punch + (seg.mood === 'shock' ? -3 * Math.min(1, lt * 3) : 0);
  camera.updateProjectionMatrix();

  renderer.render(scene, camera);

  // ---------- overlay ----------
  // naslov
  if (seg.title) {
    show(ui.title, true);
    const tt = seg.title;
    ui.title.innerHTML = (tt.small ? `<div class="small">${tt.small}</div>` : '') +
      tt.lines.map(l => `<div class="line stroke">${hlWords(l.split(' '), tt.hl)}</div>`).join('');
    const a = easeOutBack(clamp(lt / 0.35, 0, 1));
    ui.title.style.transform = `scale(${0.6 + 0.4 * a})`; ui.title.style.opacity = clamp(lt / 0.15, 0, 1);
  } else show(ui.title, false);

  if (seg.big) {
    show(ui.big, true); ui.big.innerHTML = hlWords(seg.big.split(' '), seg.bigHl || [seg.big.split(' ').pop()]);
    ui.big.style.transform = `scale(${1.6 - 0.6 * easeOutBack(clamp(lt / 0.4, 0, 1))})`;
  } else show(ui.big, false);

  if (seg.tag) { show(ui.tag, true); ui.tag.innerHTML = seg.tag.replace(/\·\s*(.*)$/, '· <b>$1</b>'); } else show(ui.tag, false);

  // titlovi
  if (activeChunk) {
    ui.cap.innerHTML = hlWords(activeChunk.words, seg.hl);
    ui.cap.classList.toggle('word', TL.titlovi === 'rijec');
    // preduge riječi smanji da stanu u širinu ekrana
    const longest = Math.max(...activeChunk.words.map(w => w.length));
    ui.cap.style.fontSize = TL.titlovi === 'rijec' && longest > 11 ? Math.round(128 * 11 / longest) + 'px' : '';
    const ck = clamp((t - activeChunk.t0) / 0.12, 0, 1);
    ui.cap.style.transform = `scale(${0.85 + 0.15 * easeOutBack(ck)})`;
    ui.cap.style.top = (seg.phone || seg.card ? (seg.card ? 1120 : 1130) : 1060) + 'px';
    if (seg.capTop) ui.cap.style.top = seg.capTop + 'px';
    ui.cap.style.opacity = 1;
  } else ui.cap.style.opacity = 0;

  // kartica
  if (seg.card) {
    show(ui.card, true);
    ui.card.querySelector('.label').textContent = seg.card.label;
    ui.card.querySelector('.t').textContent = seg.card.title;
    ui.card.querySelector('.s').textContent = seg.card.sub || '';
    const n = seg.card.of || 3, on = seg.card.n || 0;
    ui.card.querySelector('.dots').innerHTML = Array.from({ length: n }, (_, i) => `<i class="${i < on ? 'on' : ''}"></i>`).join('');
    const a = easeOutBack(clamp((lt - 0.1) / 0.35, 0, 1));
    ui.card.style.transform = `translateY(${(1 - a) * 300}px) rotate(${(1 - a) * 4}deg)`;
    ui.card.style.opacity = clamp((lt - 0.1) / 0.1, 0, 1);
    if (activeChunk) ui.cap.style.top = '1120px';
  } else show(ui.card, false);

  // mobitel
  if (seg.phone) {
    show(ui.phone, true);
    const key = JSON.stringify(seg.phone);
    if (key !== lastPhoneKey) { ui.phone.querySelector('.scr').innerHTML = phoneHTML(seg.phone); lastPhoneKey = key; }
    const a = easeOutBack(clamp(lt / 0.4, 0, 1));
    ui.phone.style.transform = `translateY(${(1 - a) * 500}px) rotate(${(1 - a) * -8 + Math.sin(t * 1.4) * 1.2}deg)`;
    // postupno otkrivanje (chat odgovor / kod / obavijesti)
    const scr = ui.phone.querySelector('.scr');
    const rev = clamp((lt - 0.3) / Math.max(0.5, seg.dur * 0.7), 0, 1);
    scr.querySelectorAll('.chat-a, .code, .ok').forEach(el => el.style.clipPath = `inset(0 0 ${100 - rev * 100}% 0)`);
    scr.querySelectorAll('.ntf').forEach((el, i, all) => {
      const r = clamp(rev * all.length - i, 0, 1);
      el.style.opacity = r; el.style.transform = `translateY(${(1 - easeOutBack(r)) * -40}px)`;
    });
  } else { show(ui.phone, false); lastPhoneKey = null; }

  // CTA
  if (seg.cta) {
    show(ui.cta, true);
    ui.cta.querySelector('.btn').innerHTML = TL.ctaTekst || 'LINK U OPISU';
    ui.cta.querySelector('.hnd').textContent = TL.ctaHandle || '';
    const a = easeOutBack(clamp((lt - 0.5) / 0.4, 0, 1));
    ui.cta.style.opacity = clamp((lt - 0.5) / 0.15, 0, 1);
    ui.cta.style.transform = `scale(${0.5 + 0.5 * a + Math.sin(t * 6) * 0.02})`;
    if (activeChunk) ui.cap.style.top = '1100px';
  } else show(ui.cta, false);

  // bljesak na rezu scene
  const prev = segs[idx - 1];
  const fl = prev && prev.scene !== seg.scene ? clamp(1 - lt / 0.18, 0, 1) * 0.7 : 0;
  ui.flash.style.opacity = fl;
}

window.setup = setup;
window.renderAt = renderAt;
window.__ready = true;
