// ElevenLabs glas za cijelu skriptu u jednom komadu (prirodna intonacija)
// + vremena svake riječi, iz kojih se slažu segmenti i titlovi.
// Ključ ubacuje mrežni proxy okruženja; lokalno postavi ELEVENLABS_API_KEY.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { spawnSync } = require('child_process');

const GLASOVI = {
  liam: 'TX3LPaxmHKxFdv7VOQHJ',     // energičan, "social media creator"
  charlie: 'IKne3meq5aSn9XLyUdCD',  // dubok, hype
  will: 'bIHbv24MWmeRgasZH58o',     // opušten
};
const KEY = () => process.env.ELEVENLABS_API_KEY || 'proxy-injected';

// Tekst za izgovor: titl ostaje cenzuriran (j*bote), glas ne. Zamjene ne smiju mijenjati broj riječi.
function spoken(seg, izgovor = {}) {
  let s = seg.say || seg.text;
  s = s.replace(/\*/g, 'e');
  const ton = seg.ton ? seg.ton.split(',').map(t => `[${t.trim()}]`).join(' ') + ' ' : '';
  for (const [k, v] of Object.entries(izgovor).sort((a, b) => b[0].length - a[0].length))
    s = s.replace(new RegExp(`(^|[\\s"'(])${k.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(?=$|[\\s.,!?:;"')])`, 'g'), `$1${v}`);
  return ton + s;
}

function curl(args, input) {
  const r = spawnSync('curl', ['-s', '--max-time', '180', '-w', '\n%{http_code}', ...args], { input, maxBuffer: 128 * 1024 * 1024 });
  const out = r.stdout.toString(); const nl = out.lastIndexOf('\n');
  return { status: Number(out.slice(nl + 1)), text: out.slice(0, nl) };
}

function tts(text, voice, settings, cacheDir) {
  const voiceId = GLASOVI[voice] || voice;
  const body = { text, model_id: settings.model || 'eleven_multilingual_v2', language_code: settings.jezik || 'hr',
    voice_settings: { stability: 0.5, similarity_boost: 0.8, style: 0.35, speed: 1.05, ...(settings.voice || {}) } };
  const key = crypto.createHash('sha1').update(voiceId + JSON.stringify(body)).digest('hex').slice(0, 16);
  const mp3 = path.join(cacheDir, key + '.mp3'), js = path.join(cacheDir, key + '.json');
  if (fs.existsSync(mp3) && fs.existsSync(js)) return { mp3, align: JSON.parse(fs.readFileSync(js, 'utf8')), cached: true };
  for (let attempt = 1; ; attempt++) {
    const r = curl(['-X', 'POST', `https://api.elevenlabs.io/v1/text-to-speech/${voiceId}/with-timestamps?output_format=mp3_44100_128`,
      '-H', `xi-api-key: ${KEY()}`, '-H', 'Content-Type: application/json', '--data-binary', '@-'], JSON.stringify(body));
    if (r.status === 200) {
      const d = JSON.parse(r.text);
      fs.writeFileSync(mp3, Buffer.from(d.audio_base64, 'base64'));
      fs.writeFileSync(js, JSON.stringify(d.alignment));
      return { mp3, align: d.alignment };
    }
    if (attempt >= 3 || (r.status && r.status < 500 && r.status !== 429)) throw new Error(`ElevenLabs ${r.status}: ${r.text.slice(0, 300)}`);
    spawnSync('sleep', [String(2 * attempt)]);
  }
}

// Provjera izgovora: ElevenLabs speech-to-text prepiše snimku natrag u tekst.
function transcribe(file, jezik = 'hr') {
  const r = curl(['-X', 'POST', 'https://api.elevenlabs.io/v1/speech-to-text', '-H', `xi-api-key: ${KEY()}`,
    '-F', 'model_id=scribe_v1', '-F', `language_code=${jezik}`, '-F', `file=@${file}`]);
  if (r.status !== 200) throw new Error(`STT ${r.status}: ${r.text.slice(0, 200)}`);
  return JSON.parse(r.text).text;
}

function wordTimes(align) {
  const ch = align.characters, st = align.character_start_times_seconds, en = align.character_end_times_seconds;
  const words = []; let cur = null;
  ch.forEach((c, i) => {
    if (/\s/.test(c)) { if (cur) { words.push(cur); cur = null; } return; }
    if (!cur) cur = { t0: st[i], t1: en[i], w: c }; else { cur.t1 = en[i]; cur.w += c; }
  });
  if (cur) words.push(cur);
  return words.filter(w => !/^\[.*\]$/.test(w.w));   // v3 oznake emocija ([shouting]…) nisu riječi
}

