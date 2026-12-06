// ElevenLabs glas po segmentu + vremena riječi (za točne titlove).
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

// Tekst za izgovor: titl ostaje cenzuriran (j*bote), glas ne.
function spoken(seg, izgovor = {}) {
  let s = seg.say || seg.text;
  s = s.replace(/\*/g, 'e');
  for (const [k, v] of Object.entries(izgovor)) s = s.split(k).join(v);
  return s;
}

async function ttsSegment(text, voice, settings, cacheDir) {
  const voiceId = GLASOVI[voice] || voice;
  const body = { text, model_id: settings.model || 'eleven_multilingual_v2', language_code: 'hr',
    voice_settings: { stability: 0.35, similarity_boost: 0.75, style: 0.5, speed: 1.1, ...(settings.voice || {}) } };
  const key = crypto.createHash('sha1').update(voiceId + JSON.stringify(body)).digest('hex').slice(0, 16);
  const mp3 = path.join(cacheDir, key + '.mp3'), js = path.join(cacheDir, key + '.json');
  if (fs.existsSync(mp3) && fs.existsSync(js)) return { mp3, align: JSON.parse(fs.readFileSync(js, 'utf8')) };
  for (let attempt = 1; ; attempt++) {
    const r = spawnSync('curl', ['-s', '--max-time', '120', '-w', '\n%{http_code}', '-X', 'POST',
      `https://api.elevenlabs.io/v1/text-to-speech/${voiceId}/with-timestamps?output_format=mp3_44100_128`,
      '-H', `xi-api-key: ${process.env.ELEVENLABS_API_KEY || 'proxy-injected'}`, '-H', 'Content-Type: application/json',
      '--data-binary', '@-'], { input: JSON.stringify(body), maxBuffer: 64 * 1024 * 1024 });
    const outStr = r.stdout.toString();
    const nl = outStr.lastIndexOf('\n');
    const status = Number(outStr.slice(nl + 1)), text = outStr.slice(0, nl);
    if (status === 200) {
      const d = JSON.parse(text);
      fs.writeFileSync(mp3, Buffer.from(d.audio_base64, 'base64'));
      fs.writeFileSync(js, JSON.stringify(d.alignment));
      return { mp3, align: d.alignment };
    }
    if (attempt >= 3 || (status && status < 500 && status !== 429)) throw new Error(`ElevenLabs ${status}: ${text.slice(0, 300)}`);
    await new Promise(res => setTimeout(res, 2000 * attempt));
  }
}

// Iz poravnanja znakova izvuci [početak, kraj] za svaku riječ izgovorenog teksta.
function wordTimes(align) {
  const ch = align.characters, st = align.character_start_times_seconds, en = align.character_end_times_seconds;
  const words = []; let cur = null;
  ch.forEach((c, i) => {
    if (/\s/.test(c)) { if (cur) { words.push(cur); cur = null; } return; }
    if (!cur) cur = { t0: st[i], t1: en[i] }; else cur.t1 = en[i];
  });
  if (cur) words.push(cur);
  return words;
}

async function addVoice(tl, voice, cacheDir) {
  fs.mkdirSync(cacheDir, { recursive: true });
  const settings = tl.glas || {};
  for (const [i, seg] of tl.segments.entries()) {
    if (!seg.text) continue;
    const say = spoken(seg, tl.izgovor);
    process.stdout.write(`\rGlas: segment ${i + 1}/${tl.segments.length}   `);
    const { mp3, align } = await ttsSegment(say, voice, settings, cacheDir);
    const wt = wordTimes(align);
    const shown = seg.text.split(/\s+/).filter(Boolean);
    seg._audio = mp3;
    seg._audioDur = align.character_end_times_seconds.at(-1);
    // riječi titla i izgovora se poklapaju 1:1 ako izgovor ne mijenja broj riječi
    if (wt.length === shown.length) seg._wordTimes = wt;
  }
  process.stdout.write('\n');
}

module.exports = { addVoice, GLASOVI };
