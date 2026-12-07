#!/usr/bin/env node
// LARP / lifestyle videi: pravi klipovi (auti, putovanja, mačke…) + glas + titlovi + glazba.
//
//   node larp.js skripte/larp1-zivjeti-ovako.json
//   node larp.js skripte/larp1-zivjeti-ovako.json --provjeri     (AI prepiše glas u tekst)
//   node larp.js skripte/larp1-zivjeti-ovako.json --bez-glazbe   (samo glas – pjesmu dodaš u aplikaciji)
//
// Klipovi idu u mapu iz skripte ("klipovi", npr. larp/klipovi). Svaki segment ima "klip" (ime datoteke)
// i po želji "od" (od koje sekunde klipa krenuti). Bilo koji format/orijentacija – sve se izreže na 1080x1920.
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');
const { addVoice, transcribe } = require('./tts');

const ROOT = __dirname;
const FONT = '/usr/share/fonts/opentype/inter/Inter-Black.otf';
const args = process.argv.slice(2);
const scriptPath = args.find(a => a.endsWith('.json'));
if (!scriptPath) { console.error('Upotreba: node larp.js skripte/<skripta>.json [--provjeri]'); process.exit(1); }
const tl = JSON.parse(fs.readFileSync(scriptPath, 'utf8'));
if (args.includes('--bez-glazbe')) delete tl.glazba;   // pjesmu dodaješ u TikToku/Instagramu
const base = path.basename(scriptPath, '.json');
const out = path.join(ROOT, 'out', base + (args.includes('--bez-glazbe') ? '-bez-glazbe' : '') + '.mp4');
const tmp = path.join(ROOT, 'out', '.larp-' + base);
fs.mkdirSync(tmp, { recursive: true });
const FPS = 30, W = 1080, H = 1920, VO = 0.2;

