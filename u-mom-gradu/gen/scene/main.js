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
  } else if (['short', 'beanie', 'long', 'capBack', 'santa'].includes(o.hairStyle)) {
    const hs = o.hairStyle;
    const base = mesh(new THREE.IcosahedronGeometry(0.64, 1), hairM, 0, 0.2, -0.08); base.scale.set(1.03, 0.85, 1); head.add(base);
    const dome = (r, c, y, sy) => { const d = mesh(new THREE.SphereGeometry(r, 11, 6, 0, Math.PI * 2, 0, Math.PI / 2), mat(c), 0, y, -0.02); d.scale.set(1, sy, 1); head.add(d); return d; };
    if (hs === 'short' || hs === 'long') {
      const fringe = mesh(new THREE.BoxGeometry(1.0, 0.18, 0.3), hairM, 0, 0.47, 0.4); fringe.rotation.x = 0.5; head.add(fringe);
    }
    if (hs === 'long') {
      head.add(mesh(new THREE.BoxGeometry(1.25, 1.4, 0.45), hairM, 0, -0.38, -0.34));
      for (const s of [-1, 1]) { const lock = mesh(new THREE.BoxGeometry(0.22, 1.15, 0.55), hairM, s * 0.64, -0.32, 0.02); lock.rotation.z = s * 0.06; head.add(lock); }
    }
    if (hs === 'beanie') {
      const bc = o.beanie || '#1b1b20';
      dome(0.7, bc, 0.44, 0.88);
      head.add(mesh(new THREE.CylinderGeometry(0.71, 0.71, 0.2, 11), mat(bc), 0, 0.46, -0.02));
      head.add(mesh(new THREE.IcosahedronGeometry(0.15, 0), mat(bc), 0, 1.08, -0.05));
    }
    if (hs === 'capBack') {
      const cc = o.capColor || '#141416';
      dome(0.69, cc, 0.4, 0.72);
      head.add(mesh(new THREE.CylinderGeometry(0.7, 0.7, 0.1, 11), mat(cc), 0, 0.42, -0.02));
      const bill = mesh(new THREE.BoxGeometry(0.62, 0.05, 0.5), mat(cc), 0, 0.42, -0.86); bill.rotation.x = -0.12; head.add(bill);
    }
    if (hs === 'santa') {
      head.add(mesh(new THREE.CylinderGeometry(0.72, 0.72, 0.24, 11), mat('#ffffff'), 0, 0.46, -0.02));
      const cone = mesh(new THREE.ConeGeometry(0.64, 1.15, 8), mat('#d42a2a'), 0.15, 1.08, -0.05); cone.rotation.z = -0.42; head.add(cone);
      head.add(mesh(new THREE.IcosahedronGeometry(0.17, 0), mat('#ffffff'), 0.5, 1.5, -0.05));
    }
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
  if (o.roundGlasses) {
    const gm = mat('#2a2a2e', { metalness: 0.5, roughness: 0.3 });
    for (const s of [-1, 1]) head.add(mesh(new THREE.TorusGeometry(0.17, 0.022, 6, 16), gm, s * 0.22, 0.09, 0.62, false));
    head.add(mesh(new THREE.BoxGeometry(0.1, 0.03, 0.03), gm, 0, 0.13, 0.64, false));
  }
  if (o.beard) {
    const bm = mat(o.beard.color);
    if (o.beard.size === 'big') {
      const b = mesh(new THREE.IcosahedronGeometry(0.58, 1), bm, 0, -0.52, 0.22); b.scale.set(1.08, 1.15, 0.75); head.add(b);
      for (const s of [-1, 1]) { const m = mesh(new THREE.IcosahedronGeometry(0.16, 0), bm, s * 0.15, -0.19, 0.6, false); m.scale.set(1.5, 0.6, 0.6); head.add(m); }
    } else {
      const b = mesh(new THREE.IcosahedronGeometry(0.5, 1), bm, 0, -0.5, 0.14); b.scale.set(1.18, 0.62, 0.9); head.add(b);
    }
  }
  if (o.headphones) {
    const hm = mat(o.headphones);
    head.add(mesh(new THREE.TorusGeometry(0.76, 0.05, 6, 16, Math.PI), hm, 0, 0.05, -0.05));
    for (const s of [-1, 1]) { const cup = mesh(new THREE.CylinderGeometry(0.21, 0.21, 0.16, 10), hm, s * 0.72, 0.02, -0.02); cup.rotation.z = Math.PI / 2; head.add(cup); }
    for (const s of [-1, 1]) { const led = mesh(new THREE.CylinderGeometry(0.12, 0.12, 0.02, 10), new THREE.MeshBasicMaterial({ color: '#ff4fa8' }), s * 0.81, 0.02, -0.02, false); led.rotation.z = Math.PI / 2; head.add(led); }
  }
  if (o.santa) {
    g.add(mesh(new THREE.CylinderGeometry(0.7, 0.7, 0.16, 7), mat('#ffffff'), 0, 0.08, 0));
    g.add(mesh(new THREE.CylinderGeometry(0.62, 0.63, 0.14, 7), mat('#141414'), 0, 0.6, 0));
    g.add(mesh(new THREE.BoxGeometry(0.22, 0.18, 0.06), gold(), 0, 0.6, 0.62));
    g.add(mesh(new THREE.BoxGeometry(0.12, 1.0, 0.04), mat('#ffffff'), 0, 0.75, 0.6));
  }
  let guitar = null;
  if (o.guitar) {
    const gw = mat('#c0702e'), gd = mat('#3a2412');
    guitar = new THREE.Group(); guitar.position.set(0.05, 0.72, 0.66); guitar.rotation.set(0, 0, 0.95);
    const b1 = mesh(new THREE.CylinderGeometry(0.36, 0.36, 0.14, 12), gw, 0, -0.2, 0); b1.rotation.x = Math.PI / 2;
    const b2 = mesh(new THREE.CylinderGeometry(0.27, 0.27, 0.14, 12), gw, 0, 0.2, 0); b2.rotation.x = Math.PI / 2;
    const hole = mesh(new THREE.CircleGeometry(0.09, 10), mat('#1a0f08'), 0, 0.04, 0.075, false);
    guitar.add(b1, b2, hole, mesh(new THREE.BoxGeometry(0.1, 0.9, 0.06), gd, 0, 0.82, 0.02), mesh(new THREE.BoxGeometry(0.15, 0.22, 0.06), gd, 0, 1.36, 0.02));
    g.add(guitar);
  }
  const tears = [];
  for (const s of [-1, 1]) {
    const tr = mesh(new THREE.SphereGeometry(0.05, 8, 6), new THREE.MeshStandardMaterial({ color: '#7cc8ff', emissive: '#1a5a9a', roughness: 0.1 }), s * 0.25, -0.1, 0.6, false);
    tr.scale.set(1, 1.5, 0.7); tr.visible = false; head.add(tr); tears.push(tr);
  }
  g.traverse(m => { if (m.isMesh) m.castShadow = true; });
  return { group: g, head, arms, eyes, lids, pupils, brows, mouth, mouthIn, teeth, smile, body, tears, guitar, skinMat: skin, skinBase: skin.color.clone(), seed: hash(o.shirt.length + (o.seed || 0)) * 10 };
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
  if (mood === 'sad' || mood === 'cry') { lid = -0.8; browY = 0.36; browR = -0.32; pupS = 1.05; hx += 0.12; }
  if (mood === 'sleep') { lid = 0.2; browY = 0.29; hx += 0.28; hz += Math.sin(t * 0.8) * 0.07; }
  if (mood === 'cry') { hz += Math.sin(t * 7) * 0.03; }
  c.head.rotation.set(hx, hy, hz);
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
  if (mood === 'sleep') open = 0.4 + Math.sin(t * 2) * 0.1;
  const frown = (mood === 'sad' || mood === 'cry') && !talking;
  const showSmile = ((mood === 'happy' || mood === 'smug') && !talking) || frown;
  c.smile.rotation.z = frown ? 0 : Math.PI; c.smile.position.y = frown ? -0.07 : 0.03;
  c.tears.forEach((tr, i) => {
    tr.visible = mood === 'cry';
    const k = (t * 1.1 + i * 0.45) % 1;
    tr.position.y = -0.08 - k * 0.55; tr.position.z = 0.6 - k * 0.08;
  });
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
  if (gesture === 'hold') { rx = -1.7; rz = -0.3; }
  if (gesture === 'bike') { lx = -1.15; rx = -1.15; lz = -0.15; rz = 0.15; }
  if (gesture === 'guitar') { lx = -1.0; lz = -0.75; rx = -0.55 + Math.sin(t * 11) * 0.18; rz = 0.55; }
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
  const lap = new THREE.Group(); lap.name = 'laptop'; lap.position.set(0, 1.21, 1.15); lap.rotation.y = Math.PI;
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


// ================= "U MOM GRADU" – nove scene =================
const glowM = c => new THREE.MeshBasicMaterial({ color: c });
function brickTex(c1 = '#a04a30', c2 = '#82392a') {
  const t = canvasTex(256, 256, (x, w, h) => {
    x.fillStyle = '#d6c4ae'; x.fillRect(0, 0, w, h);
    for (let r = 0; r < 8; r++) for (let k = 0; k < 6; k++) { x.fillStyle = hash(r * 7 + k) > 0.5 ? c1 : c2; x.fillRect(k * 52 - (r % 2) * 26 + 2, r * 32 + 2, 48, 28); }
  });
  t.wrapS = t.wrapT = THREE.RepeatWrapping; return t;
}
function nightSky(extra) {
  return skyTex([[0, '#05071c'], [0.55, '#141a4a'], [1, '#2a2466']], (x, w, h) => {
    for (let i = 0; i < 260; i++) { x.fillStyle = `rgba(255,255,255,${0.3 + hash(i + 3) * 0.7})`; const s = 1 + hash(i + 9) * 2.5; x.fillRect(hash(i) * w, hash(i + 1) * h * 0.75, s, s); }
    x.fillStyle = '#fff6d8'; x.beginPath(); x.arc(w * 0.78, h * 0.2, 46, 0, 7); x.fill();
    x.fillStyle = 'rgba(255,246,216,.15)'; x.beginPath(); x.arc(w * 0.78, h * 0.2, 90, 0, 7); x.fill();
    if (extra) extra(x, w, h);
  });
}
function makeSnow(n, w, h, d, cx = 0, cz = 0) {
  const pos = new Float32Array(n * 3);
  const geo = new THREE.BufferGeometry(); geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  const pts = new THREE.Points(geo, new THREE.PointsMaterial({ color: '#ffffff', size: 0.06, transparent: true, opacity: 0.95, fog: false }));
  pts.userData = { n, w, h, d, cx, cz }; pts.frustumCulled = false;
  return pts;
}
function animSnow(p, t) {
  const { n, w, h, d, cx, cz } = p.userData, a = p.geometry.attributes.position;
  for (let i = 0; i < n; i++) {
    const y = h - ((t * (0.5 + hash(i) * 0.6) + hash(i + 3) * h) % h);
    a.setXYZ(i, cx + (hash(i + 5) - 0.5) * w + Math.sin(t * 0.8 + i) * 0.12, y, cz + (hash(i + 7) - 0.5) * d);
  }
  a.needsUpdate = true;
}
const winLit = () => new THREE.MeshStandardMaterial({ color: '#ffe7a3', emissive: '#ffc35a', emissiveIntensity: 1, roughness: 0.4 });
function makeHouse(g, x, z, w, h, wall, roof, wins) {
  const hg = new THREE.Group(); hg.position.set(x, 0, z); g.add(hg);
  hg.add(mesh(new THREE.BoxGeometry(w, h, 2.2), mat(wall), 0, h / 2, 0));
  const rf = mesh(new THREE.ConeGeometry(w * 0.76, 1.3, 4), mat(roof), 0, h + 0.65, 0); rf.rotation.y = Math.PI / 4; rf.scale.set(1, 1, 2.4 / (w * 1.07)); hg.add(rf);
  for (let r = 0; r < 2; r++) for (let k = 0; k < 2; k++) {
    if (r === 0 && k === 0) continue;
    const m = winLit(); wins.push(m);
    hg.add(mesh(new THREE.PlaneGeometry(0.55, 0.62), m, (k - 0.5) * w * 0.5, h * 0.3 + r * h * 0.4, 1.11, false));
    hg.add(mesh(new THREE.BoxGeometry(0.65, 0.07, 0.1), mat('#f4f4f4'), (k - 0.5) * w * 0.5, h * 0.3 + r * h * 0.4 - 0.34, 1.12, false));
  }
  hg.add(mesh(new THREE.BoxGeometry(0.6, 1.05, 0.1), mat('#5a3a24'), -w * 0.25, 0.52, 1.12));
  return hg;
}
function makeTree(g, x, z, s = 1) {
  const tg = new THREE.Group(); tg.position.set(x, 0, z); tg.scale.setScalar(s); g.add(tg);
  tg.add(mesh(new THREE.CylinderGeometry(0.12, 0.15, 0.5, 6), mat('#6a4325'), 0, 0.25, 0));
  [[0.95, 1.1, 0.95], [0.75, 0.95, 1.6], [0.52, 0.8, 2.2]].forEach(([r, h, y]) => tg.add(mesh(new THREE.ConeGeometry(r, h, 7), mat('#1f7a3c'), 0, y, 0)));
  tg.add(mesh(new THREE.OctahedronGeometry(0.17, 0), glowM('#ffd23f'), 0, 2.72, 0));
  const orn = [];
  for (let i = 0; i < 14; i++) {
    const a = i * 2.4, y = 0.75 + (i / 14) * 1.6, r = 0.85 - (i / 14) * 0.55;
    const m = mesh(new THREE.SphereGeometry(0.06, 6, 5), glowM(['#ff3b3b', '#ffd23f', '#3fa9ff', '#ff6fd8'][i % 4]), Math.cos(a) * r, y, Math.sin(a) * r, false);
    tg.add(m); orn.push(m);
  }
  tg.userData.orn = orn; return tg;
}
function stringLights(g, x0, x1, y, z, n = 26) {
  const arr = [];
  for (let i = 0; i <= n; i++) {
    const k = i / n, x = x0 + (x1 - x0) * k, yy = y - Math.sin(k * Math.PI * 4) ** 2 * 0.3;
    const m = mesh(new THREE.SphereGeometry(0.07, 6, 5), glowM('#ffffff'), x, yy, z, false); g.add(m); arr.push(m);
  }
  return arr;
}
const LIGHT_COLS = ['#ff3b3b', '#ffd23f', '#3fe07a', '#3fa9ff', '#ff6fd8'];
function blinkLights(arr, t) { arr.forEach((m, i) => m.material.color.set(LIGHT_COLS[(i + Math.floor(t * 2.5)) % LIGHT_COLS.length])); }
function makePalm(g, x, z) {
  const palm = new THREE.Group(); palm.position.set(x, 0, z);
  for (let i = 0; i < 7; i++) { const sg = mesh(new THREE.CylinderGeometry(0.11, 0.14, 0.55, 6), mat(i % 2 ? '#8a5a2b' : '#7a4f25'), Math.sin(i * 0.25) * 0.25, 0.28 + i * 0.52, 0); sg.rotation.z = -0.06 * i; palm.add(sg); }
  for (let i = 0; i < 7; i++) {
    const lf = mesh(new THREE.ConeGeometry(0.22, 1.7, 4), mat(i % 2 ? '#2f9e44' : '#37b24d'), 0, 0, 0);
    const pv = new THREE.Group(); pv.position.set(0.45, 3.75, 0); pv.rotation.y = i / 7 * Math.PI * 2;
    lf.rotation.z = -1.25; lf.position.set(0.75, -0.25, 0); pv.add(lf); palm.add(pv);
  }
  g.add(palm);
}
function potato(sprout) {
  const p = new THREE.Group();
  const b = mesh(new THREE.IcosahedronGeometry(0.16, 1), mat('#b98a4e')); b.scale.set(1.35, 0.85, 1); p.add(b);
  for (let i = 0; i < 5; i++) p.add(mesh(new THREE.SphereGeometry(0.018, 4, 3), mat('#7a5530'), Math.cos(i * 2.1) * 0.17, Math.sin(i * 1.3) * 0.08, 0.13, false));
  if (sprout) for (let i = 0; i < 3; i++) { const sp = mesh(new THREE.ConeGeometry(0.03, 0.22, 4), mat('#5bd15b'), -0.05 + i * 0.05, 0.2, 0); sp.rotation.z = (i - 1) * 0.5; p.add(sp); }
  return p;
}
function makePot(r = 0.3) {
  const p = new THREE.Group(); const st = mat('#c8ced6', { metalness: 0.7, roughness: 0.3 });
  p.add(mesh(new THREE.CylinderGeometry(r, r * 0.95, r * 0.9, 12), st, 0, r * 0.45, 0));
  p.add(mesh(new THREE.CylinderGeometry(r * 1.04, r * 1.04, 0.04, 12), st, 0, r * 0.92, 0));
  p.add(mesh(new THREE.SphereGeometry(0.05, 6, 5), mat('#222'), 0, r * 0.98, 0));
  for (const s of [-1, 1]) p.add(mesh(new THREE.BoxGeometry(0.14, 0.05, 0.08), mat('#222'), s * r * 1.1, r * 0.7, 0));
  return p;
}

// 9) SNJEŽNA ULICA
{
  const g = new THREE.Group();
  backdrop(g, skyTex([[0, '#6fa6dc'], [0.7, '#cfe3f4'], [1, '#eef6fc']]), -20, 80, 40, 8);
  g.add(mesh(new THREE.PlaneGeometry(60, 40).rotateX(-Math.PI / 2), mat('#eef3f8')));
  g.add(mesh(new THREE.PlaneGeometry(60, 2.2).rotateX(-Math.PI / 2), mat('#a8b0ba'), 0, 0.01, -2.3, false));
  const wins = [];
  [['#e86a5a', -6.2, 3.2], ['#f2c14e', -3.1, 2.7], ['#5aa0e8', 0, 3.4], ['#7bc47f', 3.1, 2.8], ['#c58bd8', 6.2, 3.1]]
    .forEach(([c, x, h], i) => makeHouse(g, x, -4.6 - (i % 2) * 0.3, 2.7, h, c, '#f4f7fb', wins));
  const tree = makeTree(g, 2.5, -1.3, 1.05);
  const lights = stringLights(g, -7, 7, 3.9, -3.3, 40);
  for (const x of [-4.2, 4.2]) {
    g.add(mesh(new THREE.CylinderGeometry(0.06, 0.08, 3.6, 6), mat('#2c2c33'), x, 1.8, -2.9));
    g.add(mesh(new THREE.SphereGeometry(0.17, 8, 6), glowM('#ffe9b0'), x, 3.65, -2.9, false));
  }
  for (let i = 0; i < 4; i++) { const sm = mesh(new THREE.IcosahedronGeometry(0.4 + hash(i) * 0.3, 1), mat('#f6f9fc'), -5 + i * 3.3, 0.1, -1.6 + hash(i + 2)); sm.scale.y = 0.4; g.add(sm); }
  const snow = makeSnow(700, 14, 8, 9, 0, 0); g.add(snow);
  g.userData = { bg: '#cfe3f4', fog: ['#dbe8f3', 10, 32], fill: '#ffffff', hemi: 1.7, win: wins, snow };
  anims.xmas = t => { animSnow(snow, t); blinkLights(lights, t); blinkLights(tree.userData.orn, t * 0.7); };
  scenes.xmas = g;
}

// 10) DNEVNA SOBA S KAMINOM
const fireBits = [];
{
  const g = new THREE.Group();
  g.add(mesh(new THREE.PlaneGeometry(20, 20).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ map: floorTex('#8a5a34', '#7a4e2c', 10), roughness: 0.8 })));
  g.add(mesh(new THREE.BoxGeometry(20, 8, 0.3), mat('#a8402c'), 0, 4, -2.6));
  for (let i = -6; i <= 6; i++) g.add(mesh(new THREE.BoxGeometry(0.06, 8, 0.05), mat('#963826'), i * 0.6, 4, -2.44, false));
  const fp = new THREE.Group(); fp.position.set(1.7, 0, -2.05); g.add(fp);
  const bt = brickTex(); bt.repeat.set(2, 2);
  fp.add(mesh(new THREE.BoxGeometry(2.1, 1.9, 0.7), new THREE.MeshStandardMaterial({ map: bt, roughness: 0.9, flatShading: true }), 0, 0.95, 0));
  fp.add(mesh(new THREE.BoxGeometry(1.15, 0.95, 0.72), mat('#120806'), 0, 0.55, 0.02));
  fp.add(mesh(new THREE.BoxGeometry(2.4, 0.14, 0.9), mat('#5a3a22'), 0, 1.95, 0.05));
  [['#ffb020', 0.32, 0.7], ['#ff6a1f', 0.26, 0.55], ['#ffe066', 0.15, 0.4]].forEach(([c, r, h], i) => {
    for (let k = 0; k < 3; k++) { const f = mesh(new THREE.ConeGeometry(r * 0.6, h, 5), glowM(c), (k - 1) * 0.25, 0.1 + h / 2, 0.15 + i * 0.03, false); fp.add(f); fireBits.push(f); }
  });
  const fl = new THREE.PointLight('#ff8a3a', 10, 7); fl.position.set(0, 0.6, 0.8); fp.add(fl); fireBits.light = fl;
  ['#d62e2e', '#1f9e4a', '#ffffff', '#d62e2e'].forEach((c, i) => {
    const st = mesh(new THREE.BoxGeometry(0.24, 0.45, 0.12), mat(c), -0.75 + i * 0.5, 1.65, 0.48); fp.add(st);
    fp.add(mesh(new THREE.BoxGeometry(0.26, 0.1, 0.13), mat('#ffffff'), -0.75 + i * 0.5, 1.86, 0.48, false));
  });
  const pic = canvasTex(256, 200, (x, w, h) => { x.fillStyle = '#f3e6c9'; x.fillRect(0, 0, w, h); x.fillStyle = '#3f6fb0'; x.fillRect(20, 20, w - 40, h - 40); x.fillStyle = '#f4f7fb'; x.beginPath(); x.moveTo(20, h - 20); x.lineTo(110, 70); x.lineTo(200, h - 20); x.fill(); });
  fp.add(mesh(new THREE.BoxGeometry(1.1, 0.85, 0.05), mat('#6a4325'), 0, 2.75, -0.3));
  const pm = new THREE.Mesh(new THREE.PlaneGeometry(0.95, 0.7), new THREE.MeshBasicMaterial({ map: pic })); pm.position.set(0, 2.75, -0.27); fp.add(pm);
  const tree = makeTree(g, -2.3, -1.5, 1.15);
  const couch = new THREE.Group(); couch.position.set(-0.6, 0, -2.0); g.add(couch);
  couch.add(mesh(new THREE.BoxGeometry(2.0, 0.5, 0.8), mat('#2f5f8a'), 0, 0.3, 0));
  couch.add(mesh(new THREE.BoxGeometry(2.0, 0.7, 0.22), mat('#2a5579'), 0, 0.75, -0.3));
  for (const s of [-1, 1]) couch.add(mesh(new THREE.BoxGeometry(0.22, 0.65, 0.8), mat('#2a5579'), s * 1.0, 0.42, 0));
  g.add(mesh(new THREE.CircleGeometry(1.8, 16).rotateX(-Math.PI / 2), mat('#8e1f2b'), 0, 0.012, 0.6, false));
  const lights = stringLights(g, -4, 4, 4.4, -2.4, 26);
  g.userData = { bg: '#3a140c', fog: ['#5a2416', 10, 24], fill: '#ffa060', hemi: 1.35 };
  anims.fireplace = t => {
    fireBits.forEach((f, i) => { f.scale.y = 0.8 + 0.35 * Math.abs(Math.sin(t * (7 + i) + i)); f.scale.x = 0.9 + 0.1 * Math.sin(t * 9 + i); });
    fireBits.light.intensity = 8 + Math.sin(t * 13) * 1.5 + Math.sin(t * 7.3) * 1.2;
    blinkLights(lights, t * 0.6); blinkLights(tree.userData.orn, t * 0.8);
  };
  scenes.fireplace = g;
}

