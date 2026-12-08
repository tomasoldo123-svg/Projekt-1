#!/usr/bin/env node
// Renderira JSON skriptu u vertikalni MP4 (1080x1920).
//
//   node render.js skripte/b1-perica-mrzi-posao.json
//   node render.js skripte/b1.json --glas moj-glas.mp3      (tvoj voiceover umjesto AI glasa)
//   node render.js skripte/b1.json --ai-glas charlie         (drugi AI glas: liam | charlie | will | <voice_id>)
//   node render.js skripte/b1.json --bez-ai-glasa
//   node render.js skripte/b1.json --provjeri --kadrovi 1    (AI prepiše glas u tekst – provjera izgovora)
//   node render.js skripte/b1.json --kadrovi 2,8.5,30        (samo PNG slike u tim sekundama, za brzu provjeru)
//   node render.js skripte/b1.json --fps 24 --izlaz out/test.mp4
//
// Uz video nastaju i .srt (titlovi) i .tajming.txt (tekst po sekundama, za snimanje glasa).
const { chromium } = require('playwright');
const http = require('http');
const fs = require('fs');
const path = require('path');
const { spawn, spawnSync } = require('child_process');
const { addVoice, transcribe } = require('./tts');

const ROOT = __dirname;
const args = process.argv.slice(2);
const opt = (name, def) => { const i = args.indexOf('--' + name); return i >= 0 ? args[i + 1] : def; };
const scriptPath = args.find(a => a.endsWith('.json'));
if (!scriptPath) { console.error('Upotreba: node render.js skripte/<skripta>.json [--glas file.mp3] [--fps 30] [--izlaz out/x.mp4] [--kadrovi 1,5,9]'); process.exit(1); }

const tl = JSON.parse(fs.readFileSync(scriptPath, 'utf8'));
if (args.includes('--bez-glazbe')) delete tl.glazba;
const fps = Number(opt('fps', 30));
const base = path.basename(scriptPath, '.json');
const out = path.resolve(opt('izlaz', path.join(ROOT, 'out', base + (args.includes('--bez-glazbe') ? '-bez-glazbe' : '') + '.mp4')));
const voice = opt('glas');          // vlastita snimka (mp3/wav)
const aiVoice = args.includes('--bez-ai-glasa') ? null : opt('ai-glas', tl.glas?.ime || 'liam');
const stills = opt('kadrovi');
fs.mkdirSync(path.dirname(out), { recursive: true });

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.css': 'text/css' };
function serve() {
  return new Promise(res => {
    const srv = http.createServer((req, rsp) => {
      const p = path.join(ROOT, decodeURIComponent(req.url.split('?')[0]));
      if (!p.startsWith(ROOT) || !fs.existsSync(p) || fs.statSync(p).isDirectory()) { rsp.writeHead(404); return rsp.end(); }
      rsp.writeHead(200, { 'Content-Type': MIME[path.extname(p)] || 'application/octet-stream' });
      fs.createReadStream(p).pipe(rsp);
    }).listen(0, '127.0.0.1', () => res(srv));
  });
}

