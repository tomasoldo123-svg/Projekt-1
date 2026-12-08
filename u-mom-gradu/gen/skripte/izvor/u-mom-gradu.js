// "U mom gradu" + "Baka te zove na ručak" – Perica radi na fritezi u Mekiju za 4 € na sat.
//   node skripte/izvor/u-mom-gradu.js   → skripte/umg{1,2,3}-*-{hr,en}.json
// Likovi su izmišljene 3D karikature (parodija). Glas je narator, ne glasovi stvarnih osoba.
// "huss huss huss" se NIKAD ne izgovara: segment s huss: 'huss1' | ['huss1','huss2'] (+ hussBoom) pušta pravi
// meme zvučni efekt iz sfx/, a titl HUSS skače na svaki udarac.
// EN verzija: balkanski likovi zamijenjeni općenitim parodijskim likovima koje svi znaju.
const fs = require('fs');
const path = require('path');

const HR = {
  jezik: 'hr',
  glas: { ime: 'ZLYZToA7aDsMbHwM9AOr', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.12 },
  izgovor: {
    stream: 'strim', streamu: 'strimu', Bloodmaster: 'Bladmaster', chat: 'čet', autotune: 'autotjun', online: 'onlajn',
    LED: 'led', subwoofer: 'sabvufer',
  },
};
const EN = {
  jezik: 'en',
  glas: { ime: 'TX3LPaxmHKxFdv7VOQHJ', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.06, jezik: 'en' },
  izgovor: { Perica: 'Pereetsa', 'Perica,': 'Pereetsa,', Bublé: 'Boublay', "Meki's": "Mekee's", 'Zdravko.': 'Zdrahvko.' },
};
const COMMON = { titlovi: 'rijec', glazbaGlasnoca: 0.13 };

// EN: tko koga glumi
const MAP = { prase: 'kai', grse: 'drake', blood: 'beast', kofs: 'speed', oliver: 'buble' };
const DEF = {
  kitchen: { perica: [0, 0, 0.1] }, room: { pericaHome: [0, 0.05, 0.05] }, xmas: { perica: [0, 0, 0.3] }, fireplace: { djed: [0, 0, 0.2] },
  stream: { prase: [0, 0, 0.1] }, basement: { perica: [0, 0, 0.2] }, roof: { djed: [0.4, 0, 0.6] }, beach: { djed: [0, 0, 0.5] },
  townNight: { perica: [0, 0, 0.3] }, townDay: { perica: [0, 0, 0.3] }, bakaKitchen: { baka: [0, 0, 0] }, stage: { grse: [0, 0, 0.3] }, garage: { kofs: [0, 0, 0.2] },
};
function toEn(seg) {
  const eff = seg.samo ? { ...(seg.likovi || {}) } : { ...(DEF[seg.scene] || {}), ...(seg.likovi || {}) };
  const names = Object.keys(eff).filter(k => eff[k]);
  if (!names.some(n => MAP[n])) return seg;
  const likovi = {}; for (const n of names) likovi[MAP[n] || n] = eff[n];
  const out = { ...seg, samo: true, likovi };
  const sp = seg.speaker || names.find(k => k.startsWith('perica')) || names[0];
  out.speaker = MAP[sp] || sp;
  if (seg.drziLik) out.drziLik = MAP[seg.drziLik] || seg.drziLik;
  return out;
}

const KUH_SEF = { perica: [-0.8, 0, 0.1, 0.35], sef: [0.9, 0, 0.2, -0.4] };
const HUSS = 'Huss huss huss', HUSS6 = 'Huss huss huss huss huss huss';
const G5 = { perica: [0, 0, 0.6], prase: [-1.95, 0, 0.1], grse: [-0.98, 0, 0.3], blood: [0.98, 0, 0.3], kofs: [1.95, 0, 0.1] };
const BIKE5 = { perica: [0, 0, 0.6], kofs: [-1.95, 0, 0.2], baka: [-0.98, 0, 0.4], blood: [0.98, 0, 0.4], grse: [1.95, 0, 0.2] };
const DAY5 = { perica: [0, 0, 0.6], prase: [-1.95, 0, 0.1], kofs: [-0.98, 0, 0.3], blood: [0.98, 0, 0.3], grse: [1.95, 0, 0.1] };
const P0 = { samo: true, likovi: { perica: [0, 0, 0] } };

// S(hr, en, opcije, enOpcije) – enOpcije daju EN hl/tag/big/title/bubble
const S = (hr, en, o = {}, e = {}) => ({ hr, en, o, e });
const H = (clips, o = {}, boom = false) => S(clips.length > 1 ? HUSS6 : HUSS, clips.length > 1 ? HUSS6 : HUSS,
  { ...o, huss: clips.length > 1 ? clips : clips[0], ...(boom ? { hussBoom: true } : {}), silent: true }, { hl: [] });