// 11) STREAM SOBA
const streamLeds = [];
{
  const g = new THREE.Group();
  g.add(mesh(new THREE.PlaneGeometry(20, 20).rotateX(-Math.PI / 2), mat('#221a40')));
  g.add(mesh(new THREE.BoxGeometry(20, 8, 0.3), mat('#17112f'), 0, 4, -2.5));
  for (const y of [0.15, 4.3]) { const m = mesh(new THREE.BoxGeometry(12, 0.08, 0.08), glowM('#ff3fb4'), 0, y, -2.3, false); g.add(m); streamLeds.push(m); }
  for (const x of [-2.6, 2.6]) { const m = mesh(new THREE.BoxGeometry(0.08, 4.2, 0.08), glowM('#3fe0ff'), x, 2.2, -2.3, false); g.add(m); streamLeds.push(m); }
  for (const [x, y] of [[-1.7, 2.2], [-1.7, 3.0], [1.7, 2.2], [1.7, 3.0]]) {
    g.add(mesh(new THREE.BoxGeometry(1.2, 0.07, 0.4), mat('#2a2250'), x, y, -2.15));
    for (let k = 0; k < 3; k++) { const c = mesh(new THREE.BoxGeometry(0.18, 0.22 + hash(x * 3 + y + k) * 0.25, 0.18), glowM(['#ff3fb4', '#3fe0ff', '#ffd23f', '#8a5cff'][(k + Math.round(y)) % 4]), x - 0.4 + k * 0.4, y + 0.17, -2.1, false); g.add(c); }
  }
  const live = canvasTex(512, 200, (x, w, h) => { x.fillStyle = '#ff2d55'; x.shadowColor = '#ff2d55'; x.shadowBlur = 30; x.font = '900 130px Inter'; x.textAlign = 'center'; x.fillText('LIVE', w / 2, 150); });
  const lm = new THREE.Mesh(new THREE.PlaneGeometry(1.6, 0.62), new THREE.MeshBasicMaterial({ map: live, transparent: true })); lm.position.set(0, 3.95, -2.33); g.add(lm);
  const chair = new THREE.Group(); chair.position.set(0, 0, -0.75); g.add(chair);
  chair.add(mesh(new THREE.BoxGeometry(1.15, 1.9, 0.3), mat('#151518'), 0, 1.75, 0));
  for (const s of [-1, 1]) chair.add(mesh(new THREE.BoxGeometry(0.16, 1.7, 0.32), mat('#d4163c'), s * 0.42, 1.75, 0.01));
  chair.add(mesh(new THREE.BoxGeometry(0.75, 0.35, 0.32), mat('#d4163c'), 0, 2.55, 0.01));
  g.add(mesh(new THREE.BoxGeometry(3.4, 0.1, 1.1), mat('#121216'), 0, 1.1, 1.05));
  for (const x of [-1.6, 1.6]) g.add(mesh(new THREE.BoxGeometry(0.08, 1.1, 1.0), mat('#121216'), x, 0.55, 1.05));
  const kb = mesh(new THREE.BoxGeometry(1.1, 0.05, 0.35), glowM('#8a5cff'), 0, 1.18, 0.95, false); g.add(kb); streamLeds.push(kb);
  g.add(mesh(new THREE.BoxGeometry(0.05, 0.7, 0.05), mat('#222'), 1.0, 1.5, 0.9));
  const mic = mesh(new THREE.CylinderGeometry(0.1, 0.1, 0.32, 10), mat('#1a1a1f', { metalness: 0.5 }), 0.85, 1.85, 0.8); mic.rotation.z = 0.5; g.add(mic);
  g.add(mesh(new THREE.CylinderGeometry(0.12, 0.09, 0.22, 10), mat('#ffd23f'), -1.1, 1.26, 0.85));
  g.userData = { bg: '#0c0820', fog: ['#1a1240', 8, 20], fill: '#c06bff', hemi: 1.25 };
  anims.stream = t => streamLeds.forEach((m, i) => m.material.color.setHSL(((t * 0.08 + i * 0.13) % 1), 0.9, 0.6));
  scenes.stream = g;
}

