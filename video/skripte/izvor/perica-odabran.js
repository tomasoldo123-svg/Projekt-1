// "Algoritam te odabrao" format: hook koji se obraća gledatelju, montaža budućeg života, Claude kao početak.
//   node skripte/izvor/perica-odabran.js  → skripte/p4-odabran-hr.json i -en.json
const fs = require('fs');
const path = require('path');
const HR = {
  glas: { ime: 'ZLYZToA7aDsMbHwM9AOr', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.12 },
  izgovor: { BOT: 'bot', AI: 'ej-aj', DM: 'di-em', Claude: 'Klod', TikTok: 'Tiktok', online: 'onlajn' },
  ctaTekst: 'NAPIŠI <b>BOT</b> U DM',
};
const EN = {
  glas: { ime: 'TX3LPaxmHKxFdv7VOQHJ', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.06, jezik: 'en' },
  izgovor: { BOT: 'bot' },
  ctaTekst: 'COMMENT <b>BOT</b>',
};
const COMMON = { titlovi: 'rijec', glazba: 'glazba/lofi-pozadina.mp3', glazbaGlasnoca: 0.16, ctaHandle: '@perica.i.claude' };

const NAPRIJED = { pericaHome: [0.3, 0, 2.3, -0.15] };
const SEG = [
  ['Uskoro ćeš biti lik koji radi kad hoće, odakle hoće, i nikad više ne kaže hvala, šefe.',
   "You're about to become the guy who works when he wants, from wherever he wants, and never says thank you, boss, again.",
   { scene: 'room', likovi: NAPRIJED, shot: 'medium', mood: 'neutral', gesture: 'phone', ton: 'calm', title: { hr: ['OVAJ VIDEO', 'NIJE SLUČAJAN'], en: ['THIS VIDEO IS', 'NOT RANDOM'], hl: ['SLUČAJAN', 'RANDOM'] } }],
  ['Lik koji vozi auto iz snova.', 'The guy who drives his dream car.', { scene: 'lambo', shot: 'auto', mood: 'smug' }],
  ['Lik koji je prvi u obitelji prekinuo taj jebeni krug.', 'The first one in his family to break that fucking cycle.', { scene: 'dubai', shot: 'wide', mood: 'happy', novac: true }],
  ['I znaš kako znam da ćeš to biti ti?', "And you know how I know it's going to be you?", { scene: 'room', likovi: NAPRIJED, shot: 'portrait', mood: 'smug', ton: 'whispers' }],
  ['Jer još nisi preskočio ovaj video.', "Because you still haven't skipped this video.", { scene: 'room', likovi: NAPRIJED, shot: 'portrait', mood: 'shock', ton: 'excited' }],
  ['TikTok ovo ne pokazuje bilo kome. Odabrao je baš tebe.', "TikTok doesn't show this to just anyone. It picked you.",
   { scene: 'room', likovi: NAPRIJED, shot: 'medium', mood: 'neutral', gesture: 'phone', tag: { hr: '03:00 · JOŠ SKROLAŠ', en: '3 AM · STILL SCROLLING' } }],
  ['Znači da noćima tražiš izlaz, dok svi drugi spavaju.', "Which means you've been looking for a way out at night, while everyone else sleeps.",
   { scene: 'room', likovi: NAPRIJED, shot: 'close', mood: 'bored', gesture: 'phone' }],
  ['Nisi stvoren da osam sati radiš za tuđu jahtu, u pičku materinu.', "You weren't built to spend eight hours a day paying for someone else's yacht, goddammit.",
   { scene: 'locker', shot: 'medium', mood: 'angry', ton: 'angry' }],
  ['Fali ti samo početak. Jedina razlika između mene i tebe je da sam ja počeo.', "You're just missing a starting point. The only difference between you and me is that I started.",
   { scene: 'room', likovi: NAPRIJED, shot: 'portrait', mood: 'smug', ton: 'calm' }],
  ['Evo ti početak: Claude. AI koji ti napiše bota za prave firme.', 'So here it is: Claude. An AI that writes bots for real businesses.',
   { scene: 'room', shot: 'over', mood: 'neutral', gesture: 'type',
     phone: { hr: { type: 'chat', prompt: 'Napravi bota koji odgovara na poruke za frizerski salon.', answer: 'Može! Bot čita poruke, nudi slobodne termine i odgovara u par sekundi…' },
              en: { type: 'chat', prompt: 'Build a bot that answers messages for a hair salon.', answer: 'Sure! The bot reads messages, offers free slots and replies in seconds…' } } }],
  ['Bot koji odgovara na poruke i radi dok ti spavaš.', 'A bot that answers messages and works while you sleep.',
   { scene: 'room', shot: 'over', mood: 'happy', gesture: 'type', phone: { hr: { type: 'code' }, en: { type: 'code' } } }],
  ['Pokažeš ga salonu u kvartu. I eto ti prvog klijenta.', 'You show it to a salon down the street. And that is your first client.',
   { scene: 'salon', shot: 'medium', mood: 'happy', otherMood: 'happy',
     card: { hr: { label: 'KORAK 1', title: 'PRVI KLIJENT', sub: 'salon u kvartu', n: 1, of: 1 }, en: { label: 'STEP 1', title: 'FIRST CLIENT', sub: 'the salon next door', n: 1, of: 1 } } }],
  ['Napiši BOT u DM i šaljem ti cijeli plan. Ajde, jebote, kreni.', "Comment BOT and I'll send you the whole plan. Come on, fucking start.",
   { scene: 'kitchen', shot: 'close', mood: 'smug', gesture: 'point', cta: true, hl: ['BOT'], ton: 'excited' }],
];

for (const [jez, L] of [['hr', HR], ['en', EN]]) {
  const out = { naziv: `p4-odabran (${jez})`, ...COMMON, ...L, segments: SEG.map(([hr, en, o]) => {
    const s = { ...o, text: jez === 'hr' ? hr : en };
    for (const k of ['title', 'tag', 'phone', 'card']) if (o[k]) s[k] = k === 'title' ? { lines: o.title[jez], hl: o.title.hl } : o[k][jez];
    return s;
  }) };
  fs.writeFileSync(path.join(__dirname, '..', `p4-odabran-${jez}.json`), JSON.stringify(out, null, 2));
}
console.log('Skripte zapisane.');