function ff(argv) {
  const r = spawnSync('ffmpeg', ['-y', '-loglevel', 'error', ...argv], { stdio: 'inherit' });
  if (r.status !== 0) throw new Error('ffmpeg nije uspio');
}
const probeDur = f => Number(spawnSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', f]).stdout.toString());
let tf = 0;
function textFile(s) { const f = path.join(tmp, `t${tf++}.txt`); fs.writeFileSync(f, s); return f; }
const esc = p => p.replace(/\\/g, '/').replace(/:/g, '\\:').replace(/'/g, "\\'");

// 1) glas i vremena riječi
const mp3 = addVoice(tl, tl.glas?.ime || 'ZLYZToA7aDsMbHwM9AOr', path.join(ROOT, 'out', '.tts'));
if (args.includes('--provjeri')) console.log('\nAI je čuo:\n' + transcribe(mp3, tl.glas?.jezik || 'hr') + '\n');
const segs = tl.segments;
segs.forEach((s, i) => {
  s.t0 = i === 0 ? 0 : VO + s._words[0].t0 - 0.1;
});
const total = VO + tl._voice.dur + 2.2;
segs.forEach((s, i) => { s.t1 = i < segs.length - 1 ? segs[i + 1].t0 : total; s.dur = s.t1 - s.t0; });
console.log(`Trajanje: ${total.toFixed(1)} s, rezova: ${segs.length}`);

// 2) svaki klip → 1080x1920. "klip" može biti i niz – segment se tada reže na više brzih kadrova.
//    Svaki kadar počinje "udarnim" zumom (punch-in) pa lagano klizi – drži oko na ekranu.
const parts = [], cuts = [];
let pi = 0;
segs.forEach((s, i) => {
  const klipovi = [].concat(s.klip);
  const fok = [].concat(s.fokus ?? 0.5), od = [].concat(s.od ?? 0);
  const n = klipovi.length, step = s.dur / n;
  klipovi.forEach((k, j) => {
    const src = path.resolve(ROOT, tl.klipovi || 'larp/klipovi', k);
    if (!fs.existsSync(src)) throw new Error('Nema klipa: ' + src);
    const t0 = s.t0 + j * step, d = j === n - 1 ? s.t1 - t0 : step;
    if (t0 > 0.01) cuts.push(t0);
    const frames = Math.ceil(d * FPS) + 2;
    const drift = (pi % 2 === 0) ? `+0.06*on/${frames}` : `-0.06*on/${frames}+0.06`;
    const z = `1.03${drift}+0.16*exp(-on/3.5)`;
    const p = path.join(tmp, `seg${pi++}.mp4`);
    ff(['-stream_loop', '-1', '-ss', String(od[j % od.length]), '-i', src, '-t', d.toFixed(3), '-an',
      '-vf', `scale=${W * 1.25}:${H * 1.25}:force_original_aspect_ratio=increase,crop=${W * 1.25}:${H * 1.25}:x='(iw-ow)*${fok[j % fok.length]}':y='(ih-oh)/2',` +
        `zoompan=z='${z}':d=1:x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':s=${W}x${H}:fps=${FPS},` +
        `eq=brightness=-0.02:saturation=1.25:contrast=1.08,unsharp=5:5:0.6,vignette=PI/5,setsar=1`,
      '-r', String(FPS), '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '17', '-pix_fmt', 'yuv420p', p]);
    parts.push(p);
  });
  process.stdout.write(`\rSegment ${i + 1}/${segs.length}   `);
});
console.log(`\nKadrova: ${parts.length}`);

// 3) spajanje + tekst
const list = path.join(tmp, 'list.txt');
fs.writeFileSync(list, parts.map(p => `file '${p}'`).join('\n'));
const joined = path.join(tmp, 'joined.mp4');
ff(['-f', 'concat', '-safe', '0', '-i', list, '-c', 'copy', joined]);

const swear = w => /jeb|kurac|kurc|pičk|pick|sranj|govn|mater/i.test(w);
const swearT = [];
segs.forEach(s => s.text.split(/\s+/).filter(Boolean).forEach((w, i) => {
  if (swear(w)) swearT.push([VO + s._words[i].t0, VO + s._words[i].t1 + 0.1]);
}));
const dt = [];
// trešnja ekrana dok se psuje
if (swearT.length) {
  const on = swearT.map(([a, b]) => `between(t,${a.toFixed(2)},${b.toFixed(2)})`).join('+');
  dt.push(`scale=${W + 48}:${H + 85},crop=${W}:${H}:x='24+gt(${on},0)*18*sin(t*71)':y='42+gt(${on},0)*14*cos(t*83)'`);
}
// kratki bijeli bljesak na svakom rezu
cuts.forEach(c => dt.push(`drawbox=x=0:y=0:w=iw:h=ih:color=white@0.35:t=fill:enable='between(t,${c.toFixed(3)},${(c + 0.05).toFixed(3)})'`));
const draw = (txt, o) => dt.push(`drawtext=fontfile=${FONT}:textfile='${esc(textFile(txt))}':` +
  `fontcolor=${o.color || 'white'}:borderw=${o.border ?? 12}:bordercolor=black:` +
  `fontsize='${o.size}':x=(w-text_w)/2:y=${o.y}:enable='between(t,${o.a.toFixed(3)},${o.b.toFixed(3)})'` +
  (o.shadow === false ? '' : ':shadowcolor=black@0.45:shadowy=8'));

// naslov (hook) na početku
if (tl.naslov) {
  const lines = tl.naslov.split('|');
  lines.forEach((l, i) => draw(l, { size: Math.min(112, Math.round(1650 / l.length)), y: 250 + i * 128, color: i === lines.length - 1 ? '#ffd23f' : 'white', border: 14, a: 0, b: Math.min(segs[0].t1 + (segs[1]?.dur || 0), 4.5) }));
}
// titlovi riječ po riječ
segs.forEach(s => {
  const words = s.text.split(/\s+/).filter(Boolean);
  words.forEach((w, i) => {
    const a = VO + s._words[i].t0;
    const b = i < words.length - 1 ? VO + s._words[i + 1].t0 : VO + s._words[i].t1 + 0.15;
    let shown = w.toUpperCase().replace(/[.,!:;…]+$/, '');
    if (tl.cenzura !== false) shown = shown.replace(/(J)E(B)/g, '$1*$2').replace(/K(U)R(AC|C)/g, 'K*R$2').replace(/P(I|Č)(Č|Ć)?K/g, 'P*$2K').replace(/(SRA)N/g, 'SR*N');
    const S = Math.min(138, Math.round(138 * 10 / Math.max(10, shown.length)));
    const hl = swear(w) ? '#ff5a3c' : (s.hl || []).some(h => h.toLowerCase().replace(/[.,!?:;…]+$/, '') === w.toLowerCase().replace(/[.,!?:;…]+$/, '')) ? '#ffb020' : 'white';
    draw(shown, { size: `if(lt(t-${a.toFixed(3)},0.09),${S}*(0.7+3.4*(t-${a.toFixed(3)})),${S})`, y: 1240, a, b, color: hl });
  });
});
// CTA na kraju
const last = segs[segs.length - 1];
const ca = last.t0 + 0.4;
dt.push(`drawbox=x=150:y=1440:w=780:h=150:color=#ffd23f@1:t=fill:enable='gte(t,${ca.toFixed(3)})'`);
dt.push(`drawbox=x=150:y=1440:w=780:h=150:color=black@1:t=7:enable='gte(t,${ca.toFixed(3)})'`);
draw(tl.ctaTekst || 'NAPIŠI BOT U DM', { size: 72, y: 1480, a: ca, b: total + 1, color: '#111111', border: 0, shadow: false });
if (tl.ctaHandle) draw(tl.ctaHandle, { size: 58, y: 1630, a: ca, b: total + 1 });

const video = path.join(tmp, 'video.mp4');
const filterFile = path.join(tmp, 'filter.txt');
fs.writeFileSync(filterFile, dt.join(',\n'));
ff(['-i', joined, '-filter_script:v', filterFile, '-c:v', 'libx264', '-preset', 'medium', '-crf', '19', '-pix_fmt', 'yuv420p', video]);

// 4) zvuk: glas + glazba + whoosh na rezovima
const sfx = path.join(tmp, 'whoosh.wav');
ff(['-f', 'lavfi', '-i', 'anoisesrc=d=0.4:c=pink:a=0.6', '-af', 'highpass=f=600,lowpass=f=5000,afade=t=in:d=0.15,afade=t=out:st=0.15:d=0.25,volume=0.35', '-ac', '2', '-ar', '44100', sfx]);
const inputs = ['-i', video, '-i', mp3];
const filters = [`[1:a]aformat=sample_rates=44100:channel_layouts=stereo,adelay=${VO * 1000}|${VO * 1000}[v]`];
const labels = ['[v]'];
if (tl.glazba) {
  inputs.push('-stream_loop', '-1', '-i', path.resolve(ROOT, tl.glazba));
  filters.push(`[2:a]aformat=sample_rates=44100:channel_layouts=stereo,atrim=0:${total.toFixed(2)},volume=${tl.glazbaGlasnoca ?? 0.22},afade=t=out:st=${(total - 1.5).toFixed(2)}:d=1.5[m]`);
  labels.push('[m]');
}
const boom = path.join(tmp, 'boom.wav');
ff(['-f', 'lavfi', '-i', "aevalsrc='0.9*sin(2*PI*(55-25*t)*t)*exp(-6*t)':d=0.6:s=44100", '-ac', '2', boom]);
const addSfx = (file, t, lab) => {
  const idx = inputs.filter(x => x === '-i').length;
  inputs.push('-i', file);
  const ms = Math.max(0, Math.round(t * 1000));
  filters.push(`[${idx}:a]adelay=${ms}|${ms}[${lab}]`); labels.push(`[${lab}]`);
};
cuts.forEach((c, i) => addSfx(sfx, c - 0.12, 'w' + i));
[0, ...swearT.map(x => x[0])].forEach((t, i) => addSfx(boom, t, 'b' + i));
filters.push(`${labels.join('')}amix=inputs=${labels.length}:normalize=0,loudnorm=I=-14:TP=-1.5:LRA=11,aresample=44100,apad[a]`);
ff([...inputs, '-filter_complex', filters.join(';'), '-map', '0:v', '-map', '[a]', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k',
  '-t', total.toFixed(3), '-movflags', '+faststart', out]);
fs.rmSync(tmp, { recursive: true, force: true });
console.log('Gotovo:', out);