// 12) PODRUM S KRUMPIRIMA
const potatoes = [];
{
  const g = new THREE.Group();
  const conc = canvasTex(256, 256, (x, w, h) => { x.fillStyle = '#6b6c72'; x.fillRect(0, 0, w, h); for (let i = 0; i < 500; i++) { x.fillStyle = `rgba(${hash(i) > 0.5 ? '255,255,255' : '0,0,0'},.06)`; x.fillRect(hash(i + 1) * w, hash(i + 2) * h, 3 + hash(i) * 8, 3 + hash(i + 4) * 8); } });
  g.add(mesh(new THREE.PlaneGeometry(20, 20).rotateX(-Math.PI / 2), mat('#3d3e44')));
  g.add(mesh(new THREE.BoxGeometry(20, 8, 0.3), new THREE.MeshStandardMaterial({ map: conc, roughness: 1 }), 0, 4, -2.5));
  const wood = mat('#8a6238');
  for (const x of [-1.55, 1.55]) g.add(mesh(new THREE.BoxGeometry(0.1, 3.2, 0.5), wood, x, 1.6, -2.0));
  [0.9, 1.75, 2.6].forEach(y => g.add(mesh(new THREE.BoxGeometry(3.2, 0.08, 0.55), wood, 0, y, -2.0)));
  for (let i = 0; i < 16; i++) {
    const row = Math.floor(i / 6), k = i % 6;
    const p = potato(i === 0); p.position.set(-1.25 + k * 0.5 + hash(i) * 0.08, [0.98, 1.83, 2.68][row] + 0.12, -1.9 + hash(i + 4) * 0.1);
    p.rotation.y = hash(i + 9) * 3; g.add(p); potatoes.push(p);
  }
  const zl = canvasTex(256, 80, (x, w, h) => { x.fillStyle = '#fff'; x.fillRect(0, 0, w, h); x.fillStyle = '#111'; x.font = '900 46px Inter'; x.textAlign = 'center'; x.fillText('ZDRAVKO', w / 2, 58); });
  const zm = new THREE.Mesh(new THREE.PlaneGeometry(0.5, 0.16), new THREE.MeshBasicMaterial({ map: zl })); zm.position.set(-1.25, 0.82, -1.7); g.add(zm);
  g.add(mesh(new THREE.BoxGeometry(0.9, 0.7, 0.7), mat('#b08a5a'), -2.6, 0.35, -1.6));
  g.add(mesh(new THREE.BoxGeometry(0.7, 0.55, 0.6), mat('#a07a4a'), -2.5, 0.98, -1.6));
  g.add(mesh(new THREE.CylinderGeometry(0.01, 0.01, 1.2), mat('#111'), 0, 4.4, 0.3));
  g.add(mesh(new THREE.SphereGeometry(0.13, 8, 6), glowM('#ffe2a0'), 0, 3.75, 0.3, false));
  const bl = new THREE.PointLight('#ffd08a', 7, 9); bl.position.set(0, 3.6, 0.3); g.add(bl);
  g.userData = { bg: '#1b1b20', fog: ['#2a2a30', 8, 18], fill: '#ffcf8a', hemi: 1.05 };
  scenes.basement = g;
}

