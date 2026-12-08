// "Tatice" – Kofs je Peričin ljubomorni frend. HR + EN, na kraju CTA "NAPIŠI BOT U DM".
//   node skripte/izvor/tatice.js  → skripte/t1-tatice-hr.json, skripte/t1-tatice-en.json
const fs = require('fs');
const path = require('path');

const HR = {
  glas: { ime: 'ZLYZToA7aDsMbHwM9AOr', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.12 },
  izgovor: { BOT: 'bot', DM: 'di-em', storyju: 'storiju', Sorry: 'Sori', sorry: 'sori' },
  ctaTekst: 'NAPIŠI <b>BOT</b> U DM',
};
const EN = {
  glas: { ime: 'TX3LPaxmHKxFdv7VOQHJ', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.06, jezik: 'en' },
  izgovor: { BOT: 'bot', Perica: 'Pereetsa', Maja: 'Maya', 'Maja.': 'Maya.' },
  ctaTekst: 'DM ME <b>BOT</b>',
};
const COMMON = { titlovi: 'rijec', glazba: 'glazba/lofi-pozadina.mp3', glazbaGlasnoca: 0.13, ctaHandle: '@perica.i.claude' };

// raspored u Mekiju
const TRI = { perica: [-1.1, 0, 0.3, 0.3], ana: [0, 0, 0.1], kofs: [1.1, 0, 0.3, -0.3] };
const PAR = { perica: [-0.8, 0, 0.2, 0.35], ana: [0.8, 0, 0.2, -0.35] };
const SAMO = n => ({ samo: true, likovi: { [n]: [0, 0, 0.1] }, speaker: n });