const VIDEI = {
  'umg1-djed-mraz': {
    naziv: ['U mom gradu – Djed Mraz i huss huss huss', 'In my town – Santa and the huss huss huss'],
    glazba: 'glazba/bozic.mp3',
    segs: [
      S('U mom gradu, Djed Mraz ne pita jesi li bio dobar.', "In my town, Santa doesn't ask if you've been good.",
        { scene: 'xmas', shot: 'medium', mood: 'neutral', ton: 'deadpan', title: { lines: ['U MOM GRADU', 'DJED MRAZ JE...'], hl: ['MRAZ'] } },
        { title: { lines: ['IN MY TOWN', 'SANTA IS...'], hl: ['SANTA'] } }),
      S('Pita samo jedno. Znaš li reći…', 'He only asks one thing. Can you say…',
        { scene: 'fireplace', shot: 'close', speaker: 'djed', mood: 'smug', silent: true }),
      H(['huss1', 'huss2'], { scene: 'fireplace', shot: 'close', speaker: 'djed', mood: 'smug' }),
      S('Ako znaš, dobiješ poklon. Ako ne znaš, dobiješ krumpir.', "If you can, you get a present. If you can't, you get a potato.",
        { scene: 'fireplace', shot: 'medium', speaker: 'djed', mood: 'neutral', silent: true, drzi: 'krumpir', hl: ['krumpir.'] }, { hl: ['potato.'] }),
      S('Ja radim na fritezi u Mekiju za četiri eura na sat. Krumpira mi, jebote, ne fali.', "I work the fryer at Meki's for four euros an hour. Potatoes? I've got plenty, goddammit.",
        { scene: 'kitchen', shot: 'close', mood: 'bored', ton: 'sighs', tag: 'PERICA · 4 €/SAT' }, { tag: 'PERICA · €4/HOUR' }),
      S('Prošlog Božića, Baka Prase je upalio stream i rekao:', 'Last Christmas, Kai Cenat went live and said:',
        { scene: 'stream', shot: 'medium', speaker: 'prase', mood: 'smug', silent: true, tag: 'BAKA PRASE', chat: true }, { tag: 'KAI CENAT' }),
      H(['huss1'], { scene: 'stream', shot: 'close', speaker: 'prase', mood: 'shock', chat: 'huss' }, true),
      S('Tako glasno da su susjedi zvali policiju.', 'So loud the neighbors called the cops.',
        { scene: 'stream', shot: 'medium', speaker: 'prase', mood: 'shock', silent: true, chat: 'huss', hl: ['policiju.'] }, { hl: ['cops.'] }),
      S('Dobio je novi kompjuter. Stari je prodao za tri kile ćevapa.', 'He got a new PC. Sold the old one for six pounds of kebab.',
        { scene: 'stream', shot: 'close', speaker: 'prase', mood: 'happy', silent: true, hl: ['ćevapa.'] }, { hl: ['kebab.'] }),
      S('Grše je stavio autotune i izrepao:', 'Drake turned on the autotune and sang:',
        { scene: 'stage', shot: 'medium', speaker: 'grse', mood: 'smug', silent: true, drzi: 'mikrofon', tag: 'GRŠE' }, { tag: 'DRAKE' }),
      H(['huss1'], { scene: 'stage', shot: 'close', speaker: 'grse', mood: 'happy', drzi: 'mikrofon', fx: 'note' }),
      S('Dobio je zlatni mikrofon. Za tri riječi.', 'He won three Grammys. For three words.',
        { scene: 'stage', shot: 'medium', speaker: 'grse', mood: 'smug', silent: true, drzi: 'mikrofon', hl: ['zlatni'] }, { hl: ['three'] }),
      S('Bloodmaster je to samo šapnuo na streamu.', 'MrBeast just whispered it in a video.',
        { scene: 'stream', shot: 'medium', samo: true, likovi: { blood: [0, 0, 0.1] }, speaker: 'blood', mood: 'smug', silent: true, tag: 'BLOODMASTER' }, { tag: 'MRBEAST' }),
      H(['huss2'], { scene: 'stream', shot: 'close', samo: true, likovi: { blood: [0, 0, 0.1] }, speaker: 'blood', mood: 'smug', chat: 'huss' }),
      S('I chat je pao. Ne server. Chat. Ljudi su popadali sa stolica.', 'A hundred million people fell off their chairs. So he gave each of them a new chair.',
        { scene: 'stream', shot: 'close', samo: true, likovi: { blood: [0, 0, 0.1] }, speaker: 'blood', mood: 'bored', silent: true, ton: 'deadpan', chat: 'huss' }, { hl: ['chair.'] }),
      S('Marko Kofs je pokušao, ali je kihnuo na drugom.', 'Speed tried, but he barked on the second one.',
        { scene: 'xmas', shot: 'close', samo: true, likovi: { kofs: [0, 0, 0.3] }, speaker: 'kofs', mood: 'shock', silent: true, tag: 'MARKO KOFS', bubble: 'HUSS... HAPČIH!' },
        { tag: 'SPEED', bubble: 'HUSS... WOOF WOOF!' }),
      S('Djed Mraz ga je pogledao, uzdahnuo, i dao mu krumpir.', 'Santa looked at him, sighed, and handed him a potato.',
        { scene: 'fireplace', shot: 'dvoje', likovi: { djed: [-0.9, 0, 0.1, 0.35], kofs: [0.9, 0, 0.2, -0.4] }, speaker: 'djed', mood: 'angry', otherMood: 'sad', silent: true, drzi: 'krumpir', ton: 'sighs' }),
      S('Kofs je plakao dva dana.', 'Speed cried for two days. Live.',
        { scene: 'xmas', shot: 'close', samo: true, likovi: { kofs: [0, 0, 0.3] }, speaker: 'kofs', mood: 'cry', silent: true }),
      S('Ja to nikad nisam znao reći. Imam četrnaest krumpira u podrumu.', 'I could never say it. I have fourteen potatoes in my basement.',
        { scene: 'basement', shot: 'medium', mood: 'bored', krumpiri: 14, hl: ['četrnaest'] }, { hl: ['fourteen'] }),
      S('Jedan je proklijao. Zove se Zdravko.', 'One of them sprouted. His name is Zdravko.',
        { scene: 'basement', shot: 'close', mood: 'smug', drzi: 'zdravko', krumpiri: 13, ton: 'deadpan', hl: ['Zdravko.'] }, { hl: ['Zdravko.'] }),
      S('Ove godine, Kofs i ja smo napravili plan. Cijeli prosinac smo vježbali.', 'This year, Speed and I made a plan. We practiced all of December.',
        { scene: 'xmas', shot: 'dvoje', likovi: { perica: [-0.9, 0, 0.3, 0.3], kofs: [0.9, 0, 0.3, -0.3] }, mood: 'smug', otherMood: 'smug', bubble: 'huss... huss...' }),
      S('Čak i na fritezi.', 'Even at the fryer.',
        { scene: 'kitchen', shot: 'dvoje', likovi: KUH_SEF, mood: 'happy', otherMood: 'angry', bubble: 'HUSS HUSS!' }),
      S('Šef je rekao: Perice, još jednom to kažeš i ideš van, jebote!', 'My boss said: Perica, say that one more time and you are fired, goddammit!',
        { scene: 'kitchen', shot: 'close', likovi: { perica: null, sef: [0, 0, 0.1] }, speaker: 'sef', mood: 'angry', ton: 'shouting', big: 'VAN!' }, { big: 'FIRED!' }),
      S('Na Badnjak, u ponoć, Djed Mraz je sletio na krov.', 'On Christmas Eve, at midnight, Santa landed on my roof.',
        { scene: 'roof', shot: 'nebo', speaker: 'djed', samo: true, likovi: {}, saonice: 'leti', ton: 'excited' }),
      S('Saonice su mu imale LED svjetla i subwoofer.', 'His sleigh had LED lights and a subwoofer.',
        { scene: 'roof', shot: 'wide', speaker: 'djed', mood: 'smug', silent: true, saonice: 'krov', hl: ['subwoofer.'] }, { hl: ['subwoofer.'] }),
      S('Sišao je kroz dimnjak, otvorio popis i pogledao me.', 'He came down the chimney, opened his list and looked at me.',
        { scene: 'fireplace', shot: 'dvoje', likovi: { djed: [-0.9, 0, 0.1, 0.35], perica: [0.9, 0, 0.2, -0.4] }, speaker: 'djed', mood: 'neutral', otherMood: 'shock', silent: true, drzi: 'popis' }),
      S('Ime?', 'Name?', { scene: 'fireplace', shot: 'close', speaker: 'djed', mood: 'neutral' }),
      H(['huss1'], { scene: 'fireplace', shot: 'close', samo: true, likovi: { perica: [0, 0, 0.2] }, mood: 'shock' }),
      S('Ne, ime, jebote.', 'No. Your NAME, dammit.', { scene: 'fireplace', shot: 'close', speaker: 'djed', mood: 'angry', ton: 'frustrated' }),
      H(['huss2'], { scene: 'fireplace', shot: 'close', samo: true, likovi: { perica: [0, 0, 0.2] }, mood: 'shock' }),
      S('Kofs je šapnuo: brate, to je šest. Treba tri.', "Speed whispered: bro, that's six. It's supposed to be three.",
        { scene: 'fireplace', shot: 'close', samo: true, likovi: { kofs: [0, 0, 0.2] }, speaker: 'kofs', mood: 'shock', ton: 'whispers', hl: ['šest.'] }, { hl: ['six.'] }),
      S('Šest. U kurac.', 'Six. Fuck me.', { scene: 'fireplace', shot: 'close', samo: true, likovi: { perica: [0, 0, 0.2] }, mood: 'bored', ton: 'sighs' }),
      S('Onda je iz kuhinje ušao Oliver, s gitarom.', 'Then Michael Bublé walked out of my kitchen. Freshly defrosted for December.',
        { scene: 'fireplace', shot: 'dvoje', likovi: { djed: [-0.9, 0, 0.1, 0.35], oliver: [0.9, 0, 0.3, -0.35] }, speaker: 'oliver', mood: 'happy', otherMood: 'shock', silent: true, tag: 'OLIVER' },
        { tag: 'MICHAEL BUBLÉ', hl: ['defrosted'] }),
      S('Popeo se na krov i zapjevao:', 'He climbed on the roof and sang:',
        { scene: 'roof', shot: 'wide', samo: true, likovi: { oliver: [0.4, 0, 0.6] }, speaker: 'oliver', mood: 'happy', silent: true, saonice: 'krov', fx: 'note' }),
      H(['huss1', 'huss2'], { scene: 'roof', shot: 'wide', samo: true, likovi: { oliver: [0.4, 0, 0.6] }, speaker: 'oliver', mood: 'happy', saonice: 'krov', fx: 'note' }, true),
      S('Tako lijepo da su se sobovi rasplakali.', 'So beautifully that the reindeer started crying.',
        { scene: 'roof', shot: 'wide', samo: true, likovi: { oliver: [0.4, 0, 0.6] }, speaker: 'oliver', mood: 'happy', silent: true, saonice: 'krov', fx: 'srce' }),
      S('Djed Mraz je sjeo na kauč i rekao: tristo godina čekam da netko to kaže kako treba.', 'Santa sat on my couch and said: three hundred years I waited for someone to do it right.',
        { scene: 'fireplace', shot: 'close', speaker: 'djed', mood: 'cry', ton: 'crying', fx: 'srce' }),
      S('I od tada Oliver vozi saonice, a Djed Mraz je na Hvaru.', 'Now Bublé drives the sleigh, and Santa retired to an island in Croatia.',
        { scene: 'beach', shot: 'medium', speaker: 'djed', mood: 'happy', silent: true, hl: ['Hvaru.'] }, { hl: ['Croatia.'] }),
      S('Ove godine svi su dobili poklon. Čak i mačka.', 'This year everybody got a present. Even the cat.',
        { scene: 'xmas', shot: 'grupa', likovi: { perica: null, prase: [-1.95, 0, 0.1], grse: [-0.65, 0, 0.3], blood: [0.65, 0, 0.3], kofs: [1.95, 0, 0.1] }, speaker: 'grse', mood: 'happy', otherMood: 'happy', silent: true,
          pokloni: true, konfeti: true, macka2: true }),
      S('A ja? Ja sam dobio krumpir. Petnaesti.', 'And me? I got a potato. Number fifteen.',
        { scene: 'basement', shot: 'close', mood: 'bored', drzi: 'krumpir', ton: 'deadpan', hl: ['Petnaesti.'] }, { hl: ['fifteen.'] }),
      S('Barem znam što ću s njim. Pomfrit, u pičku materinu.', 'At least I know what to do with it. Fries, motherfucker.',
        { scene: 'kitchen', shot: 'close', mood: 'angry', drzi: 'krumpir', ton: 'frustrated' }),
      S('Što ti želiš za Božić? Napiši u komentar.', 'What do you want for Christmas? Tell me in the comments.',
        { scene: 'xmas', shot: 'grupa', likovi: G5, mood: 'happy', otherMood: 'happy', gesture: 'wave', konfeti: true, ton: 'excited', hl: ['komentar.'] }, { hl: ['comments.'] }),
      H(['huss1'], { scene: 'xmas', shot: 'grupa', likovi: G5, mood: 'smug', otherMood: 'smug', konfeti: true }, true),
    ],
  },

  'umg2-struja': {
    naziv: ['U mom gradu – nestane struje kad Prase upali stream', 'In my town – the power goes out when Kai goes live'],
    glazba: 'glazba/grad.mp3',
    segs: [
      S('U mom gradu, struja nestane svaki put kad Baka Prase upali stream.', 'In my town, the power goes out every time Kai Cenat goes live.',
        { scene: 'townNight', shot: 'medium', samo: true, likovi: { prase: [0, 0, 0.3] }, speaker: 'prase', mood: 'smug', silent: true, mrak: true, ton: 'deadpan', title: { lines: ['U MOM GRADU', 'NEMA STRUJE'], hl: ['STRUJE'] } },
        { title: { lines: ['IN MY TOWN', 'NO POWER'], hl: ['POWER'] } }),
      S('Cijeli grad zna: kad se ugase svjetla, Prase je online.', 'The whole town knows: when the lights go out, Kai is online.',
        { scene: 'stream', shot: 'close', speaker: 'prase', mood: 'smug', silent: true, chat: true, tag: 'BAKA PRASE' }, { tag: 'KAI CENAT' }),
      S('A ja radim na fritezi u Mekiju za četiri eura na sat. Bez struje.', "And I work the fryer at Meki's for four euros an hour. With no power.",
        { scene: 'kitchen', shot: 'dvoje', likovi: KUH_SEF, mood: 'bored', otherMood: 'angry', mrak: true, ton: 'sighs', tag: 'PERICA · 4 €/SAT' }, { tag: 'PERICA · €4/HOUR' }),
      S('Šef kaže: Perice, mahaj rukama iznad ulja, možda se zagrije, jebote!', 'My boss says: Perica, wave your hands over the oil, maybe it heats up, goddammit!',
        { scene: 'kitchen', shot: 'close', likovi: { perica: null, sef: [0, 0, 0.1] }, speaker: 'sef', mood: 'angry', mrak: true, ton: 'shouting' }),
      S('Mahao sam dva sata. Za osam eura.', 'I waved for two hours. For eight euros.',
        { scene: 'kitchen', shot: 'close', mood: 'bored', gesture: 'wave', mrak: true, ton: 'deadpan', hl: ['osam'] }, { hl: ['eight'] }),
      S('Moja baka kuha ručak uz svijeću od dvije tisuće devetnaeste. I psuje. Puno psuje.', 'My grandma cooks lunch by a candle from twenty nineteen. And she swears. A lot.',
        { scene: 'bakaKitchen', shot: 'medium', speaker: 'baka', mood: 'angry', mrak: true, svijeca: true, silent: true, bubble: '#@!%&!!' }),
      S('Bloodmaster je kupio agregat. Bio je toliko glasan da se probudio susjedni grad.', 'MrBeast bought a generator. So loud it woke up the next town. So he bought the next town.',
        { scene: 'townNight', shot: 'medium', samo: true, likovi: { blood: [-0.4, 0, 0.3] }, speaker: 'blood', mood: 'smug', silent: true, agregat: true, mrak: true, tag: 'BLOODMASTER' }, { tag: 'MRBEAST' }),
      S('Grše je repao u mraku, pa nitko nije znao tko repa. Dobio je tri prijave za duha.', 'Drake rapped in the dark, so nobody knew who was rapping. Three people reported a ghostwriter.',
        { scene: 'stage', shot: 'medium', speaker: 'grse', mood: 'neutral', mrak: true, silent: true, tag: 'GRŠE', bubble: 'BUUU?' }, { tag: 'DRAKE', bubble: 'BOOO?', hl: ['ghostwriter.'] }),
      S('Oliver je pjevao na ulici, da ljudima ne bude tužno.', 'Michael Bublé sang in the street, so nobody would feel sad.',
        { scene: 'townNight', shot: 'medium', samo: true, likovi: { oliver: [0, 0, 0.3] }, speaker: 'oliver', mood: 'happy', silent: true, mrak: true, fx: 'note', tag: 'OLIVER' }, { tag: 'MICHAEL BUBLÉ' }),
      S('Ljudima nije bilo tužno. Mačkama je bilo.', 'People were fine. The cats were not.',
        { scene: 'townNight', shot: 'macka2', samo: true, likovi: { oliver: [-0.6, 0, 0.3] }, speaker: 'oliver', silent: true, macka2: 'tuzna', mrak: true, ton: 'deadpan' }),
      S('Jedino je Marko Kofs imao plan.', 'Only Speed had a plan.',
        { scene: 'garage', shot: 'close', speaker: 'kofs', mood: 'smug', silent: true, tag: 'MARKO KOFS' }, { tag: 'SPEED' }),
      S('Spojio je bicikl na dinamo. Kad vozi, struja ide.', 'He hooked a bike up to a dynamo. When he pedals, the power runs.',
        { scene: 'garage', shot: 'medium', speaker: 'kofs', mood: 'happy', silent: true, bicikl: true }),
      S('Vozio je jedanaest minuta. Upalila se jedna žarulja.', 'He pedaled for eleven minutes. One light bulb turned on.',
        { scene: 'garage', shot: 'medium', speaker: 'kofs', mood: 'happy', silent: true, bicikl: true, zarulja: true, hl: ['jedna'] }, { hl: ['One'] }),
      S('Kofs je zaspao. Žarulja se ugasila.', 'Speed fell asleep. The bulb went out.',
        { scene: 'garage', shot: 'medium', speaker: 'kofs', mood: 'sleep', silent: true, bicikl: true, spava: true, mrak: true, fx: 'zzz', ton: 'deadpan' }),
      S('Jebeš ga.', 'Fuck it.', { scene: 'kitchen', shot: 'close', mood: 'bored', ton: 'sighs' }),
      S('Onda je Prase najavio najveći stream u povijesti grada.', 'Then Kai announced the biggest stream in the history of our town.',
        { scene: 'stream', shot: 'medium', speaker: 'prase', mood: 'happy', chat: true, ton: 'excited' }),
      S('Cilj: skupiti pare za novu elektranu. Ali trebalo je izdržati cijelu noć.', 'The goal: raise money for a new power plant. But we had to last the whole night.',
        { scene: 'stream', shot: 'close', speaker: 'prase', mood: 'neutral', bar: 0.08, barOd: 0 }),
      S('I tako je cijeli grad sjeo na bicikle. Čak i ja, nakon smjene na fritezi.', 'So the whole town got on bikes. Even me, after my shift at the fryer.',
        { scene: 'townNight', shot: 'grupa', samo: true, likovi: BIKE5, mood: 'bored', otherMood: 'neutral', bicikl: true }),
      S('Moja baka je vozila u papučama i psovala sve svece redom.', 'My grandma rode in her slippers, cursing every saint in order.',
        { scene: 'townNight', shot: 'close', samo: true, likovi: { baka: [0, 0, 0.3] }, speaker: 'baka', mood: 'angry', bicikl: true, silent: true, bubble: '#@!%&!!' }),
      S('Bloodmaster je vozio unatrag. Nitko ne zna zašto. Ni on.', 'MrBeast rode backwards. Nobody knows why. Not even him.',
        { scene: 'townNight', shot: 'wide', samo: true, likovi: { blood: [0, 0, 0.3, 2.5] }, speaker: 'blood', bicikl: true, silent: true, ton: 'deadpan' }),
      S('I svaki put kad bi netko posustao, cijeli grad bi viknuo:', 'And every time someone slowed down, the whole town would yell:',
        { scene: 'townNight', shot: 'grupa', samo: true, likovi: BIKE5, mood: 'neutral', otherMood: 'neutral', bicikl: true, ton: 'excited' }),
      H(['huss1', 'huss2'], { scene: 'townNight', shot: 'grupa', samo: true, likovi: BIKE5, mood: 'shock', otherMood: 'shock', bicikl: true }, true),
      S('U pet ujutro, chat je pisao samo jedno.', 'At five in the morning, the chat was typing only one thing.',
        { scene: 'stream', shot: 'medium', speaker: 'prase', mood: 'sleep', silent: true, chat: 'huss', bar: 0.86, barOd: 0.45 }),
      H(['huss1'], { scene: 'stream', shot: 'close', speaker: 'prase', mood: 'sleep', chat: 'huss', bar: 0.9, barOd: 0.86 }),
      S('U šest, Prase je rekao: ljudi... uspjeli smo, u pičku materinu.', 'At six, Kai said: chat... we did it, motherfucker.',
        { scene: 'stream', shot: 'close', speaker: 'prase', mood: 'cry', bar: 1, barOd: 0.9, konfeti: true, ton: 'crying' }),
      S('Sagradili smo elektranu. Svjetla više nikad nisu nestala.', 'We built the power plant. The lights never went out again.',
        { scene: 'townDay', shot: 'grupa', samo: true, likovi: DAY5, mood: 'happy', otherMood: 'happy', konfeti: true, ton: 'excited' }),
      S('Ali svake večeri u ponoć, cijeli grad i dalje malo vozi bicikl.', 'But every night at midnight, the whole town still rides the bikes a little.',
        { scene: 'townNight', shot: 'grupa', samo: true, likovi: { perica: [0, 0, 0.6], kofs: [-1.6, 0, 0.3], baka: [1.6, 0, 0.3] }, mood: 'neutral', otherMood: 'happy', bicikl: true, ton: 'emotional' }),
      S('Ne zbog struje. Nego zato što nam fali.', 'Not for the power. Because we miss it.',
        { scene: 'townNight', shot: 'close', samo: true, likovi: { baka: [0, 0, 0.3] }, speaker: 'baka', mood: 'sad', silent: true, fx: 'srce' }),
      S('A kad se negdje ipak ugasi svjetlo, znamo da je samo Kofs opet zaspao na biciklu.', 'And when a light does go out somewhere, we know Speed fell asleep on his bike again.',
        { scene: 'garage', shot: 'medium', speaker: 'kofs', mood: 'sleep', silent: true, bicikl: true, spava: true, mrak: true, fx: 'zzz', ton: 'deadpan' }),
      S('Kad je tebi zadnji put nestalo struje? Napiši u komentar.', 'When did your power last go out? Tell me in the comments.',
        { scene: 'townDay', shot: 'grupa', samo: true, likovi: DAY5, mood: 'happy', otherMood: 'happy', gesture: 'wave', ton: 'excited', hl: ['komentar.'] }, { hl: ['comments.'] }),
      H(['huss1'], { scene: 'townDay', shot: 'grupa', samo: true, likovi: DAY5, mood: 'smug', otherMood: 'smug' }, true),
    ],
  },

  'umg3-baka-rucak': {
    naziv: ['POV: Baka te zove na ručak', 'POV: Grandma invites you to lunch'],
    glazba: 'glazba/lofi-pozadina.mp3',
    segs: [
      S('Upravo si završio smjenu na fritezi. Baka te zove na ručak.', 'You just finished your shift at the fryer. Grandma invites you to lunch.',
        { scene: 'kitchen', shot: 'close', mood: 'bored', gesture: 'phone', ton: 'deadpan', title: { small: 'POV:', lines: ['BAKA TE ZOVE', 'NA RUČAK'], hl: ['RUČAK'] } },
        { title: { small: 'POV:', lines: ['GRANDMA INVITES', 'YOU TO LUNCH'], hl: ['LUNCH'] } }),
      S('Ti si već pojeo tri burgera. Ona to ne zna.', "You already ate three burgers. She doesn't know that.", { scene: 'kitchen', shot: 'close', mood: 'smug', hl: ['tri'] }, { hl: ['three'] }),
      S('Ne smije znati.', 'She can never know.', { scene: 'kitchen', shot: 'close', mood: 'shock', ton: 'whispers' }),
      S('Sjedneš. Dobiješ juhu. Pojedeš juhu.', 'You sit down. You get soup. You eat the soup.', { scene: 'bakaKitchen', shot: 'medium', ...P0, mood: 'neutral', hrana: 'juha' }),
      S('Dobiješ sarmu. Kažeš da si sit.', "You get cabbage rolls. You say you're full.", { scene: 'bakaKitchen', shot: 'close', ...P0, mood: 'neutral', hrana: 'sarma', hl: ['sarmu.'] }, { hl: ['full.'] }),
      S('Ona kaže: ma nisi.', 'She says: no you are not.', { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'angry', ton: 'annoyed' }),
      S('Kako ona zna bolje od tebe, jebote?', 'How the fuck does she know better than you?', { scene: 'bakaKitchen', shot: 'close', ...P0, mood: 'bored', ton: 'sarcastic' }),
      S('Pojedeš sarmu. Dobiješ pohano.', 'You eat the rolls. You get schnitzel.', { scene: 'bakaKitchen', shot: 'close', ...P0, mood: 'neutral', hrana: 'pohano', hl: ['pohano.'] }, { hl: ['schnitzel.'] }),
      S('Kažeš da si na dijeti. Ona kaže da si kost i koža.', "You say you're on a diet. She says you're skin and bones.", { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'sad', silent: true }),
      S('Imaš devedeset kila. Od pomfrita.', 'You weigh two hundred pounds. Of fries.', { scene: 'bakaKitchen', shot: 'close', ...P0, mood: 'bored', ton: 'deadpan', hl: ['devedeset'] }, { hl: ['two', 'hundred'] }),
      S('Pojedeš pohano. Dobiješ kolač.', 'You eat the schnitzel. You get cake.', { scene: 'bakaKitchen', shot: 'close', ...P0, mood: 'shock', hrana: 'kolac', hl: ['kolač.'] }, { hl: ['cake.'] }),
      S('Kolač, u pičku materinu.', 'Cake. Motherfucker.', { scene: 'bakaKitchen', shot: 'close', ...P0, mood: 'sick', hrana: 'kolac', ton: 'sighs' }),
      S('Otkopčaš hlače. Ona pita jesi li bolestan.', "You unbutton your pants. She asks if you're sick.", { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'shock', silent: true }),
      S('Nisi. Ali uskoro ćeš biti.', "You're not. But you will be.", { scene: 'bakaKitchen', shot: 'close', ...P0, mood: 'sick', ton: 'deadpan' }),
      S('Kažeš da moraš ići. Ona kaže: čekaj, samo da ti spakiram.', 'You say you have to go. She says: wait, let me pack you something.',
        { scene: 'bakaKitchen', shot: 'dvoje', likovi: { baka: [-0.9, 0, 0, 0.35], perica: [0.9, 0, 0.1, -0.4] }, speaker: 'baka', mood: 'happy', otherMood: 'sick', silent: true }),
      S('Spakira ti četiri kile hrane. U lonac.', 'She packs you ten pounds of food. In a pot.', { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'happy', drzi: 'lonac', silent: true, hl: ['lonac.'] }, { hl: ['pot.'] }),
      S('Lonac koji moraš vratiti.', 'A pot you have to bring back.', { scene: 'bakaKitchen', shot: 'close', ...P0, mood: 'shock', drzi: 'lonac' }),
      S('Znači, moraš opet doći.', 'Which means you have to come back.', { scene: 'bakaKitchen', shot: 'close', ...P0, mood: 'shock', ton: 'whispers' }),
      S('Ona je to znala. Ona je uvijek znala.', 'She knew. She always knew.', { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'smug', silent: true, ton: 'deadpan' }),
      S('Doma se baciš na krevet i kažeš: nikad više.', 'At home you collapse on the bed and say: never again.', { scene: 'room', shot: 'close', bezLaptopa: true, mood: 'sick' }),
      S('Zazvoni mobitel. Baka.', 'Your phone rings. Grandma.', { scene: 'room', shot: 'close', bezLaptopa: true, mood: 'shock', gesture: 'phone', big: 'BAKA' }, { big: 'GRANDMA' }),
      S('Kaže da u nedjelju radi janjetinu.', "She says she's making lamb on Sunday.", { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'happy', gesture: 'phone', silent: true, hl: ['janjetinu.'] }, { hl: ['lamb'] }),
      S('Kažeš da ne možeš. Imaš smjenu.', "You say you can't. You have a shift.", { scene: 'room', shot: 'close', bezLaptopa: true, mood: 'bored', ton: 'sighs' }),
      S('Već si na biciklu.', "You're already on your bike.", { scene: 'townDay', shot: 'dvoje', samo: true, likovi: { pericaHome: [-0.9, 0, 0.3], kofs: [0.9, 0, 0.3] }, mood: 'happy', otherMood: 'happy', bicikl: true, ton: 'deadpan' }),
      S('Kofs vozi s tobom. I on mora vratiti lonac.', 'Speed rides with you. He has a pot to return too.',
        { scene: 'townDay', shot: 'close', samo: true, likovi: { kofs: [0, 0, 0.3] }, speaker: 'kofs', mood: 'bored', drzi: 'lonac', silent: true, ton: 'whispers' }),
      S('Pošalji ovo nekome čija baka ima njegov lonac.', 'Send this to someone whose grandma still has their pot.',
        { scene: 'bakaKitchen', shot: 'dvoje', samo: true, likovi: { baka: [0, 0, 0], perica: [-1.1, 0, 0.3, 0.3], kofs: [1.1, 0, 0.3, -0.3] }, speaker: 'baka', mood: 'happy', otherMood: 'happy', hrana: 'lonac', silent: true, ton: 'excited', hl: ['lonac.'] },
        { hl: ['pot.'] }),
    ],
  },
};

const pick = (lang, s) => {
  const seg = { ...s.o, text: lang === 'hr' ? s.hr : s.en };
  if (lang === 'hr') return seg;
  for (const k of ['hl', 'tag', 'big', 'title']) { if (k in s.e) seg[k] = s.e[k]; else delete seg[k]; }
  if ('bubble' in s.e) seg.bubble = s.e.bubble;
  return toEn(seg);
};
for (const [name, v] of Object.entries(VIDEI)) {
  for (const [lang, L] of [['hr', HR], ['en', EN]]) {
    const segments = v.segs.map(s => pick(lang, s));
    fs.writeFileSync(path.join(__dirname, '..', `${name}-${lang}.json`),
      JSON.stringify({ ...COMMON, ...L, naziv: v.naziv[lang === 'hr' ? 0 : 1], glazba: v.glazba, segments }, null, 2));
  }
}
console.log('Skripte zapisane:', Object.keys(VIDEI).map(n => n + '-{hr,en}').join(', '));