// 13) KROV, NOĆ, SAONICE
const sleigh = new THREE.Group();
const sleighLeds = [];
{
  const g = new THREE.Group();
  backdrop(g, nightSky(), -25, 90, 50, 8);
  g.add(mesh(new THREE.BoxGeometry(12, 0.3, 7), mat('#f2f5fa'), 0, -0.15, 0.5));
  g.add(mesh(new THREE.BoxGeometry(12.2, 0.4, 0.3), mat('#7a2a22'), 0, -0.3, 4.0));
  const ch = mesh(new THREE.BoxGeometry(0.8, 1.6, 0.8), new THREE.MeshStandardMaterial({ map: brickTex(), flatShading: true }), 1.9, 0.8, -1.2); g.add(ch);
  g.add(mesh(new THREE.BoxGeometry(0.95, 0.12, 0.95), mat('#f2f5fa'), 1.9, 1.65, -1.2));
  const wins = [];
  for (let i = 0; i < 6; i++) makeHouse(g, -10 + i * 4, -9, 3, 3 + hash(i) * 1.5, ['#2b2f4a', '#33304f', '#2a3a4f'][i % 3], '#e8eef8', wins).position.y = -3.2;
  // saonice
  const red = mat('#c8202a'), goldM = gold();
  sleigh.add(mesh(new THREE.BoxGeometry(1.5, 0.55, 0.8), red, 0, 0.55, 0));
  sleigh.add(mesh(new THREE.BoxGeometry(0.35, 0.65, 0.8), red, -0.6, 1.05, 0));
  sleigh.add(mesh(new THREE.BoxGeometry(1.52, 0.06, 0.82), goldM, 0, 0.84, 0));
  for (const z of [-0.36, 0.36]) {
    sleigh.add(mesh(new THREE.BoxGeometry(1.9, 0.06, 0.06), goldM, 0.1, 0.12, z));
    const curl = mesh(new THREE.TorusGeometry(0.16, 0.03, 5, 10, Math.PI * 1.3), goldM, 1.05, 0.28, z); curl.rotation.z = -1.2; sleigh.add(curl);
  }
  const gift = mesh(new THREE.BoxGeometry(0.45, 0.45, 0.45), mat('#2f7cf6'), -0.2, 1.05, 0); sleigh.add(gift);
  const deer = (x) => {
    const d = new THREE.Group(); d.position.set(x, 0, 0); const br = mat('#8a5a34');
    d.add(mesh(new THREE.BoxGeometry(0.85, 0.42, 0.34), br, 0, 0.75, 0));
    for (const [lx, lz] of [[0.3, 0.12], [0.3, -0.12], [-0.3, 0.12], [-0.3, -0.12]]) d.add(mesh(new THREE.BoxGeometry(0.08, 0.55, 0.08), br, lx, 0.3, lz));
    d.add(mesh(new THREE.BoxGeometry(0.16, 0.45, 0.16), br, 0.42, 1.05, 0));
    d.add(mesh(new THREE.BoxGeometry(0.32, 0.22, 0.22), br, 0.55, 1.28, 0));
    d.add(mesh(new THREE.SphereGeometry(0.07, 6, 5), glowM('#ff2020'), 0.73, 1.26, 0, false));
    for (const s of [-1, 1]) { const a = mesh(new THREE.ConeGeometry(0.03, 0.35, 4), mat('#e8d6b0'), 0.48, 1.52, s * 0.1); a.rotation.z = 0.4; a.rotation.x = s * 0.4; d.add(a); }
    return d;
  };
  sleigh.add(deer(1.9), deer(3.1));
  for (let i = 0; i < 18; i++) { const m = mesh(new THREE.SphereGeometry(0.05, 5, 4), glowM('#fff'), -0.75 + (i % 9) * 0.19, 0.86, i < 9 ? 0.42 : -0.42, false); sleigh.add(m); sleighLeds.push(m); }
  const spk = mesh(new THREE.BoxGeometry(0.4, 0.5, 0.35), mat('#111'), -0.6, 1.62, 0); sleigh.add(spk);
  sleigh.add(mesh(new THREE.CylinderGeometry(0.12, 0.12, 0.02, 10), mat('#444'), -0.6, 1.62, 0.18).rotateX(Math.PI / 2));
  sleigh.scale.setScalar(1.1);
  g.add(sleigh);
  const snow = makeSnow(500, 14, 9, 9, 0, 0); g.add(snow);
  g.userData = { bg: '#070b22', fog: ['#0e1436', 14, 45], fill: '#9fb4ff', hemi: 1.0, snow };
  anims.roof = t => { animSnow(snow, t); blinkLights(sleighLeds, t * 2); };
  scenes.roof = g;
}

// 14) HVAR – plaža
{
  const g = new THREE.Group();
  backdrop(g, skyTex([[0, '#2f80d8'], [0.55, '#8fcdf4'], [0.66, '#e3f4ff'], [1, '#e3f4ff']], (x, w, h) => {
    x.fillStyle = '#fff7cf'; x.beginPath(); x.arc(w * 0.25, h * 0.25, 60, 0, 7); x.fill();
  }), -45, 140, 80, 8);
  const seaTex = canvasTex(512, 512, (x, w, h) => {
    x.fillStyle = '#1f8fc4'; x.fillRect(0, 0, w, h);
    for (let i = 0; i < 300; i++) { x.fillStyle = hash(i) > 0.5 ? 'rgba(255,255,255,.35)' : 'rgba(8,60,110,.35)'; x.fillRect(hash(i + 1) * w, hash(i + 2) * h, 16 + hash(i + 3) * 40, 3); }
  });
  seaTex.wrapS = seaTex.wrapT = THREE.RepeatWrapping; seaTex.repeat.set(14, 14);
  g.add(mesh(new THREE.PlaneGeometry(140, 140).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ map: seaTex, roughness: 0.2, metalness: 0.2 }), 0, -0.05, -72, false));
  g.add(mesh(new THREE.PlaneGeometry(40, 8).rotateX(-Math.PI / 2), mat('#f1dca6'), 0, 0, 1.5));
  for (let i = 0; i < 4; i++) g.add(mesh(new THREE.ConeGeometry(3 + hash(i) * 4, 2 + hash(i + 2) * 2.5, 6), mat('#3d7a4f'), -22 + i * 14, -0.6, -36, false));
  makePalm(g, 2.6, -1.2);
  g.add(mesh(new THREE.BoxGeometry(0.8, 0.12, 1.9), mat('#ffffff'), -2.2, 0.35, -0.6));
  const back = mesh(new THREE.BoxGeometry(0.8, 0.12, 0.8), mat('#ffffff'), -2.2, 0.65, -1.55); back.rotation.x = 0.9; g.add(back);
  g.add(mesh(new THREE.CylinderGeometry(0.03, 0.03, 2.6, 6), mat('#ddd'), -1.4, 1.3, -1.0));
  const um = mesh(new THREE.ConeGeometry(1.2, 0.5, 8), mat('#ff5a3c'), -1.4, 2.55, -1.0); g.add(um);
  const sign = canvasTex(512, 220, (x, w, h) => { x.fillStyle = '#8a5a2b'; x.fillRect(0, 0, w, h); x.strokeStyle = '#5a3a1a'; x.lineWidth = 12; x.strokeRect(6, 6, w - 12, h - 12); x.fillStyle = '#fff'; x.font = '900 140px Inter'; x.textAlign = 'center'; x.fillText('HVAR', w / 2, 165); });
  const sm = new THREE.Mesh(new THREE.PlaneGeometry(1.6, 0.68), new THREE.MeshStandardMaterial({ map: sign })); sm.position.set(-2.6, 2.4, -2.2); g.add(sm);
  for (const x of [-3.2, -2.0]) g.add(mesh(new THREE.BoxGeometry(0.1, 2.2, 0.1), mat('#6a4325'), x, 1.1, -2.25));
  const cocktail = new THREE.Group(); cocktail.position.set(-2.2, 0.42, 0.2);
  cocktail.add(mesh(new THREE.CylinderGeometry(0.1, 0.05, 0.25, 8), new THREE.MeshStandardMaterial({ color: '#ff9a3c', transparent: true, opacity: 0.85 }), 0, 0.13, 0));
  g.add(cocktail);
  g.userData = { bg: '#8fcdf4', fog: ['#cfe8f7', 20, 80], fill: '#fff0c0', hemi: 1.75 };
  anims.beach = t => seaTex.offset.set(t * 0.02, t * 0.04);
  scenes.beach = g;
}