const fmt = s => { const ms = Math.round(s * 1000); const h = Math.floor(ms / 3600000), m = Math.floor(ms / 60000) % 60, sec = Math.floor(ms / 1000) % 60;
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}:${String(sec).padStart(2, '0')},${String(ms % 1000).padStart(3, '0')}`; };

function ff(argv) {
  const r = spawnSync('ffmpeg', ['-y', '-loglevel', 'error', ...argv], { stdio: 'inherit' });
  if (r.status !== 0) throw new Error('ffmpeg nije uspio: ' + argv.join(' '));
}

function makeSfx(dir) {
  const sfx = {
    whoosh: ['-f', 'lavfi', '-i', 'anoisesrc=d=0.4:c=pink:a=0.6', '-af', 'highpass=f=600,lowpass=f=5000,afade=t=in:d=0.15,afade=t=out:st=0.15:d=0.25,volume=0.5'],
    pop: ['-f', 'lavfi', '-i', "aevalsrc='0.7*sin(2*PI*(380+1800*t)*t)*exp(-28*t)':d=0.18:s=44100"],
    boom: ['-f', 'lavfi', '-i', "aevalsrc='0.9*sin(2*PI*(60-30*t)*t)*exp(-6*t)':d=0.6:s=44100"],
    ding: ['-f', 'lavfi', '-i', "aevalsrc='0.35*sin(2*PI*1320*t)*exp(-5*t)+0.2*sin(2*PI*1980*t)*exp(-7*t)':d=1:s=44100"],
  };
  for (const [n, a] of Object.entries(sfx)) ff([...a, '-ac', '2', '-ar', '44100', path.join(dir, n + '.wav')]);
}

(async () => {
  if (aiVoice && !voice) {
    const mp3 = addVoice(tl, aiVoice, path.join(path.dirname(out), '.tts'));
    if (args.includes('--provjeri')) {
      const heard = transcribe(mp3, tl.glas?.jezik || 'hr');
      console.log('\nAI je čuo:\n' + heard + '\n');
      fs.writeFileSync(out.replace(/\.mp4$/, '.provjera.txt'), heard + '\n');
    }
  }
  const srv = await serve();
  const port = srv.address().port;
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const page = await browser.newPage({ viewport: { width: 1080, height: 1920 }, deviceScaleFactor: 1 });
  page.on('console', m => { if (m.type() === 'error') console.error('[stranica]', m.text()); });
  page.on('pageerror', e => console.error('[stranica]', e.message));
  await page.goto(`http://127.0.0.1:${port}/scene/index.html`);
  await page.waitForFunction(() => window.__ready === true, null, { timeout: 30000 });
  await page.evaluate(() => document.fonts.ready);
  const info = await page.evaluate(t => window.setup(t), tl);
  console.log(`Trajanje: ${info.duration.toFixed(1)} s, segmenata: ${tl.segments.length}`);

  // titlovi i tajming
  let srt = '', n = 1, cue = '';
  info.cues.forEach((c, i) => {
    cue += `[${c.t0.toFixed(1).padStart(5)} s]  ${c.text}\n`;
    c.chunks.forEach(ch => { srt += `${n++}\n${fmt(ch.t0)} --> ${fmt(ch.t1)}\n${ch.text}\n\n`; });
  });
  fs.writeFileSync(out.replace(/\.mp4$/, '.srt'), srt);
  fs.writeFileSync(out.replace(/\.mp4$/, '.tajming.txt'), `${tl.naziv || base}\nUkupno: ${info.duration.toFixed(1)} s\n\n${cue}`);

  if (stills) {
    for (const s of stills.split(',').map(Number)) {
      await page.evaluate(t => window.renderAt(t), s);
      const f = out.replace(/\.mp4$/, `_${String(s).replace('.', '_')}s.png`);
      await page.screenshot({ path: f });
      console.log('Kadar:', f);
    }
    await browser.close(); srv.close(); return;
  }

  const remix = args.includes('--samo-zvuk') && fs.existsSync(out);   // samo ponovo složi zvuk na postojeći video
  const tmpVideo = remix ? out.replace(/\.mp4$/, '.video.mp4') : out.replace(/\.mp4$/, '.tmp.mp4');
  if (remix) fs.renameSync(out, tmpVideo);
  if (!remix) {
  const enc = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', String(fps), '-c:v', 'mjpeg', '-i', '-',
    '-c:v', 'libx264', '-preset', 'medium', '-crf', '19', '-pix_fmt', 'yuv420p', '-r', String(fps), tmpVideo], { stdio: ['pipe', 'inherit', 'inherit'] });
  const frames = Math.ceil(info.duration * fps);
  const started = Date.now();
  for (let i = 0; i < frames; i++) {
    await page.evaluate(t => window.renderAt(t), i / fps);
    const buf = await page.screenshot({ type: 'jpeg', quality: 93 });
    if (!enc.stdin.write(buf)) await new Promise(r => enc.stdin.once('drain', r));
    if (i % fps === 0) {
      const el = (Date.now() - started) / 1000, eta = el / (i + 1) * (frames - i - 1);
      process.stdout.write(`\rKadar ${i + 1}/${frames}  (još ~${Math.round(eta)} s)   `);
    }
  }
  enc.stdin.end();
  await new Promise(r => enc.on('close', r));
  }
  await browser.close(); srv.close();
  console.log('\nVideo renderiran, slažem zvuk…');

  // zvuk: efekti + (opcionalno) glas
  const sfxDir = path.join(path.dirname(out), '.sfx'); fs.mkdirSync(sfxDir, { recursive: true }); makeSfx(sfxDir);
  const hasVoice = voice || info.voice;
  const inputs = ['-i', tmpVideo];
  const filters = []; const labels = [];
  info.events.forEach((e, i) => {
    const own = path.join(ROOT, 'sfx', e.type + '.wav');
    inputs.push('-i', fs.existsSync(own) ? own : path.join(sfxDir, e.type + '.wav'));
    const ms = Math.round(e.t * 1000);
    filters.push(`[${i + 1}:a]adelay=${ms}|${ms},volume=${e.vol ?? (hasVoice ? 0.35 : 0.6)}[e${i}]`); labels.push(`[e${i}]`);
  });
  if (voice) {
    inputs.push('-i', path.resolve(voice));
    filters.push(`[${info.events.length + 1}:a]volume=1.0[v]`); labels.push('[v]');
  } else if (info.voice) {
    const idx = inputs.filter(x => x === '-i').length;
    inputs.push('-i', info.voice.file);
    const ms = Math.round(info.voice.t * 1000);
    filters.push(`[${idx}:a]aformat=sample_rates=44100:channel_layouts=stereo,adelay=${ms}|${ms}[g]`); labels.push('[g]');
  }
  const mixBase = { inputs: [...inputs], filters: [...filters], labels: [...labels] };
  const mix = (withMusic, file) => {
    const inp = [...mixBase.inputs], fil = [...mixBase.filters], lab = [...mixBase.labels];
    if (withMusic && info.music) {
      const idx = inp.filter(x => x === '-i').length;
      inp.push('-stream_loop', '-1', '-i', path.resolve(ROOT, info.music));
      const vol = tl.glazbaGlasnoca ?? 0.16, fadeAt = Math.max(0, info.duration - 1.5).toFixed(2);
      fil.push(`[${idx}:a]aformat=sample_rates=44100:channel_layouts=stereo,atrim=0:${info.duration.toFixed(2)},volume=${vol},afade=t=in:d=0.3,afade=t=out:st=${fadeAt}:d=1.5[m]`);
      lab.push('[m]');
    }
    fil.push(`${lab.join('')}amix=inputs=${lab.length}:normalize=0,loudnorm=I=-14:TP=-1.5:LRA=11,aresample=44100,apad[a]`);
    ff([...inp, '-filter_complex', fil.join(';'), '-map', '0:v', '-map', '[a]', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k',
      '-t', info.duration.toFixed(3), '-movflags', '+faststart', file]);
    console.log('Gotovo:', file);
  };
  mix(true, out);
  if (args.includes('--obje') && info.music) mix(false, out.replace(/\.mp4$/, '-bez-glazbe.mp4'));
  fs.unlinkSync(tmpVideo);
})().catch(e => { console.error(e); process.exit(1); });
