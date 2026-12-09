// Varijacije formata "ovaj video nije slučajan": p5 (znak) i p6 (nakon ponoći), HR + EN.
//   node skripte/izvor/perica-znak.js
const fs = require('fs');
const path = require('path');
const HR = {
  glas: { ime: 'ZLYZToA7aDsMbHwM9AOr', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.12 },
  izgovor: { BOT: 'bot', AI: 'ej-aj', DM: 'di-em', Claude: 'Klod', Claudeom: 'Klodom' },
  ctaTekst: 'NAPIŠI <b>BOT</b> U DM',
};
const EN = {
  glas: { ime: 'TX3LPaxmHKxFdv7VOQHJ', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.06, jezik: 'en' },
  izgovor: { BOT: 'bot', Perica: 'Pereetsa', 'Perica!': 'Pereetsa!' },
  ctaTekst: 'COMMENT <b>BOT</b>',
};
const COMMON = { titlovi: 'rijec', glazba: 'glazba/lofi-pozadina.mp3', glazbaGlasnoca: 0.16, ctaHandle: '@perica.i.claude' };
const N = { pericaHome: [0.3, 0, 2.3, -0.15] };           // Perica ispred stola (laptop ga ne zaklanja)
const KUH2 = { perica: [-0.8, 0, 0.1, 0.35], sef: [0.9, 0, 0.2, -0.4] };