// 15/16) GRAD – noću i danju
function buildTown(day) {
  const g = new THREE.Group();
  backdrop(g, day ? skyTex([[0, '#4f95dc'], [0.7, '#bfe0f7'], [1, '#e8f4fc']], (x, w, h) => { x.fillStyle = '#fff6c8'; x.beginPath(); x.arc(w * 0.8, h * 0.18, 55, 0, 7); x.fill(); for (let i = 0; i < 5; i++) { x.fillStyle = 'rgba(255,255,255,.85)'; x.beginPath(); x.ellipse(hash(i) * w, 120 + hash(i + 3) * 200, 90, 30, 0, 0, 7); x.fill(); } }) : nightSky(), -22, 90, 45, 8);
  g.add(mesh(new THREE.PlaneGeometry(60, 40).rotateX(-Math.PI / 2), mat(day ? '#7cc46a' : '#28402a')));
  g.add(mesh(new THREE.PlaneGeometry(60, 3.2).rotateX(-Math.PI / 2), mat(day ? '#5e626c' : '#2a2c33'), 0, 0.01, 0.6, false));
  for (let i = 0; i < 12; i++) g.add(mesh(new THREE.PlaneGeometry(0.9, 0.12).rotateX(-Math.PI / 2), mat('#e9e9e9'), -11 + i * 2, 0.02, 0.6, false));
  g.add(mesh(new THREE.PlaneGeometry(60, 1.4).rotateX(-Math.PI / 2), mat(day ? '#c9c4bb' : '#55524c'), 0, 0.015, -1.6, false));
  const wins = [];
  [['#e8a35a', -6.4, 3.3], ['#d9d2c4', -3.2, 2.9], ['#8fb8de', 0, 3.6], ['#e57f6e', 3.2, 3.0], ['#b6d98f', 6.4, 3.2]]
    .forEach(([c, x, h], i) => makeHouse(g, x, -4.2 - (i % 2) * 0.3, 2.8, h, c, day ? '#b8492f' : '#6a2a22', wins));
  const bulbs = [];
  for (const x of [-4.6, 4.6]) {
    g.add(mesh(new THREE.CylinderGeometry(0.06, 0.08, 3.8, 6), mat('#2c2c33'), x, 1.9, -1.4));
    g.add(mesh(new THREE.BoxGeometry(0.7, 0.08, 0.15), mat('#2c2c33'), x + 0.3, 3.8, -1.4));
    const b = mesh(new THREE.SphereGeometry(0.16, 8, 6), glowM('#ffe9b0'), x + 0.6, 3.68, -1.4, false); g.add(b); bulbs.push(b);
  }
  if (!day) { const ll = new THREE.PointLight('#ffd08a', 6, 9); ll.position.set(0, 3.5, 0.5); g.add(ll); bulbs.light = ll; }
  makeTree(g, -2.6, -2.4, 0.9).userData.orn.forEach(o => o.visible = false);
  g.userData = day ? { bg: '#bfe0f7', fog: ['#d5e9f6', 14, 40], fill: '#ffffff', hemi: 1.75, win: wins, bulbs, dayWin: true }
    : { bg: '#0a0f2c', fog: ['#121838', 12, 36], fill: '#ffcf8a', hemi: 1.05, win: wins, bulbs };
  return g;
}
scenes.townNight = buildTown(false);
scenes.townDay = buildTown(true);

// 17) BAKINA KUHINJA
const food = {};
let candleLight = null;
{
  const g = new THREE.Group();
  g.add(mesh(new THREE.PlaneGeometry(20, 20).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ map: floorTex('#d9cbb3', '#b59f80', 10), roughness: 0.8 })));
  g.add(mesh(new THREE.BoxGeometry(20, 8, 0.3), mat('#f1dfb8'), 0, 4, -2.5));
  const tiles = canvasTex(256, 256, (x, w, h) => { for (let i = 0; i < 8; i++) for (let j = 0; j < 8; j++) { x.fillStyle = (i + j) % 2 ? '#ffffff' : '#9cc3e6'; x.fillRect(i * 32, j * 32, 32, 32); } });
  tiles.wrapS = tiles.wrapT = THREE.RepeatWrapping; tiles.repeat.set(12, 1);
  g.add(mesh(new THREE.BoxGeometry(20, 1.7, 0.32), new THREE.MeshStandardMaterial({ map: tiles, roughness: 0.5 }), 0, 1.25, -2.48));
  for (let i = 0; i < 4; i++) {
    g.add(mesh(new THREE.BoxGeometry(1.0, 0.9, 0.5), mat('#c48a52'), -2.7 + i * 1.05 + (i > 1 ? 2.2 : 0), 3.4, -2.2));
  }
  const stove = new THREE.Group(); stove.position.set(1.9, 0, -2.0); g.add(stove);
  stove.add(mesh(new THREE.BoxGeometry(1.0, 1.0, 0.75), mat('#f4f4f4'), 0, 0.5, 0));
  stove.add(mesh(new THREE.BoxGeometry(1.0, 0.04, 0.75), mat('#222'), 0, 1.02, 0));
  stove.add(mesh(new THREE.BoxGeometry(0.75, 0.45, 0.02), mat('#333'), 0, 0.5, 0.38));
  const big = makePot(0.32); big.position.set(0, 1.04, 0); stove.add(big);
  const win = canvasTex(256, 256, (x, w, h) => { const gr = x.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, '#7fbaf0'); gr.addColorStop(1, '#d6ecfb'); x.fillStyle = gr; x.fillRect(0, 0, w, h); x.fillStyle = '#6fb35a'; x.fillRect(0, h * 0.75, w, h); });
  const wm = new THREE.Mesh(new THREE.PlaneGeometry(1.3, 1.1), new THREE.MeshBasicMaterial({ map: win })); wm.position.set(-1.5, 2.85, -2.33); g.add(wm);
  g.add(mesh(new THREE.BoxGeometry(1.45, 0.08, 0.1), mat('#fff'), -1.5, 2.3, -2.3)); g.add(mesh(new THREE.BoxGeometry(0.07, 1.1, 0.1), mat('#fff'), -1.5, 2.85, -2.3));
  const cur = canvasTex(64, 64, (x, w, h) => { for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) { x.fillStyle = (i + j) % 2 ? '#fff' : '#e04848'; x.fillRect(i * 16, j * 16, 16, 16); } });
  for (const s of [-1, 1]) g.add(mesh(new THREE.BoxGeometry(0.35, 1.25, 0.05), new THREE.MeshStandardMaterial({ map: cur }), -1.5 + s * 0.78, 2.85, -2.28));
  const clk = mesh(new THREE.CylinderGeometry(0.3, 0.3, 0.06, 16), mat('#fff'), 0.35, 3.4, -2.3); clk.rotation.x = Math.PI / 2; g.add(clk);
  g.add(mesh(new THREE.BoxGeometry(0.03, 0.2, 0.02), mat('#111'), 0.35, 3.47, -2.25, false));
  // stol
  const cloth = canvasTex(256, 256, (x, w, h) => { for (let i = 0; i < 8; i++) for (let j = 0; j < 8; j++) { x.fillStyle = (i + j) % 2 ? '#ffffff' : '#d93b3b'; x.fillRect(i * 32, j * 32, 32, 32); } });
  g.add(mesh(new THREE.BoxGeometry(3.3, 0.08, 1.25), new THREE.MeshStandardMaterial({ map: cloth, roughness: 0.9 }), 0, 1.05, 1.0));
  for (const x of [-1.5, 1.5]) g.add(mesh(new THREE.BoxGeometry(0.1, 1.05, 0.1), mat('#7a5230'), x, 0.52, 1.45));
  const plate = () => mesh(new THREE.CylinderGeometry(0.34, 0.28, 0.05, 14), mat('#ffffff'), 0, 0.03, 0);
  const at = new THREE.Vector3(0.05, 1.1, 0.95);
  food.juha = new THREE.Group(); food.juha.add(mesh(new THREE.CylinderGeometry(0.3, 0.2, 0.2, 14), mat('#ffffff'), 0, 0.1, 0), mesh(new THREE.CylinderGeometry(0.27, 0.27, 0.02, 14), mat('#e8a83a', { emissive: '#3a2400' }), 0, 0.19, 0));
  food.sarma = new THREE.Group(); food.sarma.add(plate()); for (let i = 0; i < 4; i++) { const s = mesh(new THREE.CylinderGeometry(0.075, 0.075, 0.26, 7), mat('#6f8f3a'), -0.15 + (i % 2) * 0.2, 0.12, -0.08 + Math.floor(i / 2) * 0.16); s.rotation.z = Math.PI / 2; food.sarma.add(s); }
  food.pohano = new THREE.Group(); food.pohano.add(plate()); for (let i = 0; i < 2; i++) { const s = mesh(new THREE.BoxGeometry(0.4, 0.05, 0.26), mat('#d9a03a'), -0.04 + i * 0.08, 0.09 + i * 0.05, -0.04 + i * 0.08); s.rotation.y = i * 0.6; food.pohano.add(s); }
  food.kolac = new THREE.Group(); food.kolac.add(plate()); [['#6b3a1e', 0.08], ['#f6e9d0', 0.16], ['#6b3a1e', 0.24]].forEach(([c, y]) => food.kolac.add(mesh(new THREE.BoxGeometry(0.4, 0.08, 0.28), mat(c), 0, y, 0))); food.kolac.add(mesh(new THREE.SphereGeometry(0.05, 6, 5), glowM('#e02020'), 0, 0.33, 0, false));
  food.lonac = makePot(0.26);
  for (const k of Object.keys(food)) { food[k].position.copy(at); food[k].visible = false; g.add(food[k]); }
  const cand = new THREE.Group(); cand.position.set(-1.0, 1.09, 0.85); g.add(cand);
  cand.add(mesh(new THREE.CylinderGeometry(0.05, 0.05, 0.28, 8), mat('#f6f1e4'), 0, 0.14, 0));
  cand.add(mesh(new THREE.ConeGeometry(0.035, 0.1, 6), glowM('#ffcc55'), 0, 0.33, 0, false));
  candleLight = new THREE.PointLight('#ff9d3a', 0, 6); candleLight.position.set(0, 0.5, 0.1); cand.add(candleLight);
  g.userData = { bg: '#5a3a1a', fog: ['#8a6a4a', 10, 24], fill: '#ffd9a0', hemi: 1.55, candle: cand };
  scenes.bakaKitchen = g;
}