// Jedan poziv za cijelu skriptu; riječi se raspodijele po segmentima.
// "Huss huss huss" se NE izgovara: segment s huss: 'huss1' | ['huss1','huss2'] (+ hussBoom: true) dobije pravi
// zvučni efekt iz sfx/ (izrezan iz meme snimke). U glas se ubaci tišina, a titl HUSS skače točno na svaki udarac.
const HUSS = {
  huss1: { len: 0.66, hits: [0.04, 0.24, 0.42] },
  huss2: { len: 0.68, hits: [0.04, 0.26, 0.44] },
  hussboom: { len: 1.25, hits: [0.03] },
};
function insertHuss(tl, voiced, file, dur) {
  const gaps = [];
  tl.segments.forEach((s, i) => {
    if (!s.huss) return;
    const clips = [...[].concat(s.huss), ...(s.hussBoom ? ['hussboom'] : [])];
    const prev = tl.segments.slice(0, i).reverse().find(p => p._words && p._words.length && !p.huss);
    const at = prev ? prev._words.at(-1).t1 + 0.12 : 0;
    let off = 0.18; const words = []; const sfx = [];
    for (const c of clips) {
      sfx.push({ type: c, t: off });
      if (c !== 'hussboom') HUSS[c].hits.forEach(h => words.push(off + h));
      off += HUSS[c].len + (c === 'huss1' ? 0.18 : 0.06);
    }
    const n = s.text.split(/\s+/).filter(Boolean).length;
    if (n !== words.length) throw new Error(`Huss segment mora imati ${words.length} riječi: "${s.text}"`);
    gaps.push({ seg: s, at, len: off + 0.25, words, sfx });
  });
  if (!gaps.length) return { file, dur };
  // pomakni sve riječi iza svake rupe
  for (const g of gaps.slice().reverse()) {
    for (const s of voiced) s._words = s._words.map(w => w.t0 >= g.at ? { ...w, t0: w.t0 + g.len, t1: w.t1 + g.len } : w);
  }
  let shift = 0;
  for (const g of gaps) {
    const base = g.at + shift;
    g.seg._words = g.words.map(t => ({ w: 'huss', t0: base + t, t1: base + t + 0.17 }));
    g.seg._sfx = g.sfx.map(x => ({ type: x.type, t: base + x.t }));
    shift += g.len;
  }
  const out = file.replace(/\.mp3$/, `-huss${gaps.map(g => g.at.toFixed(2) + 'x' + g.len.toFixed(2)).join('_')}.wav`);
  if (!fs.existsSync(out)) {
    const f = []; const lab = []; let prev = 0;
    gaps.forEach((g, i) => {
      f.push(`[0:a]atrim=${prev}:${g.at},asetpts=PTS-STARTPTS[p${i}]`, `aevalsrc=0|0:d=${g.len.toFixed(3)}:s=44100[s${i}]`);
      lab.push(`[p${i}]`, `[s${i}]`); prev = g.at;
    });
    f.push(`[0:a]atrim=start=${prev},asetpts=PTS-STARTPTS[pe]`); lab.push('[pe]');
    const pre = lab.map(l => l.startsWith('[p') ? l : l);
    const fil = f.map(x => x.startsWith('[0:a]') ? x.replace('asetpts', 'aformat=sample_rates=44100:channel_layouts=stereo,asetpts') : x);
    const r = spawnSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', file, '-filter_complex', fil.join(';') + `;${pre.join('')}concat=n=${lab.length}:v=0:a=1[a]`, '-map', '[a]', out], { stdio: 'inherit' });
    if (r.status !== 0) throw new Error('ffmpeg huss nije uspio');
  }
  return { file: out, dur: dur + shift };
}

function addVoice(tl, voice, cacheDir) {
  fs.mkdirSync(cacheDir, { recursive: true });
  const segs = tl.segments.filter(s => s.text && !s.huss);
  const parts = segs.map(s => spoken(s, tl.izgovor));
  segs.forEach((s, i) => {
    const a = s.text.split(/\s+/).filter(Boolean).length, b = parts[i].split(/\s+/).filter(w => w && !/^\[.*\]$/.test(w)).length;
    if (a !== b) throw new Error(`Izgovor mijenja broj riječi u: "${s.text}" → "${parts[i]}"`);
  });
  console.log('Generiram glas…');
  const { mp3, align } = tts(parts.join(' '), voice, tl.glas || {}, cacheDir);
  const wt = wordTimes(align);
  let wi = 0;
  for (const s of segs) { const n = s.text.split(/\s+/).filter(Boolean).length; s._words = wt.slice(wi, wi + n); wi += n; }
  if (wi !== wt.length) console.warn(`Upozorenje: riječi u snimci ${wt.length}, u skripti ${wi}`);
  let file = mp3, dur = align.character_end_times_seconds.at(-1);
  const tempo = tl.glas?.tempo;   // npr. 1.12 = 12 % brže, bez promjene visine glasa
  if (tempo && tempo !== 1) {
    file = mp3.replace(/\.mp3$/, `-x${tempo}.mp3`);
    if (!fs.existsSync(file)) spawnSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', mp3, '-af', `atempo=${tempo}`, '-b:a', '192k', file]);
    for (const s of segs) s._words = s._words.map(w => ({ ...w, t0: w.t0 / tempo, t1: w.t1 / tempo }));
    dur /= tempo;
  }
  ({ file, dur } = insertHuss(tl, segs, file, dur));
  tl._voice = { file, dur };
  return file;
}

module.exports = { addVoice, transcribe, GLASOVI };
