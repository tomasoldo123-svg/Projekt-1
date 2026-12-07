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
function addVoice(tl, voice, cacheDir) {
  fs.mkdirSync(cacheDir, { recursive: true });
  const segs = tl.segments.filter(s => s.text);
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
  tl._voice = { file, dur };
  return file;
}

module.exports = { addVoice, transcribe, GLASOVI };