// 18) BINA
const stageSpots = []; let stageScreen = null;
{
  const g = new THREE.Group();
  g.add(mesh(new THREE.PlaneGeometry(30, 30).rotateX(-Math.PI / 2), mat('#120a1c')));
  g.add(mesh(new THREE.BoxGeometry(9, 0.3, 5), mat('#3a2a22'), 0, -0.14, 0.3));
  g.add(mesh(new THREE.BoxGeometry(20, 9, 0.3), mat('#140a22'), 0, 4, -2.8));
  const scr = canvasTex(1024, 512, (x, w, h) => { const gr = x.createLinearGradient(0, 0, w, h); gr.addColorStop(0, '#ff2d95'); gr.addColorStop(1, '#5b2dff'); x.fillStyle = gr; x.fillRect(0, 0, w, h); x.fillStyle = '#fff'; x.font = '900 150px Inter'; x.textAlign = 'center'; x.fillText('HUSS HUSS', w / 2, 230); x.fillText('HUSS', w / 2, 400); });
  stageScreen = new THREE.Mesh(new THREE.PlaneGeometry(5.2, 2.6), new THREE.MeshBasicMaterial({ map: scr })); stageScreen.position.set(0, 3.4, -2.6); g.add(stageScreen);
  g.add(mesh(new THREE.BoxGeometry(9, 0.2, 0.2), mat('#555', { metalness: 0.6 }), 0, 5.4, 0));
  [['#ff3fb4', -2.2], ['#3fe0ff', 0], ['#ffd23f', 2.2]].forEach(([c, x]) => {
    const cone = new THREE.Mesh(new THREE.ConeGeometry(1.25, 5.2, 18, 1, true), new THREE.MeshBasicMaterial({ color: c, transparent: true, opacity: 0.16, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide }));
    cone.position.set(x, 2.8, 0.2); g.add(cone); stageSpots.push(cone);
  });
  for (const s of [-1, 1]) { g.add(mesh(new THREE.BoxGeometry(0.9, 1.6, 0.8), mat('#151518'), s * 3.2, 0.8, -0.8)); g.add(mesh(new THREE.CylinderGeometry(0.28, 0.28, 0.05, 12), mat('#333'), s * 3.2, 1.0, -0.38).rotateX(Math.PI / 2)); }
  g.userData = { bg: '#0d0518', fog: ['#1a0b2a', 8, 22], fill: '#ff4fd8', hemi: 1.15 };
  anims.stage = t => stageSpots.forEach((c, i) => { c.rotation.z = Math.sin(t * 1.3 + i * 2) * 0.35; c.material.opacity = 0.12 + 0.06 * Math.abs(Math.sin(t * 3 + i)); });
  scenes.stage = g;
}

// 19) GARAŽA
let garageBulb = null, garageLight = null;
{
  const g = new THREE.Group();
  g.add(mesh(new THREE.PlaneGeometry(20, 20).rotateX(-Math.PI / 2), mat('#8a8d93')));
  g.add(mesh(new THREE.CircleGeometry(0.6, 10).rotateX(-Math.PI / 2), mat('#5a5c60'), -1.8, 0.01, 0.8, false));
  g.add(mesh(new THREE.BoxGeometry(20, 8, 0.3), mat('#7d8590'), 0, 4, -2.5));
  const door = canvasTex(256, 256, (x, w, h) => { for (let i = 0; i < 16; i++) { x.fillStyle = i % 2 ? '#c9ced6' : '#b6bcc5'; x.fillRect(0, i * 16, w, 16); } });
  const dm = new THREE.Mesh(new THREE.PlaneGeometry(3.6, 3.0), new THREE.MeshStandardMaterial({ map: door })); dm.position.set(0.3, 1.5, -2.33); g.add(dm);
  g.add(mesh(new THREE.BoxGeometry(1.6, 1.2, 0.05), mat('#a5774a'), -2.9, 2.6, -2.3));
  for (let i = 0; i < 5; i++) g.add(mesh(new THREE.BoxGeometry(0.08, 0.4 + hash(i) * 0.3, 0.06), mat(['#d62e2e', '#222', '#2f7cf6', '#ffd23f', '#777'][i]), -3.5 + i * 0.3, 2.6, -2.25));
  g.add(mesh(new THREE.CylinderGeometry(0.38, 0.38, 1.1, 12), mat('#2f5fbf'), 2.9, 0.55, -1.5));
  g.add(mesh(new THREE.BoxGeometry(1.6, 0.1, 0.7), mat('#6a4a2a'), -2.8, 1.0, -1.7));
  g.add(mesh(new THREE.CylinderGeometry(0.01, 0.01, 1.4), mat('#111'), 0.7, 4.3, 0.2));
  garageBulb = mesh(new THREE.SphereGeometry(0.15, 8, 6), glowM('#ffe2a0'), 0.7, 3.55, 0.2, false); g.add(garageBulb);
  garageLight = new THREE.PointLight('#ffd08a', 9, 9); garageLight.position.set(0.7, 3.3, 0.4); g.add(garageLight);
  const cable = mesh(new THREE.BoxGeometry(0.03, 3.4, 0.03), mat('#d62e2e'), 0.9, 1.9, 0.1, false); g.add(cable);
  g.userData = { bg: '#22252b', fog: ['#33363d', 8, 20], fill: '#fff0d0', hemi: 1.25 };
  scenes.garage = g;
}

// ---- globalni rekviziti ----
function makeBike(color) {
  const b = new THREE.Group(); const fm = mat(color), tm = mat('#151518');
  const wheels = [];
  for (const x of [-0.62, 0.62]) {
    const w = new THREE.Group(); w.position.set(x, 0.42, 0);
    w.add(mesh(new THREE.TorusGeometry(0.38, 0.045, 6, 18), tm));
    for (let k = 0; k < 3; k++) { const sp = mesh(new THREE.BoxGeometry(0.02, 0.74, 0.02), mat('#cfd3da', { metalness: 0.6 })); sp.rotation.z = k * Math.PI / 3; w.add(sp); }
    b.add(w); wheels.push(w);
  }
  const bar = (x1, y1, x2, y2) => { const dx = x2 - x1, dy = y2 - y1, L = Math.hypot(dx, dy); const m = mesh(new THREE.BoxGeometry(L, 0.07, 0.07), fm, (x1 + x2) / 2, (y1 + y2) / 2, 0); m.rotation.z = Math.atan2(dy, dx); b.add(m); };
  bar(-0.62, 0.42, -0.05, 0.45); bar(-0.05, 0.45, 0.5, 0.95); bar(-0.62, 0.42, -0.15, 0.95); bar(-0.15, 0.95, 0.5, 0.95); bar(0.62, 0.42, 0.5, 0.95); bar(-0.05, 0.45, -0.15, 0.95);
  b.add(mesh(new THREE.BoxGeometry(0.06, 0.25, 0.06), fm, 0.5, 1.07, 0));
  b.add(mesh(new THREE.BoxGeometry(0.06, 0.06, 0.7), tm, 0.5, 1.2, 0));
  b.add(mesh(new THREE.BoxGeometry(0.32, 0.08, 0.18), tm, -0.15, 1.0, 0));
  const crank = new THREE.Group(); crank.position.set(-0.05, 0.45, 0.08); crank.add(mesh(new THREE.BoxGeometry(0.05, 0.36, 0.04), mat('#999'))); b.add(crank);
  b.visible = false; scene.add(b);
  return { group: b, wheels, crank };
}
const bikes = ['#2f7cf6', '#d62e2e', '#19a463', '#ffd23f', '#8a5cff', '#ff8fb1', '#ff7a1a'].map(makeBike);

const cat2 = makeCat(); cat2.group.visible = false; scene.add(cat2.group);
const catTear = mesh(new THREE.SphereGeometry(0.03, 6, 5), new THREE.MeshStandardMaterial({ color: '#7cc8ff', emissive: '#1a5a9a' }), 0.08, 0, 0.17, false); cat2.head.add(catTear);

const gifts = new THREE.Group(); gifts.visible = false; scene.add(gifts);
[['#d62e2e', '#ffd23f'], ['#2f7cf6', '#ffffff'], ['#19a463', '#d62e2e'], ['#ffd23f', '#d62e2e'], ['#8a5cff', '#ffd23f'], ['#ff8fb1', '#ffffff'], ['#ff7a1a', '#19a463']].forEach(([c, r], i) => {
  const s = 0.35 + hash(i + 20) * 0.25, gb = new THREE.Group(); gb.position.set(-3 + i * 1.0, s / 2, 1.9 + hash(i + 30) * 0.5); gb.rotation.y = hash(i) - 0.5;
  gb.add(mesh(new THREE.BoxGeometry(s, s, s), mat(c)), mesh(new THREE.BoxGeometry(s * 1.02, s * 1.02, 0.07), mat(r)), mesh(new THREE.BoxGeometry(0.07, s * 1.02, s * 1.02), mat(r)));
  gifts.add(gb);
});

const confetti = new THREE.Group(); confetti.visible = false; scene.add(confetti);
for (let i = 0; i < 110; i++) confetti.add(new THREE.Mesh(new THREE.PlaneGeometry(0.09, 0.05), new THREE.MeshBasicMaterial({ color: LIGHT_COLS[i % 5], side: THREE.DoubleSide })));

const generator = new THREE.Group(); generator.visible = false; scene.add(generator);
{
  generator.add(mesh(new THREE.BoxGeometry(1.0, 0.75, 0.65), mat('#ffc21a'), 0, 0.45, 0));
  for (const x of [-0.52, 0.52]) generator.add(mesh(new THREE.BoxGeometry(0.06, 0.95, 0.75), mat('#1a1a1f'), x, 0.47, 0));
  generator.add(mesh(new THREE.CylinderGeometry(0.06, 0.06, 0.5, 8), mat('#444'), 0.3, 1.05, -0.15));
  for (let i = 0; i < 6; i++) generator.add(mesh(new THREE.IcosahedronGeometry(0.16, 0), new THREE.MeshStandardMaterial({ color: '#7a7a80', transparent: true, opacity: 0.55 }), 0.3, 1.3, -0.15, false));
}