const VIDEI = {
  'p5-znak': [
    ['Ako ovo gledaš, ovo je znak koji si čekao.', "If you're watching this, this is the sign you've been waiting for.",
      { scene: 'locker', shot: 'medium', mood: 'bored', ton: 'calm', title: { hr: ['OVO JE ZNAK', 'KOJI SI ČEKAO'], en: ['THIS IS THE SIGN', 'YOU WAITED FOR'], hl: ['ČEKAO', 'WAITED'] } }],
    ['Znak da više ne moraš trpjeti jebenog šefa koji te ne poštuje.', "The sign you don't have to put up with a fucking boss who doesn't respect you.",
      { scene: 'locker', shot: 'close', mood: 'angry', ton: 'angry' }],
    ['Ni posao koji ti krade najbolje godine života.', 'Or a job that steals the best years of your life.', { scene: 'kitchen', shot: 'close', mood: 'bored' }],
    ['Zamisli da se probudiš i ne gledaš na sat.', 'Imagine waking up and never checking the clock.', { scene: 'yacht', shot: 'medium', mood: 'smug', ton: 'whispers' }],
    ['Da imaš vremena za ljude koje voliš. I za mačku koja te ne podnosi.', "Time for the people you love. And for a cat that can't stand you.",
      { scene: 'yacht', shot: 'macka', macka: 'osuda', ton: 'laughs' }],
    ['Većina ljudi skrolne dalje. Ti si još tu.', "Most people scroll past. You're still here.", { scene: 'room', likovi: N, shot: 'portrait', mood: 'neutral', ton: 'calm' }],
    ['To znači da si spreman. Samo nisi znao odakle krenuti.', "That means you're ready. You just didn't know where to start.", { scene: 'room', likovi: N, shot: 'medium', mood: 'smug' }],
    ['Kreneš s Claudeom. Opišeš mu što firma treba, a on napiše bota.', 'You start with Claude. Tell it what a business needs, and it writes the bot.',
      { scene: 'room', shot: 'over', mood: 'neutral', gesture: 'type',
        phone: { hr: { type: 'chat', prompt: 'Napravi bota koji dan prije podsjeti klijente na termin.', answer: 'Može! Svaki dan u 18:00 bot pošalje poruku svima koji sutra imaju termin…' },
                 en: { type: 'chat', prompt: 'Build a bot that reminds clients about their appointment a day before.', answer: 'Sure! Every day at 6 PM the bot messages everyone booked for tomorrow…' } } }],
    ['Bot šalje podsjetnike, a salon više nema praznih termina.', 'The bot sends reminders, and the salon has no more empty slots.',
      { scene: 'salon', shot: 'medium', mood: 'happy', otherMood: 'happy',
        phone: { hr: { type: 'notify', items: [{ icon: '✓', blue: true, title: 'Podsjetnik poslan', text: 'Marija · sutra 09:00' }, { icon: '✓', blue: true, title: 'Podsjetnik poslan', text: 'Ivana · sutra 11:30' }, { icon: '✓', blue: true, title: 'Podsjetnik poslan', text: 'Petra · sutra 14:00' }] },
                 en: { type: 'notify', items: [{ icon: '✓', blue: true, title: 'Reminder sent', text: 'Maria · tomorrow 9:00' }, { icon: '✓', blue: true, title: 'Reminder sent', text: 'Emma · tomorrow 11:30' }, { icon: '✓', blue: true, title: 'Reminder sent', text: 'Sophie · tomorrow 2:00' }] } } }],
    ['A ti imaš prvog klijenta koji ti plaća svaki mjesec.', "And you've got your first client paying you every month.",
      { scene: 'salon', shot: 'medium', mood: 'smug', otherMood: 'happy',
        card: { hr: { label: 'KORAK 1', title: 'PRVI KLIJENT', sub: 'mjesečna pretplata', n: 1, of: 1 }, en: { label: 'STEP 1', title: 'FIRST CLIENT', sub: 'monthly subscription', n: 1, of: 1 } } }],
    ['Ovo je tvoj znak. Napiši BOT u DM, jebote, prije nego skrolaš dalje.', 'This is your sign. Comment BOT, damn it, before you scroll away.',
      { scene: 'kitchen', shot: 'close', mood: 'smug', gesture: 'point', cta: true, hl: ['BOT'], ton: 'excited' }],
  ],
  'p6-nakon-ponoci': [
    ['Ako ovo gledaš nakon ponoći, slušaj me dobro.', "If you're watching this after midnight, listen to me carefully.",
      { scene: 'room', likovi: N, shot: 'medium', mood: 'neutral', gesture: 'phone', ton: 'whispers', tag: { hr: '00:47', en: '12:47 AM' },
        title: { hr: ['AKO OVO GLEDAŠ', 'NAKON PONOĆI'], en: ['IF YOU WATCH THIS', 'AFTER MIDNIGHT'], hl: ['PONOĆI', 'MIDNIGHT'] } }],
    ['Sutra ti zvoni budilica u šest. A ti još skrolaš.', "Your alarm goes off at six. And you're still scrolling.", { scene: 'room', likovi: N, shot: 'close', mood: 'bored', gesture: 'phone' }],
    ['Jer ti je dosta, jebote. Dosta istog dana svaki dan.', "Because you're fucking done. Done with the same day, every day.", { scene: 'room', likovi: N, shot: 'portrait', mood: 'angry', ton: 'angry' }],
    ['Isti posao. Ista plaća. Isti šef koji se dere.', 'Same job. Same pay. Same boss yelling.', { scene: 'locker', shot: 'medium', mood: 'bored', ton: 'tired' }],
    ['Perice! Brže s tim pomfritom, u pičku materinu!', 'Perica! Faster with those fries, goddammit!',
      { scene: 'kitchen', shot: 'dvoje', likovi: KUH2, speaker: 'sef', mood: 'angry', otherMood: 'bored', ton: 'shouting' }],
    ['Ali ti nisi ovdje slučajno. Tražio si izlaz. I evo ga.', "But you're not here by accident. You were looking for a way out. Here it is.",
      { scene: 'room', likovi: N, shot: 'portrait', mood: 'smug', ton: 'calm' }],
    ['Firme plaćaju bota koji im odgovara na poruke. Claude ti ga napiše za par minuta.', 'Businesses pay for a bot that answers their messages. Claude writes it in minutes.',
      { scene: 'room', shot: 'over', mood: 'neutral', gesture: 'type', phone: { hr: { type: 'code' }, en: { type: 'code' } } }],
    ['Ne trebaš biti programer. Trebaš samo krenuti.', "You don't need to be a programmer. You just need to start.", { scene: 'room', likovi: N, shot: 'medium', mood: 'happy' }],
    ['Možda za godinu dana voziš ovo.', "Maybe a year from now you're driving this.", { scene: 'lambo', shot: 'auto', mood: 'smug', novac: true }],
    ['Ili barem auto kojem ne otpadaju vrata, jebote.', "Or at least a car whose doors don't fall off.", { scene: 'lambo', shot: 'close', mood: 'shock', ton: 'laughs' }],
    ['Napiši BOT u DM. I idi spavat, sutra krećeš.', 'Comment BOT. Then go to sleep. Tomorrow you start.',
      { scene: 'room', likovi: N, shot: 'medium', mood: 'happy', gesture: 'point', cta: true, hl: ['BOT'], ton: 'calm' }],
  ],
};

for (const [name, segs] of Object.entries(VIDEI)) for (const [jez, L] of [['hr', HR], ['en', EN]]) {
  const out = { naziv: `${name} (${jez})`, ...COMMON, ...L, segments: segs.map(([hr, en, o]) => {
    const s = { ...o, text: jez === 'hr' ? hr : en };
    for (const k of ['title', 'tag', 'phone', 'card']) if (o[k]) s[k] = k === 'title' ? { lines: o.title[jez], hl: o.title.hl } : o[k][jez];
    return s;
  }) };
  fs.writeFileSync(path.join(__dirname, '..', `${name}-${jez}.json`), JSON.stringify(out, null, 2));
}
console.log('Skripte zapisane.');
