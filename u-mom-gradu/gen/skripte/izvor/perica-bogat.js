// Izvor za Perica "bogat" videe: jedna definicija → HR i EN JSON skripta.
//   node skripte/izvor/perica-bogat.js   (zapiše skripte/p1-…-hr.json, p1-…-en.json …)
const fs = require('fs');
const path = require('path');

const HR = {
  glas: { ime: 'ZLYZToA7aDsMbHwM9AOr', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.15 },
  izgovor: { BOT: 'bot', AI: 'ej-aj', DM: 'di-em', 'drive-thru': 'drajv-tru', menu: 'meni', Lambo: 'Lambo', Lambu: 'Lambu' },
  ctaTekst: 'NAPIŠI <b>BOT</b> U DM',
};
const EN = {
  glas: { ime: 'TX3LPaxmHKxFdv7VOQHJ', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.08, jezik: 'en' },
  izgovor: { Perica: 'Pereetsa', 'Perica!': 'Pereetsa!', BOT: 'bot' },
  ctaTekst: 'DM ME <b>BOT</b>',
};
const COMMON = { titlovi: 'rijec', glazba: 'glazba/lofi-pozadina.mp3', glazbaGlasnoca: 0.14, ctaHandle: '@perica.i.claude' };
const KUHINJA2 = { perica: [-0.8, 0, 0.1, 0.35], sef: [0.9, 0, 0.2, -0.4] };
const SEF = { perica: null, sef: [0, 0, 0.1] };