// rekviziti u ruci
const holdProps = {
  krumpir: potato(false), zdravko: potato(true), lonac: makePot(0.22),
  mikrofon: (() => { const m = new THREE.Group(); m.add(mesh(new THREE.CylinderGeometry(0.05, 0.035, 0.3, 8), gold(), 0, 0, 0)); m.add(mesh(new THREE.SphereGeometry(0.09, 8, 6), gold(), 0, 0.18, 0)); return m; })(),
  popis: (() => { const m = new THREE.Group(); const tx = canvasTex(128, 512, (x, w, h) => { x.fillStyle = '#f6eed8'; x.fillRect(0, 0, w, h); x.fillStyle = '#333'; for (let i = 0; i < 22; i++) x.fillRect(12, 20 + i * 22, 50 + hash(i) * 60, 6); }); m.add(new THREE.Mesh(new THREE.PlaneGeometry(0.3, 1.1), new THREE.MeshBasicMaterial({ map: tx, side: THREE.DoubleSide }))); return m; })(),
};
function makeFries(burnt) {
  const m = new THREE.Group();
  m.add(mesh(new THREE.BoxGeometry(0.28, 0.24, 0.14), mat('#d62e2e'), 0, 0, 0));
  m.add(mesh(new THREE.BoxGeometry(0.14, 0.1, 0.01), mat('#ffd23f'), 0, 0.02, 0.075, false));
  for (let i = 0; i < 9; i++) { const f = mesh(new THREE.BoxGeometry(0.035, 0.24, 0.035), mat(burnt ? '#1c1410' : '#ffc53a'), -0.1 + (i % 5) * 0.05, 0.16 + hash(i) * 0.05, -0.03 + Math.floor(i / 5) * 0.05); f.rotation.z = (hash(i + 3) - 0.5) * 0.4; m.add(f); }
  return m;
}
holdProps.pomfrit = makeFries(false);
holdProps.zagoreno = makeFries(true);
holdProps.ruza = (() => { const m = new THREE.Group(); m.add(mesh(new THREE.CylinderGeometry(0.015, 0.015, 0.5, 5), mat('#2f8f3a'), 0, 0, 0)); const h = mesh(new THREE.IcosahedronGeometry(0.09, 1), mat('#e0102f'), 0, 0.28, 0); h.scale.set(1, 1.2, 1); m.add(h); const l = mesh(new THREE.ConeGeometry(0.04, 0.12, 4), mat('#2f8f3a'), 0.05, 0.05, 0); l.rotation.z = -1; m.add(l); return m; })();
const holdGroup = new THREE.Group(); Object.values(holdProps).forEach(p => { p.visible = false; holdGroup.add(p); });

const CAT2_POS = { townNight: [1.6, 0, 0.9, -1.45], xmas: [-1.4, 0, 1.4, 0.5], beach: [-1.4, 0.4, 0.3, 0.4] };
let prevHoldArm = null;

function extraScene(seg, t, lt, lay, speaker, ud) {
  // mrak (nestanak struje)
  const dark = !!seg.mrak;
  sun.intensity = dark ? 0.45 : 2.4;
  hemi.intensity = ud.hemi * (dark ? 0.42 : 1);
  fill.intensity = dark ? 3 : 8;
  if (ud.win) ud.win.forEach((m, i) => {
    const off = dark || (ud.dayWin && hash(i) > 0.3);
    m.color.set(off ? (ud.dayWin ? '#8fb3d6' : '#1b2238') : '#ffe7a3'); m.emissiveIntensity = off ? 0 : 1;
  });
  if (ud.bulbs) { ud.bulbs.forEach(b => b.material.color.set(dark ? '#2a2a30' : '#ffe9b0')); if (ud.bulbs.light) ud.bulbs.light.intensity = dark ? 0 : 6; }
  if (candleLight) candleLight.intensity = seg.svijeca ? 12 + Math.sin(t * 17) * 2 + Math.sin(t * 7) * 1.5 : 0;
  if (ud.candle) ud.candle.visible = !!seg.svijeca;
  if (seg.scene === 'garage') {
    const on = !!seg.zarulja && !dark;
    garageBulb.material.color.set(on ? '#fff3c0' : (dark ? '#202024' : '#8a8a80'));
    garageLight.intensity = on ? 14 : (dark ? 0 : 4);
    if (!seg.zarulja && !dark) hemi.intensity = ud.hemi * 0.8;
  }
  if (seg.scene === 'stage') {
    stageScreen.material.color.set(dark ? '#111' : '#fff');
    stageSpots.forEach((c, i) => c.visible = !dark || i === 1);
  }
  if (seg.scene === 'room') scenes.room.getObjectByName('laptop').visible = !seg.bezLaptopa;
  // hrana na bakinom stolu
  for (const k of Object.keys(food)) food[k].visible = seg.hrana === k;
  // krumpiri u podrumu
  potatoes.forEach((p, i) => p.visible = i < (seg.krumpiri ?? 16));
  // saonice
  if (seg.scene === 'roof') {
    sleigh.visible = !!seg.saonice;
    if (seg.saonice === 'leti') { const k = (lt * 0.28) % 1; sleigh.position.set(5 - k * 10, 2.7 + Math.sin(lt * 2) * 0.25, -1.5); sleigh.rotation.set(0, Math.PI, 0.12); sleigh.scale.setScalar(1.5); }
    else { sleigh.position.set(-1.7, 0, -2.0); sleigh.rotation.set(0, 0.35, 0); sleigh.scale.setScalar(1.1); }
  }
  // bicikli
  const names = seg.bicikl ? Object.keys(lay) : [];
  bikes.forEach((b, i) => {
    const n = names[i]; b.group.visible = !!n;
    if (!n) return;
    const p = lay[n], c = CHARS[n];
    b.group.position.set(p[0], 0, p[2] + 0.42); b.group.rotation.set(0, 0, 0);
    const sp = seg.spava ? 0 : 1;
    b.wheels.forEach(w => w.rotation.z = -t * 9 * sp); b.crank.rotation.z = -t * 5 * sp;
    if (c) c.group.position.y = (p[1] || 0) + 0.12 + Math.abs(Math.sin(t * 5 * sp + i)) * 0.05 * sp;
  });
  // mačka 2
  const cp = seg.macka2 ? CAT2_POS[seg.scene] : null;
  cat2.group.visible = !!cp;
  if (cp) {
    cat2.group.position.set(cp[0], cp[1], cp[2]); cat2.group.rotation.y = cp[3];
    const sad = seg.macka2 === 'tuzna';
    cat2.head.rotation.set(sad ? 0.35 : Math.sin(t * 0.5) * 0.08, Math.sin(t * 0.7) * (sad ? 0.1 : 0.4), sad ? 0.15 : 0);
    cat2.tail.rotation.x = Math.sin(t * 2) * 0.35;
    cat2.eyes.forEach(e => e.scale.set(1, sad ? 0.5 : ((t % 3.1) < 0.12 ? 0.1 : 1), 1));
    catTear.visible = sad; catTear.position.y = -0.02 - ((t * 1.2) % 1) * 0.2;
  }
  // pokloni, konfeti, agregat
  gifts.visible = !!seg.pokloni;
  confetti.visible = !!seg.konfeti;
  const ref = lay[speaker] || [0, 0, 0];
  if (confetti.visible) confetti.children.forEach((b, i) => {
    const fall = (t * (0.7 + hash(i + 40) * 0.6) + hash(i + 50) * 6) % 6;
    b.position.set(ref[0] + (hash(i) * 2 - 1) * 3, 4.2 - fall, ref[2] + 0.4 + hash(i + 90) * 2.4);
    b.rotation.set(t * (2 + hash(i + 7)) + i, t * 2.4 + i * 0.3, Math.sin(t * 3 + i));
  });
  generator.visible = !!seg.agregat;
  if (generator.visible) {
    generator.position.set(ref[0] + 1.5, Math.abs(Math.sin(t * 40)) * 0.03, ref[2] + 0.5); generator.rotation.y = -0.4;
    generator.children.slice(-6).forEach((s, i) => { const k = (t * 0.9 + i / 6) % 1; s.position.set(0.3 + k * 0.4, 1.3 + k * 1.6, -0.15); s.scale.setScalar(0.6 + k * 1.8); s.material.opacity = 0.6 * (1 - k); });
  }
  // rekvizit u ruci govornika
  const holder = CHARS[seg.drziLik || speaker];
  if (seg.drzi && holder) {
    const arm = holder.arms[1];
    if (prevHoldArm !== arm) { arm.add(holdGroup); prevHoldArm = arm; }
    holdGroup.visible = true; holdGroup.position.set(0, -0.95, 0.12); holdGroup.rotation.set(1.7, 0, 0.3);
    for (const [k, p] of Object.entries(holdProps)) p.visible = k === seg.drzi;
    holdProps.popis.rotation.set(-1.0, 0, 0); holdProps.popis.position.set(0, 0, 0);
  } else holdGroup.visible = false;
}