// [hr, en, ostalo]
const SEGS = [
  ['Tatice, jedan pomfrit i moj si zauvijek.', "Daddy, one batch of fries and you're mine forever.",
    { scene: 'kitchen', shot: 'close', ...SAMO('kofs'), mood: 'smug', drzi: 'ruza', ton: 'flirty',
      title: { hr: ['POV: FRENDU SI', 'TI TATA'], en: ['POV: YOUR BRO', 'CALLS YOU DADDY'], hl: ['TATA', 'DADDY'] } }],
  ['Brate, ja sam na spoju s curom. U Mekiju. Na svoj slobodan dan.', "Bro, I'm on a date with my girl. At my job. On my day off.",
    { scene: 'kitchen', shot: 'dvoje', samo: true, likovi: PAR, mood: 'happy', otherMood: 'happy', ton: 'deadpan', tag: { hr: 'PERICA · SLOBODAN DAN', en: 'PERICA · DAY OFF' } }],
  ['Kad se pojavi Kofs. S ružom.', 'When Kofs shows up. With a rose.',
    { scene: 'kitchen', shot: 'dvoje', samo: true, likovi: TRI, speaker: 'kofs', mood: 'smug', moods: { perica: 'shock', ana: 'shock' }, drzi: 'ruza', silent: true, tag: { hr: 'MARKO KOFS', en: 'MARKO KOFS' } }],
  ['Tko te je, jebote, zvao?', 'Who the fuck invited you?',
    { scene: 'kitchen', shot: 'close', ...SAMO('perica'), mood: 'angry', ton: 'shouting' }],
  ['Vidio sam vas na njezinom storyju. Mislio si da neću saznati?', "Saw you two on her story. Thought I wouldn't find out?",
    { scene: 'kitchen', shot: 'close', ...SAMO('kofs'), mood: 'smug', drzi: 'ruza', ton: 'sarcastic' }],
  ['A cura kaže: sorry, ljubavi, nisam mislila da će stvarno doći.', "And my girl goes: sorry babe, I didn't think he'd actually come.",
    { scene: 'kitchen', shot: 'close', ...SAMO('ana'), mood: 'sad', silent: true }],
  ['A ovaj idiot joj kaže: jedan pomfrit svatko. Tko napravi bolji, dobije tatu zauvijek.', 'And this idiot tells her: one batch each. Best fries gets Daddy for life.',
    { scene: 'kitchen', shot: 'close', ...SAMO('kofs'), mood: 'smug', ton: 'flirty', hl: ['tatu', 'Daddy'] }],
  ['Može. Da vidimo što znaš.', "Fine. Let's see what you got.",
    { scene: 'kitchen', shot: 'close', ...SAMO('ana'), mood: 'angry', ton: 'annoyed' }],
  ['On ode do friteze kao jebena princeza.', 'He walks up to the fryer like a fucking princess.',
    { scene: 'kitchen', shot: 'medium', ...SAMO('kofs'), mood: 'smug', silent: true, gesture: 'wave' }],
  ['Gledaj i uči, srećice.', 'Watch and learn, sweetie.',
    { scene: 'kitchen', shot: 'close', ...SAMO('kofs'), mood: 'smug', ton: 'flirty' }],
  ['I zapali pomfrit. Cijeli. Upali se alarm.', 'And burns the fries. All of them. The fire alarm goes off.',
    { scene: 'kitchen', shot: 'close', ...SAMO('kofs'), mood: 'shock', drzi: 'zagoreno', alarm: true, big: { hr: 'ALARM!', en: 'ALARM!' } }],
  ['Brate, to je sramota. Ja to radim za četiri eura na sat.', 'Bro, that is embarrassing. I do that for four euros an hour.',
    { scene: 'kitchen', shot: 'close', ...SAMO('perica'), mood: 'bored', ton: 'deadpan', alarm: true, hl: ['četiri', 'four'] }],
  ['A Maja napravi savršen pomfrit. Zlatni.', 'But Maja makes perfect fries. Golden.',
    { scene: 'kitchen', shot: 'close', ...SAMO('ana'), mood: 'happy', drzi: 'pomfrit', konfeti: true, silent: true, hl: ['Zlatni.', 'Golden.'] }],
  ['Tata je moj zauvijek.', "Daddy's mine forever.",
    { scene: 'kitchen', shot: 'close', ...SAMO('ana'), mood: 'smug', drzi: 'pomfrit', ton: 'sarcastic' }],
  ['Znači to je to? Biraš nju umjesto mene?', "So that's it? You're choosing her over me?",
    { scene: 'kitchen', shot: 'close', ...SAMO('kofs'), mood: 'cry', drzi: 'ruza', ton: 'crying' }],
  ['Brate, to mi je cura!', "Bro, she's my girlfriend!",
    { scene: 'kitchen', shot: 'close', ...SAMO('perica'), mood: 'angry', ton: 'shouting' }],
  ['Onda dođe šef. Hej mali, hoćeš raditi kod mene?', 'Then my boss walks over. Hey kid, want a job here?',
    { scene: 'kitchen', shot: 'dvoje', samo: true, likovi: { sef: [-0.8, 0, 0.2, 0.35], kofs: [0.8, 0, 0.2, -0.35] }, speaker: 'sef', mood: 'happy', otherMood: 'shock' }],
  ['A on kaže: konačno netko cijeni moje talente.', 'And he goes: finally, someone appreciates my talent.',
    { scene: 'kitchen', shot: 'close', ...SAMO('kofs'), mood: 'happy', ton: 'flirty' }],
  ['Brate, ti si upravo zapalio kuhinju.', 'Bro, you literally just set the kitchen on fire.',
    { scene: 'kitchen', shot: 'close', ...SAMO('perica'), mood: 'bored', ton: 'deadpan' }],
  ['Cura kaže: pa zar nisi htio da ode?', "My girl goes: didn't you want him gone?",
    { scene: 'kitchen', shot: 'close', ...SAMO('ana'), mood: 'smug', silent: true }],
  ['Tatice, želiš da ostanem?', 'Daddy, you want me to stay?',
    { scene: 'kitchen', shot: 'close', ...SAMO('kofs'), mood: 'sad', drzi: 'ruza', ton: 'whispers', fx: 'srce' }],
  ['Nisam to rekao!', "That's not what I said!",
    { scene: 'kitchen', shot: 'close', ...SAMO('perica'), mood: 'shock', ton: 'shouting' }],
  ['Zašto ga, u pičku materinu, ja zaustavljam?', 'Why the fuck am I stopping him?',
    { scene: 'kitchen', shot: 'close', ...SAMO('perica'), mood: 'bored', ton: 'frustrated' }],
  ['Ostajem. Ali naučit ćeš me raditi botove, da više nikad ne pržim pomfrit.', "I'll stay. But you're teaching me to build bots, so I never fry again.",
    { scene: 'kitchen', shot: 'close', ...SAMO('kofs'), mood: 'happy', drzi: 'ruza', ton: 'excited', hl: ['botove,', 'bots,'] }],
  ['Hoćeš i ti naučiti zarađivati s botovima? Napiši mi BOT u DM.', 'Want to learn how to make money with bots too? DM me BOT.',
    { scene: 'kitchen', shot: 'close', ...SAMO('perica'), mood: 'happy', gesture: 'point', cta: true, ton: 'excited', hl: ['BOT'] }],
];

for (const [jez, L] of [['hr', HR], ['en', EN]]) {
  const out = { naziv: `t1-tatice (${jez})`, ...COMMON, ...L, segments: SEGS.map(([hr, en, o]) => {
    const s = { ...o, text: jez === 'hr' ? hr : en };
    if (o.title) s.title = { lines: o.title[jez], hl: o.title.hl };
    if (o.big) s.big = o.big[jez];
    if (o.tag) s.tag = o.tag[jez];
    if (o.hl) s.hl = o.hl;
    return s;
  }) };
  fs.writeFileSync(path.join(__dirname, '..', `t1-tatice-${jez}.json`), JSON.stringify(out, null, 2));
}
console.log('Skripte zapisane: t1-tatice-hr.json, t1-tatice-en.json');