// [hr, en, ostalo]
const VIDEI = {
  'p1-perica-se-obogatio': [
    ['Pogledaj me sad, jebote. Jahta. Šampanjac.', 'Look at me now, motherfuckers. Yacht. Champagne.',
      { scene: 'yacht', shot: 'medium', mood: 'smug', ton: 'excited', novac: true,
        title: { hr: ['POV: PERICA', 'SE OBOGATIO'], en: ['POV: PERICA', 'GOT RICH'], hl: ['OBOGATIO', 'RICH'] } }],
    ['I bengalska mačka od pet tisuća eura.', 'And a five thousand euro Bengal cat.', { scene: 'yacht', shot: 'macka', mood: 'smug' }],
    ['Koja me gleda kao da sam joj ukrao jebenu konzervu.', 'Who looks at me like I stole her fucking tuna.',
      { scene: 'yacht', shot: 'macka', macka: 'osuda', ton: 'laughs' }],
    ['Lambo. Žut. Kao moja stara uniforma.', 'Lambo. Yellow. Like my old work uniform.', { scene: 'lambo', shot: 'auto', mood: 'happy' }],
    ['Samo ne znam kako se pali ovo sranje, u pičku materinu.', "I just don't know how to start this piece of shit.",
      { scene: 'lambo', shot: 'medium', mood: 'shock', ton: 'frustrated' }],
    ['Dubai. Pedeset stupnjeva.', 'Dubai. A hundred and twenty degrees.', { scene: 'dubai', shot: 'wide', mood: 'shock' }],
    ['Znojim se kao kod friteze. Ali u Pradi.', 'Sweating like at the fryer. But in Prada.', { scene: 'dubai', shot: 'close', mood: 'smug', novac: true }],
    ['Perice! Budi se, pomfrit ti gori, jebote!', 'Perica! Wake up, your fries are burning, goddammit!',
      { scene: 'kitchen', shot: 'dvoje', likovi: KUHINJA2, speaker: 'sef', mood: 'angry', otherMood: 'bored', ton: 'shouting', big: { hr: 'BUDI SE!', en: 'WAKE UP!' } }],
    ['Jebote… Sanjao sam.', 'Fuck… It was a dream.', { scene: 'kitchen', shot: 'close', mood: 'shock', ton: 'whispers' }],
    ['Ali iz sna sam naučio jedno: botovi rade dok ti spavaš. Napiši mi BOT u DM.',
      'But the dream taught me one thing: bots work while you sleep. DM me BOT.',
      { scene: 'kitchen', shot: 'close', mood: 'smug', gesture: 'point', cta: true, hl: ['BOT'] }],
  ],
  'p2-perica-na-jahti': [
    ['Prvi dan na svojoj jahti, jebote. Ovo je život.', 'First day on my own yacht. This is the fucking life.',
      { scene: 'yacht', shot: 'medium', mood: 'smug', ton: 'excited', title: { hr: ['PRVI DAN', 'NA JAHTI'], en: ['FIRST DAY', 'ON MY YACHT'], hl: ['JAHTI', 'YACHT'] } }],
    ['Deset minuta kasnije…', 'Ten minutes later…', { scene: 'yacht', shot: 'wide', mood: 'neutral', ton: 'whispers', tag: { hr: '10 MINUTA · KASNIJE', en: '10 MINUTES · LATER' } }],
    ['Povraćam preko ograde kao pijani galeb.', "I'm puking over the rail like a drunk seagull.", { scene: 'yacht', shot: 'close', mood: 'sick', ton: 'groaning' }],
    ['A mačka me gleda s gađenjem, u pičku materinu.', 'And the cat is judging me, for fuck’s sake.', { scene: 'yacht', shot: 'macka', macka: 'osuda', ton: 'frustrated' }],
    ['Mačka od pet tisuća eura ima jači želudac od mene.', 'A five grand cat has a stronger stomach than me.', { scene: 'yacht', shot: 'macka', macka: 'osuda', ton: 'laughs' }],
    ['Dobro, jahta nije za mene. Idem u Dubai.', "Okay, yachts aren't for me. Dubai it is.", { scene: 'dubai', shot: 'wide', mood: 'happy' }],
    ['Pedeset stupnjeva. Rastopile mi se jebene japanke.', 'A hundred and twenty degrees. My fucking flip flops melted.', { scene: 'dubai', shot: 'close', mood: 'shock', ton: 'shouting' }],
    ['Znaš šta? Ostajem doma. Klima, kava, laptop.', "You know what? I'm staying home. AC, coffee, laptop.", { scene: 'room', shot: 'close', mood: 'smug', gesture: 'type' }],
    ['I radim botove za firme s kauča.', 'And I build bots for businesses from my couch.', { scene: 'room', shot: 'over', mood: 'neutral', gesture: 'type', phone: { type: 'code' } }],
    ['Hoćeš znati kako? Napiši mi BOT u DM.', 'Want to know how? DM me BOT.', { scene: 'room', shot: 'close', mood: 'happy', gesture: 'point', cta: true, hl: ['BOT'] }],
  ],
  'p3-perica-drive-thru': [
    ['Kad se obogatim, dođem u Lambu na drive-thru u svoj stari jebeni posao.', 'When I get rich, I roll up in a Lambo to the drive-thru at my old fucking job.',
      { scene: 'lambo', shot: 'auto', mood: 'smug', ton: 'excited', title: { hr: ['PLAN KAD SE', 'OBOGATIM'], en: ['MY PLAN WHEN', 'I GET RICH'], hl: ['OBOGATIM', 'RICH'] } }],
    ['Šef me vidi i ispadne mu pljeskavica iz ruke.', 'My old boss sees me and drops the burger patty.',
      { scene: 'kitchen', shot: 'dvoje', likovi: { perica: null, sef: [0.2, 0, 0.2] }, speaker: 'sef', mood: 'shock', silent: true }],
    ['Kaže: Perice, odakle ti to? Jesi prodao bubreg?', "He goes: Perica, where'd you get that? Sell a kidney?",
      { scene: 'kitchen', shot: 'close', likovi: SEF, speaker: 'sef', mood: 'angry', ton: 'angry' }],
    ['Ne, šefe. Radim AI botove za firme.', 'No, boss. I build AI bots for businesses.', { scene: 'lambo', shot: 'medium', mood: 'smug', ton: 'calm' }],
    ['Jedan veliki menu. I nemoj mi pljunuti u pomfrit, jebote.', "One large meal. And don't spit in my fries, asshole.", { scene: 'lambo', shot: 'medium', mood: 'happy' }],
    ['On se samo nasmije…', 'He just smiles…', { scene: 'kitchen', shot: 'close', likovi: SEF, speaker: 'sef', mood: 'smug', silent: true, ton: 'whispers' }],
    ['I pljune mi u pomfrit. U pičku materinu!', 'And spits in my fries. Motherfucker!', { scene: 'lambo', shot: 'close', mood: 'shock', ton: 'shouting' }],
    ['Neke stvari se nikad ne mijenjaju.', 'Some things never change.', { scene: 'lambo', shot: 'medium', mood: 'bored', ton: 'sighs' }],
    ['Hoćeš i ti raditi botove? Napiši mi BOT u DM.', 'Want to build bots too? DM me BOT.', { scene: 'room', shot: 'close', mood: 'happy', gesture: 'point', cta: true, hl: ['BOT'] }],
  ],
};

for (const [name, segs] of Object.entries(VIDEI)) {
  for (const [jez, L] of [['hr', HR], ['en', EN]]) {
    const out = { naziv: `${name} (${jez})`, ...COMMON, ...L, segments: segs.map(([hr, en, o]) => {
      const s = { ...o, text: jez === 'hr' ? hr : en };
      if (o.title) s.title = { lines: o.title[jez], hl: o.title.hl };
      if (o.big) s.big = o.big[jez];
      if (o.tag) s.tag = o.tag[jez];
      return s;
    }) };
    fs.writeFileSync(path.join(__dirname, '..', `${name}-${jez}.json`), JSON.stringify(out, null, 2));
  }
}
console.log('Skripte zapisane.');