// ---- overlay: oblačić, chat, traka, efekti ----
const CHAT_USERS = [['kofs_official', '#ff7a1a'], ['zdravko_krumpir', '#c9a46a'], ['baka_1947', '#c58bd8'], ['perica.friteza', '#ffd23f'], ['grse_fan', '#3fe0ff'], ['blood_army', '#ff3b3b'], ['oliver4ever', '#8fd18f'], ['huss_master', '#ff6fd8']];
const CHAT_MIX_EN = ['hush hush hush', 'KAI GOAT', 'bro the lights are out', 'W STREAM', 'HUSS', 'my mom is calling', 'LMAO', 'lets gooo', 'speed asleep again', 'no power here too', 'HUSS HUSS', 'best stream ever'];
const CHAT_MIX = ['huss huss huss', 'PRASE KRALJ', 'j*bote nema struje', 'gdje je svjetlo??', 'HUSS', 'mama me zove', 'LUDILO', 'ajmo ajmo ajmo', 'kofs spava opet', 'friteza ne radi', 'HUSS HUSS', 'najjači stream'];
function extraUI(seg, t, lt) {
  const bub = document.getElementById('bubble');
  if (seg.bubble) {
    bub.classList.remove('hide'); bub.textContent = seg.bubble;
    const a = easeOutBack(clamp(lt / 0.3, 0, 1));
    bub.style.transform = `translateX(-50%) scale(${0.3 + 0.7 * a}) rotate(${Math.sin(t * 9) * 2}deg)`;
    bub.style.top = (seg.bubbleTop || 330) + 'px';
  } else bub.classList.add('hide');

  const chat = document.getElementById('chat');
  if (seg.chat) {
    chat.classList.remove('hide');
    const n = Math.floor(t * 3.2), rows = [];
    for (let i = n - 5; i <= n; i++) {
      const u = CHAT_USERS[Math.abs(i * 7 + 3) % CHAT_USERS.length];
      const MIX = TL.jezik === 'en' ? CHAT_MIX_EN : CHAT_MIX;
      const msg = seg.chat === 'huss' ? (i % 3 ? 'huss huss huss' : 'HUSS HUSS HUSS') : MIX[Math.abs(i * 5 + 1) % MIX.length];
      rows.push(`<div class="m"><b style="color:${u[1]}">${u[0]}</b> ${msg}</div>`);
    }
    chat.querySelector('.msgs').innerHTML = rows.join('');
    chat.querySelector('.vw').textContent = (12840 + Math.floor(t * 37)).toLocaleString(TL.jezik === 'en' ? 'en-US' : 'hr-HR') + (TL.jezik === 'en' ? ' watching' : ' gledatelja');
  } else chat.classList.add('hide');

  const bar = document.getElementById('bar');
  if (seg.bar != null) {
    bar.classList.remove('hide');
    const from = seg.barOd ?? Math.max(0, seg.bar - 0.15);
    const v = lerp(from, seg.bar, ease(clamp(lt / Math.max(1, seg.dur * 0.8), 0, 1)));
    bar.querySelector('.fl').style.width = (v * 100).toFixed(1) + '%';
    bar.querySelector('.lb').innerHTML = `${TL.jezik === 'en' ? 'NEW POWER PLANT' : 'NOVA ELEKTRANA'}: <span class="hl">${Math.round(v * 100)}%</span>`;
  } else bar.classList.add('hide');

  const al = document.getElementById('alarm');
  al.style.opacity = seg.alarm ? (0.12 + 0.18 * (Math.sin(t * 14) > 0 ? 1 : 0)).toFixed(2) : 0;
  const fx = document.getElementById('fx');
  if (seg.fx) {
    const glyph = { note: ['♪', '♫'], zzz: ['Z', 'z'], srce: ['♥', '♥'] }[seg.fx];
    const col = { note: '#ffd23f', zzz: '#ffffff', srce: '#ff4f6d' }[seg.fx];
    fx.innerHTML = Array.from({ length: 7 }, (_, i) => {
      const k = (t * 0.45 + hash(i + 3)) % 1;
      const x = seg.fx === 'zzz' ? 600 + i * 30 + k * 120 : 120 + hash(i) * 840 + Math.sin(t * 2 + i) * 30;
      const y = (seg.fx === 'zzz' ? 700 : 900) - k * 600;
      const s = (seg.fx === 'zzz' ? 60 + i * 14 : 90 + hash(i + 1) * 60);
      return `<span style="left:${x}px;top:${y}px;font-size:${s}px;color:${col};opacity:${Math.min(1, (1 - k) * 2.5)}">${glyph[i % 2]}</span>`;
    }).join('');
  } else fx.innerHTML = '';
}

Object.values(scenes).forEach(s => { s.visible = false; scene.add(s); });

// likovi
const perica = makeChar({ shirt: '#f0b429', apron: '#202024', cap: '#d62e2e', hair: '#3b2416', freckles: true, collar: '#d62e2e' });
const pericaHome = makeChar({ shirt: '#2e6be6', hair: '#3b2416', freckles: true, collar: '#1f4fb0' });
const pericaRich = makeChar({ shirt: '#f7f3ea', hair: '#3b2416', freckles: true, collar: '#ffffff', glasses: true, chain: true, seed: 3 });
const sef = makeChar({ shirt: '#2a2d36', collar: '#ffffff', hair: '#8a8a8a', hairStyle: 'bald', mustache: '#3a2a1e', tie: '#d62e2e', skin: '#e8a98a', skinDark: '#cf8a68', seed: 7 });
const ana = makeChar({ shirt: '#ff8fb1', hair: '#6a2fb8', hairStyle: 'bun', skin: '#f1c3a3', skinDark: '#e0a07c', collar: '#ffffff' });
const kofs = makeChar({ shirt: '#f07c1e', hair: '#2a1a10', hairStyle: 'beanie', beanie: '#1b1b20', beard: { color: '#3a2618' }, collar: '#d8641a', seed: 11 });
const prase = makeChar({ shirt: '#ff6fa8', hair: '#1e140e', hairStyle: 'short', beard: { color: '#24170f' }, headphones: '#1a1a1f', collar: '#e0558e', seed: 13 });
const blood = makeChar({ shirt: '#1c1c22', hair: '#0e0e12', hairStyle: 'long', glasses: true, collar: '#c4161c', seed: 17 });
const grse = makeChar({ shirt: '#f4f4f4', hair: '#20160f', hairStyle: 'capBack', capColor: '#d62e2e', chain: true, beard: { color: '#2a1d14' }, collar: '#dddddd', skin: '#d9a07a', skinDark: '#c0835e', seed: 19 });
const oliver = makeChar({ shirt: '#ffffff', hair: '#b9b9b9', hairStyle: 'short', beard: { color: '#c8c8c8' }, guitar: true, collar: '#e8e8e8', skin: '#d9a07a', skinDark: '#c0835e', seed: 23 });
const djed = makeChar({ shirt: '#d42a2a', hair: '#f2f2f2', hairStyle: 'santa', beard: { color: '#f7f7f7', size: 'big' }, roundGlasses: true, santa: true, collar: '#ffffff', skin: '#f1b9a0', skinDark: '#e0907a', seed: 29 });
const baka = makeChar({ shirt: '#7e4fa8', hair: '#c9c9cf', hairStyle: 'bun', roundGlasses: true, collar: '#f2e6ff', skin: '#f1c3a3', skinDark: '#e0a07c', seed: 31 });
const phoneProp = new THREE.Group();
phoneProp.add(mesh(new THREE.BoxGeometry(0.2, 0.36, 0.03), mat('#111'), 0, 0, 0));
phoneProp.add(mesh(new THREE.PlaneGeometry(0.17, 0.32), new THREE.MeshBasicMaterial({ color: '#7fb0ff' }), 0, 0, -0.017, false).rotateY(Math.PI));
[perica, pericaHome, pericaRich, sef, ana, kofs, prase, blood, grse, oliver, djed, baka].forEach(c => scene.add(c.group));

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
  xmas: { perica: [0, 0, 0.3] }, fireplace: { djed: [0, 0, 0.2] }, stream: { prase: [0, 0, 0.1] }, basement: { perica: [0, 0, 0.2] },
  roof: { djed: [0.4, 0, 0.6] }, beach: { djed: [0, 0, 0.5] }, townNight: { perica: [0, 0, 0.3] }, townDay: { perica: [0, 0, 0.3] },
  bakaKitchen: { baka: [0, 0, 0] }, stage: { grse: [0, 0, 0.3] }, garage: { kofs: [0, 0, 0.2] },
};
// EN verzija: općenite parodijske karikature (Drake, Speed, Kai, MrBeast, Bublé)
const drake = makeChar({ shirt: '#2a2a2e', hair: '#141010', hairStyle: 'short', beard: { color: '#17110d' }, chain: true, collar: '#d4af37', skin: '#9a6644', skinDark: '#7d4f33', seed: 37 });
const speed = makeChar({ shirt: '#c8102e', hair: '#120d0a', hairStyle: 'short', collar: '#0a6b3a', skin: '#7a4a2c', skinDark: '#603820', seed: 41 });
const kai = makeChar({ shirt: '#f2f2f2', hair: '#120d0a', hairStyle: 'beanie', beanie: '#e8e8e8', headphones: '#1a1a1f', collar: '#cfcfcf', skin: '#8a5634', skinDark: '#6d4126', seed: 43 });
const beast = makeChar({ shirt: '#2f80ed', hair: '#4a2f1c', hairStyle: 'short', beard: { color: '#4a2f1c' }, collar: '#1f62c4', seed: 47 });
const buble = makeChar({ shirt: '#1d2540', hair: '#3a2618', hairStyle: 'short', tie: '#b3161c', collar: '#ffffff', seed: 53 });
const CHARS = { perica, pericaHome, pericaRich, sef, ana, kofs, prase, blood, grse, oliver, djed, baka, drake, speed, kai, beast, buble };
[drake, speed, kai, beast, buble].forEach(c => scene.add(c.group));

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
  grupa: [0, 3.0, 14.5, 0, 1.75, 0.3, 42, true],
  macka2: [1.45, 1.05, 3.3, 1.6, 0.55, 0.9, 34, true],
  nebo: [0, 2.2, 9.5, 0, 2.8, -1.5, 46, true],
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
  window.__segTimes = tl.segments.map(s => s.t0 + s.dur * 0.6);
  // zvučni efekti: whoosh na rez, pop na karticu/mobitel, ding na CTA
  const events = [];
  tl.segments.forEach((s, i) => {
    if (i > 0 && s.scene !== tl.segments[i - 1].scene) events.push({ t: s.t0, type: 'whoosh' });
    if (s.card || s.phone || s.big || s.title) events.push({ t: s.t0 + 0.05, type: 'pop' });
    if (s.cta) events.push({ t: s.t0 + 0.6, type: 'ding' });
    s._chunks.forEach(c => { if (c.words.some(w => SWEAR.test(w))) events.push({ t: c.t0, type: 'boom' }); });
    (s._sfx || []).forEach(x => events.push({ t: 0.2 + x.t, type: x.type, vol: 1.0 }));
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
  if (p.type === 'notify') return `<div class="ph-head">${TL.jezik === 'en' ? 'NOTIFICATIONS' : 'OBAVIJESTI'}</div>${(p.items || []).map((it, i) =>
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
  const lay = seg.samo ? { ...seg.likovi } : { ...LAYOUT[seg.scene], ...(seg.likovi || {}) };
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
    const talking = !!activeChunk && speaker === n && !(seg.silent || seg.huss);
    const mood = n === speaker ? (seg.mood || 'neutral') : (seg.otherMood || 'neutral');
    const gest = (n === speaker && (seg.gesture || (seg.drzi ? 'hold' : null))) || (seg.bicikl ? 'bike' : null) || (c.guitar ? 'guitar' : null);
    const mood2 = (seg.moods && seg.moods[n]) || mood;
    animChar(c, t, mood2, talking, gest);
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
  extraScene(seg, t, lt, lay, speaker, ud);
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
    const n = seg.card.of ?? 3, on = seg.card.n || 0;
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

  extraUI(seg, t, lt);
  // bljesak na rezu scene
  const prev = segs[idx - 1];
  const fl = prev && prev.scene !== seg.scene ? clamp(1 - lt / 0.18, 0, 1) * 0.7 : 0;
  ui.flash.style.opacity = fl;
}

window.setup = setup;
window.renderAt = renderAt;
window.__ready = true;
