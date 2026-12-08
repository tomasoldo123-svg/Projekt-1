// 10 Peričinih skečeva (HR + EN). Svaki završava s CTA "NAPIŠI BOT U DM" / "DM ME BOT".
//   node skripte/izvor/perica10.js  → skripte/p4…p13-*-{hr,en}.json
// Perica radi na fritezi u Mekiju za 4 € na sat. Kofs mu je frend, Maja (lik 'ana') cura, šef je šef.
// EN: balkanske poznate face zamijenjene općenitim parodijskim likovima (Drake, MrBeast, Kai Cenat, Bublé).
const fs = require('fs');
const path = require('path');

const HR = {
  jezik: 'hr',
  glas: { ime: 'ZLYZToA7aDsMbHwM9AOr', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.12 },
  izgovor: {
    BOT: 'bot', DM: 'di-em', AI: 'ej-aj', Claudeom: 'Klodom', Tinder: 'Tinder', matcheva: 'mečeva', match: 'meč', 'match.': 'meč.',
    stream: 'strim', WC: 've-ce', 'WC.': 've-ce.', Bloodmaster: 'Bladmaster', autotune: 'autotjun', chat: 'čet',
  },
  ctaTekst: 'NAPIŠI <b>BOT</b> U DM',
};
const EN = {
  jezik: 'en',
  glas: { ime: 'TX3LPaxmHKxFdv7VOQHJ', model: 'eleven_v3', voice: { stability: 0.0, similarity_boost: 0.85 }, tempo: 1.06, jezik: 'en' },
  izgovor: {
    BOT: 'bot', 'BOT.': 'bot.', Perica: 'Pereetsa', 'Perica,': 'Pereetsa,', 'Perica.': 'Pereetsa.', 'Perica!': 'Pereetsa!', 'Perica?': 'Pereetsa?',
    Kofs: 'Koffs', 'Kofs.': 'Koffs.', 'Kofs,': 'Koffs,', Maja: 'Maya', 'Maja.': 'Maya.', "Meki's": "Mekee's", "Meki's.": "Mekee's.", Bublé: 'Boublay', 'Bublé.': 'Boublay.',
  },
  ctaTekst: 'DM ME <b>BOT</b>',
};
const COMMON = { titlovi: 'rijec', glazbaGlasnoca: 0.13, ctaHandle: '@perica.i.claude' };

const MAP = { prase: 'kai', grse: 'drake', blood: 'beast', oliver: 'buble' };
const DEF = {
  kitchen: { perica: [0, 0, 0.1] }, room: { pericaHome: [0, 0.05, 0.05] }, salon: { ana: [-0.7, 0, 0], pericaHome: [1.0, 0, 0.3] }, stream: { prase: [0, 0, 0.1] },
  stage: { grse: [0, 0, 0.3] }, yacht: { pericaRich: [-0.2, 0, 0.3] }, lambo: { pericaRich: [-0.15, -0.5, 0.15] }, dubai: { pericaRich: [0, 0, 0.2] },
  bakaKitchen: { baka: [0, 0, 0] }, locker: { perica: [0, 0, 0.9] },
};
function toEn(seg) {
  const eff = seg.samo ? { ...(seg.likovi || {}) } : { ...(DEF[seg.scene] || {}), ...(seg.likovi || {}) };
  const names = Object.keys(eff).filter(k => eff[k]);
  if (!names.some(n => MAP[n])) return seg;
  const likovi = {}; for (const n of names) likovi[MAP[n] || n] = eff[n];
  const sp = seg.speaker || names.find(k => k.startsWith('perica')) || names[0];
  return { ...seg, samo: true, likovi, speaker: MAP[sp] || sp };
}

// prečaci
const S = (hr, en, o = {}, e = {}) => ({ hr, en, o, e });
const SAMO = (n, pos = [0, 0, 0.1]) => ({ samo: true, likovi: { [n]: pos }, speaker: n });
const SAL = n => ({ samo: true, likovi: { [n]: [0.25, 0, 0.2, 0] }, speaker: n });
const SEF = { likovi: { perica: null, sef: [0, 0, 0.1] }, speaker: 'sef' };
const KUH2 = { likovi: { perica: [-0.8, 0, 0.1, 0.35], sef: [0.9, 0, 0.2, -0.4] } };
const T = (hr, en, hl) => [{ title: { lines: hr, hl } }, { title: { lines: en, hl } }];
const POV = (hr, en, hl) => [{ title: { small: 'POV:', lines: hr, hl } }, { title: { small: 'POV:', lines: en, hl } }];
const CTA = (hr, en, o = {}) => S(hr, en, { scene: 'room', shot: 'close', mood: 'happy', gesture: 'point', cta: true, hl: ['BOT'], ...o }, { hl: ['BOT.', 'BOT'] });
const withT = (t, o, e = {}) => [{ ...o, ...t[0] }, { ...e, ...t[1] }];
const ST = (hr, en, t, o, e) => { const [a, b] = withT(t, o, e); return S(hr, en, a, b); };
const CARD = (label, title, sub) => ({ card: { label, title, sub, n: 0, of: 0 } });

const VIDEI = {
  'p4-povisica': { glazba: 'glazba/lofi-pozadina.mp3', segs: [
    ST('Perice, dođi. Zaslužio si povišicu.', "Perica, come here. You've earned a raise.", POV(['ŠEF TI DAJE', 'POVIŠICU'], ['YOUR BOSS GIVES', 'YOU A RAISE'], ['POVIŠICU', 'RAISE']),
      { scene: 'kitchen', shot: 'close', ...SEF, mood: 'happy', ton: 'excited' }),
    S('Konačno, jebote. Tri godine na fritezi.', 'Finally, holy shit. Three years at the fryer.', { scene: 'kitchen', shot: 'close', mood: 'shock', ton: 'excited' }),
    S('Tri centa. Na sat.', 'Three cents. An hour.', { scene: 'kitchen', shot: 'close', ...SEF, mood: 'smug', ton: 'deadpan', big: '+0,03 €' }, { big: '+€0.03' }),
    S('Tri centa.', 'Three cents.', { scene: 'kitchen', shot: 'close', mood: 'bored', ton: 'deadpan' }),
    S('I nemoj sve potrošiti odjednom.', "Don't spend it all in one place.", { scene: 'kitchen', shot: 'close', ...SEF, mood: 'happy', ton: 'cheerfully' }),
    S('Doma sam izračunao. Za Lambu mi treba dvije tisuće osamsto godina rada.', 'At home I did the math. For a Lambo I need to work two thousand eight hundred years.',
      { scene: 'room', shot: 'medium', mood: 'neutral', gesture: 'type', ...CARD('MATEMATIKA', 'LAMBO = 2.847 GOD.', 'uz povišicu od 3 centa') }, { ...CARD('THE MATH', 'LAMBO = 2,847 YRS', 'with my 3 cent raise') }),
    S('Bez pauze za WC.', 'No bathroom breaks.', { scene: 'room', shot: 'close', mood: 'sick', ton: 'sighs' }),
    S('Onda me nazvao Kofs. On radi AI botove za firme.', 'Then Kofs called. He builds AI bots for businesses.', { scene: 'room', shot: 'close', mood: 'neutral', gesture: 'phone', hl: ['botove'] }, { hl: ['bots'] }),
    S('Javio se s jahte. Danas je zaradio moju godišnju plaću.', 'He called from a yacht. Today he made my yearly salary.',
      { scene: 'yacht', shot: 'medium', ...SAMO('kofs', [-0.2, 0, 0.3]), mood: 'happy', silent: true, gesture: 'phone', novac: true, hl: ['godišnju'] }, { hl: ['yearly'] }),
    S('Do ručka.', 'Before lunch.', { scene: 'room', shot: 'close', mood: 'shock', ton: 'whispers' }),
    S('Sutra sam šefu rekao da svoja tri centa može staviti u pičku materinu.', 'Next day I told my boss to shove his three cents up his ass.',
      { scene: 'kitchen', shot: 'dvoje', ...KUH2, mood: 'smug', otherMood: 'shock', ton: 'excited', big: 'OTKAZ' }, { big: 'I QUIT' }),
    CTA('Hoćeš zarađivati kao Kofs, a ne kao ja? Napiši mi BOT u DM.', 'Want to make money like Kofs, not like me? DM me BOT.'),
  ] },

  'p5-tinder': { glazba: 'glazba/lofi-pozadina.mp3', segs: [
    ST('Napravio sam Tinder. U opis sam napisao istinu.', 'I made a Tinder. In my bio I wrote the truth.', POV(['PERICA NA', 'TINDERU'], ['PERICA ON', 'TINDER'], ['TINDERU', 'TINDER']),
      { scene: 'room', shot: 'close', mood: 'smug', gesture: 'phone' }),
    S('Perica, dvadeset četiri. Radim na fritezi. Imam besplatan pomfrit.', 'Perica, twenty four. I work the fryer. I get free fries.',
      { scene: 'room', shot: 'close', mood: 'happy', ...CARD('MOJ PROFIL', 'PERICA, 24', 'friteza u Mekiju · 4 €/sat · besplatan pomfrit') }, { ...CARD('MY PROFILE', 'PERICA, 24', "fryer at Meki's · €4/hour · free fries") }),
    S('Tjedan dana. Nula matcheva.', 'One week. Zero matches.', { scene: 'room', shot: 'close', mood: 'bored', ton: 'deadpan', big: '0' }, { big: '0' }),
    S('Onda jedan match. Moj šef.', 'Then one match. My boss.', { scene: 'room', shot: 'close', mood: 'shock', ton: 'whispers', hl: ['šef.'] }, { hl: ['boss.'] }),
    S('Napisao mi je: vidimo se sutra u šest. Ne kasni.', "He texted: see you tomorrow at six. Don't be late.", { scene: 'kitchen', shot: 'close', ...SEF, mood: 'smug', silent: true }),
    S('Onda sam u opisu promijenio jednu rečenicu.', 'So I changed one line in my bio.', { scene: 'room', shot: 'close', mood: 'angry', gesture: 'type' }),
    S('AI developer. Radim botove za firme.', 'AI developer. I build bots for businesses.',
      { scene: 'room', shot: 'close', mood: 'smug', ...CARD('MOJ PROFIL', 'PERICA, 24', 'AI developer · radim botove za firme') }, { ...CARD('MY PROFILE', 'PERICA, 24', 'AI developer · I build bots for businesses') }),
    S('Tristo matcheva u jednom danu. Mobitel mi se pregrijao.', 'Three hundred matches in one day. My phone overheated.',
      { scene: 'room', shot: 'close', mood: 'shock', gesture: 'phone', hl: ['Tristo'],
        phone: { type: 'notify', items: [{ icon: '❤', title: 'Novi match!', text: 'Ivana ti je poslala poruku' }, { icon: '❤', title: 'Novi match!', text: 'Lucija ti je poslala poruku' }, { icon: '❤', title: 'Novi match!', text: '+298 novih' }] } },
      { hl: ['hundred'], phone: { type: 'notify', items: [{ icon: '❤', title: 'New match!', text: 'Emma sent you a message' }, { icon: '❤', title: 'New match!', text: 'Sophie sent you a message' }, { icon: '❤', title: 'New match!', text: '+298 more' }] } }),
    S('Na spoju me Maja pita: a koje botove radiš?', 'On the date Maja asks: so what bots do you build?', { scene: 'salon', shot: 'wide', speaker: 'ana', mood: 'happy', otherMood: 'happy', silent: true }),
    S('I tada sam shvatio. Ja ne znam raditi botove, jebote.', 'And then it hit me. I have no fucking idea how to build bots.', { scene: 'salon', shot: 'close', ...SAL('pericaHome'), mood: 'shock', ton: 'whispers' }),
    S('Ona kaže: ja znam. Ja radim botove. Zarađujem deset puta više od tebe.', 'She says: I do. I build bots. I make ten times what you make.',
      { scene: 'salon', shot: 'close', ...SAL('ana'), mood: 'smug', silent: true, hl: ['deset'] }, { hl: ['ten'] }),
    S('Platila je večeru. I moj pomfrit.', 'She paid for dinner. And my fries.', { scene: 'salon', shot: 'close', ...SAL('pericaHome'), mood: 'bored', ton: 'deadpan' }),
    CTA('Nemoj biti ja na spoju. Napiši mi BOT u DM i nauči zarađivati.', "Don't be me on a date. DM me BOT and learn to make money."),
  ] },

  'p6-sef-bot': { glazba: 'glazba/lofi-pozadina.mp3', segs: [
    ST('Šef mi kaže: Perice, ti si najgluplji radnik kojeg imam.', "My boss says: Perica, you're the dumbest worker I have.", POV(['NAPRAVIO SI', 'BOTA ZA ŠEFA'], ['YOU BUILT A BOT', 'FOR YOUR BOSS'], ['BOTA', 'BOT']),
      { scene: 'kitchen', shot: 'close', ...SEF, mood: 'angry', ton: 'shouting' }),
    S('Ja sam mu jedini radnik.', "I'm his only worker.", { scene: 'kitchen', shot: 'close', mood: 'bored', ton: 'deadpan' }),
    S('Te večeri sam s Claudeom napravio bota koji radi njegov posao.', 'That night, with Claude, I built a bot that does his job.', { scene: 'room', shot: 'over', mood: 'neutral', gesture: 'type', phone: { type: 'code' } }),
    S('Viče na ljude. Radi rasporede. I ne krade pomfrit.', "It yells at people. Makes schedules. And doesn't steal fries.",
      { scene: 'room', shot: 'close', mood: 'smug', ...CARD('ŠEF-BOT 1.0', 'VIČE TOČNO U 6:00', 'radi rasporede · ne krade pomfrit') }, { ...CARD('BOSS-BOT 1.0', 'YELLS AT 6:00 SHARP', "makes schedules · doesn't steal fries") }),
    S('Pokazao sam ga vlasniku Mekija.', "I showed it to the owner of Meki's.", { scene: 'kitchen', shot: 'close', mood: 'smug', gesture: 'phone' }),
    S('Vlasnik je rekao: ovaj bot je bolji šef od šefa.', 'The owner said: this bot is a better boss than the boss.', { scene: 'kitchen', shot: 'dvoje', ...KUH2, speaker: 'sef', mood: 'happy', otherMood: 'shock', silent: true, hl: ['bolji'] }, { hl: ['better'] }),
    S('Šef je plakao. A bot mu je rekao: ne plačemo na smjeni.', 'My boss cried. And the bot told him: no crying on shift.', { scene: 'kitchen', shot: 'close', ...SEF, mood: 'cry', silent: true }),
    S('Sad šef radi na fritezi. Za četiri eura na sat.', 'Now my boss works the fryer. For four euros an hour.', { scene: 'kitchen', shot: 'close', ...SEF, mood: 'sad', silent: true, drzi: 'pomfrit', hl: ['četiri'] }, { hl: ['four'] }),
    S('A ja šef-bota prodajem drugim firmama.', 'And I sell the boss-bot to other companies.', { scene: 'lambo', shot: 'medium', mood: 'smug', novac: true }),
    S('Jučer mi je bivši šef poslao poruku: Perice, treba ti radnik?', 'Yesterday my ex boss texted me: Perica, you need a worker?', { scene: 'kitchen', shot: 'close', ...SEF, mood: 'sad', silent: true, gesture: 'phone' }),
    S('Rekao sam: imam bota, jebote.', 'I said: I have a bot, dumbass.', { scene: 'lambo', shot: 'close', mood: 'smug', ton: 'deadpan' }),
    CTA('Hoćeš i ti raditi botove koji zarađuju? Napiši mi BOT u DM.', 'Want to build bots that make money too? DM me BOT.'),
  ] },

  'p7-obiteljski-rucak': { glazba: 'glazba/lofi-pozadina.mp3', segs: [
    ST('Obiteljski ručak. Baka svakog pita koliko zarađuje.', 'Family dinner. Grandma asks everyone how much they make.', POV(['OBITELJSKI', 'RUČAK'], ['FAMILY', 'DINNER'], ['RUČAK', 'DINNER']),
      { scene: 'bakaKitchen', shot: 'dvoje', likovi: { baka: [-0.9, 0, 0, 0.35], perica: [0.9, 0, 0.1, -0.4] }, speaker: 'baka', mood: 'happy', otherMood: 'neutral', hrana: 'sarma' }),
    S('Bratić Grše kaže: ja sam reper, imam zlatni mikrofon.', "My cousin Drake says: I'm a rapper. I have Grammys.", { scene: 'stage', shot: 'medium', speaker: 'grse', mood: 'smug', silent: true, drzi: 'mikrofon', tag: 'BRATIĆ GRŠE' }, { tag: 'COUSIN DRAKE' }),
    S('Bratić Bloodmaster kaže: imam milijun pratitelja.', 'My cousin MrBeast says: I gave away a hundred cars this week.', { scene: 'stream', shot: 'medium', ...SAMO('blood'), mood: 'smug', silent: true, tag: 'BRATIĆ BLOODMASTER' }, { tag: 'COUSIN MRBEAST' }),
    S('Baka je presretna. Onda pita mene.', 'Grandma is so proud. Then she asks me.', { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'happy', silent: true }),
    S('Četiri eura na sat. Na fritezi.', 'Four euros an hour. At the fryer.', { scene: 'bakaKitchen', shot: 'close', samo: true, likovi: { perica: [0, 0, 0] }, mood: 'bored', ton: 'deadpan', hl: ['Četiri'] }, { hl: ['Four'] }),
    S('Baka je ustala, otišla u sobu, i vratila se s dvadeset eura.', 'Grandma got up, went to her room, and came back with twenty euros.', { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'sad', silent: true }),
    S('Sine, kupi si nešto za jesti.', 'Sweetie, buy yourself some food.', { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'sad', ton: 'crying' }),
    S('Baka mi od mirovine daje džeparac. Meni. S dvadeset četiri godine, jebote.', "Grandma gives me pocket money. From her pension. I'm twenty four, goddammit.",
      { scene: 'bakaKitchen', shot: 'close', samo: true, likovi: { perica: [0, 0, 0] }, mood: 'cry', ton: 'crying' }),
    S('Te noći sam naučio raditi botove.', 'That night I learned to build bots.', { scene: 'room', shot: 'over', mood: 'angry', gesture: 'type', phone: { type: 'code' } }),
    S('Na idućem ručku, ja sam baki dao dvjesto eura.', 'At the next dinner, I gave grandma two hundred euros.', { scene: 'bakaKitchen', shot: 'dvoje', likovi: { baka: [-0.9, 0, 0, 0.35], pericaRich: [0.9, 0, 0.1, -0.4] }, speaker: 'pericaRich', mood: 'smug', otherMood: 'shock', novac: true, hl: ['dvjesto'] }, { hl: ['hundred'] }),
    S('Baka je plakala. Grše je plakao. Iz drugih razloga.', 'Grandma cried. Drake cried too. For different reasons.', { scene: 'stage', shot: 'close', speaker: 'grse', mood: 'cry', silent: true, ton: 'deadpan' }),
    CTA('Hoćeš da baka bude ponosna na tebe? Napiši mi BOT u DM.', 'Want grandma to be proud of you? DM me BOT.'),
  ] },

  'p8-dubai': { glazba: 'glazba/lofi-pozadina.mp3', segs: [
    ST('Godinu dana sam skupljao pare. Otišao sam u Dubai.', 'I saved for a whole year. I went to Dubai.', POV(['PERICA U', 'DUBAIJU'], ['PERICA IN', 'DUBAI'], ['DUBAIJU', 'DUBAI']),
      { scene: 'dubai', shot: 'medium', samo: true, likovi: { perica: [0, 0, 0.2] }, mood: 'happy', ton: 'excited' }),
    S('Prvi dan sam kupio vodu.', 'First day, I bought a water.', { scene: 'dubai', shot: 'close', samo: true, likovi: { perica: [0, 0, 0.2] }, mood: 'smug' }),
    S('Dvanaest eura. To su tri sata na fritezi.', "Twelve euros. That's three hours at the fryer.",
      { scene: 'dubai', shot: 'close', samo: true, likovi: { perica: [0, 0, 0.2] }, mood: 'shock', ...CARD('RAČUN', 'VODA: 12 €', '= 3 sata na fritezi') }, { ...CARD('RECEIPT', 'WATER: €12', '= 3 hours at the fryer') }),
    S('Za vodu, u pičku materinu.', 'For water, motherfucker.', { scene: 'dubai', shot: 'close', samo: true, likovi: { perica: [0, 0, 0.2] }, mood: 'angry', ton: 'shouting' }),
    S('Drugi dan sam pio vodu iz hotelske kupaonice.', 'Day two, I drank from the hotel bathroom sink.', { scene: 'dubai', shot: 'close', samo: true, likovi: { perica: [0, 0, 0.2] }, mood: 'sick', ton: 'deadpan' }),
    S('Treći dan sam tražio posao na fritezi. Ovdje plaćaju tri eura.', 'Day three, I looked for a fryer job. They pay three euros here.',
      { scene: 'dubai', shot: 'close', samo: true, likovi: { perica: [0, 0, 0.2] }, mood: 'bored', ton: 'sighs', hl: ['tri'] }, { hl: ['three'] }),
    S('Onda sam na plaži vidio Kofsa. Na jahti.', 'Then on the beach I saw Kofs. On a yacht.', { scene: 'yacht', shot: 'medium', ...SAMO('kofs', [-0.2, 0, 0.3]), mood: 'happy', silent: true, hl: ['jahti.'] }, { hl: ['yacht.'] }),
    S('Pitao sam ga kako. Rekao je: botovi, brate.', 'I asked him how. He said: bots, bro.', { scene: 'yacht', shot: 'close', ...SAMO('kofs', [-0.2, 0, 0.3]), mood: 'smug', silent: true, hl: ['botovi,'] }, { hl: ['bots,'] }),
    S('Pustio me na jahtu. Pod uvjetom da mu pržim pomfrit.', 'He let me on the yacht. As long as I fry his fries.',
      { scene: 'yacht', shot: 'dvoje', samo: true, likovi: { kofs: [-0.9, 0, 0.3, 0.35], perica: [0.9, 0, 0.3, -0.35] }, mood: 'bored', otherMood: 'happy', drzi: 'pomfrit' }),
    S('Tako sam u Dubaiju opet bio na fritezi. Ali s pogledom.', 'So in Dubai I was back at the fryer. But with a view.', { scene: 'yacht', shot: 'close', samo: true, likovi: { perica: [-0.2, 0, 0.3] }, mood: 'bored', drzi: 'pomfrit', ton: 'deadpan' }),
    CTA('Hoćeš biti Kofs, a ne Perica? Napiši mi BOT u DM.', 'Want to be Kofs, not Perica? DM me BOT.'),
  ] },

  'p9-ponocna-smjena': { glazba: 'glazba/grad.mp3', segs: [
    ST('Ponoćna smjena u Mekiju. Sam sam. Mir.', "Night shift at Meki's. Just me. Peace and quiet.", POV(['PONOĆNA', 'SMJENA'], ['THE NIGHT', 'SHIFT'], ['SMJENA', 'SHIFT']),
      { scene: 'kitchen', shot: 'close', mood: 'happy', mrak: true, ton: 'calm' }),
    S('Onda Baka Prase upali stream i kaže: ajmo naručiti sve iz Mekija.', "Then Kai Cenat goes live and says: let's order everything from Meki's.", { scene: 'stream', shot: 'medium', speaker: 'prase', mood: 'happy', chat: true, ton: 'excited', tag: 'BAKA PRASE' }, { tag: 'KAI CENAT' }),
    S('Četiristo narudžbi. U pet minuta.', 'Four hundred orders. In five minutes.', { scene: 'kitchen', shot: 'close', mood: 'shock', big: '400', alarm: true }, { big: '400' }),
    S('Sam. Na jednoj fritezi. Jebote.', 'Alone. One fryer. Fuck me.', { scene: 'kitchen', shot: 'close', mood: 'angry', ton: 'frustrated' }),
    S('Chat piše: brže, Perice!', 'Chat is typing: faster, Perica!', { scene: 'stream', shot: 'close', speaker: 'prase', mood: 'happy', silent: true, chat: true }),
    S('Zovem šefa. Šef kaže: to je tvoj problem, ja spavam.', "I call my boss. He says: your problem, I'm sleeping.", { scene: 'kitchen', shot: 'close', ...SEF, mood: 'sleep', silent: true, fx: 'zzz' }),
    S('U tri ujutro izgorjelo je sve. Pomfrit, friteza, i moja volja za životom.', 'By three a.m. everything burned. The fries, the fryer, and my will to live.',
      { scene: 'kitchen', shot: 'close', mood: 'sick', drzi: 'zagoreno', alarm: true, ton: 'deadpan' }),
    S('Prase je rekao: ovo je najbolji stream ikad.', 'Kai said: best stream ever.', { scene: 'stream', shot: 'close', speaker: 'prase', mood: 'cry', konfeti: true, chat: true }),
    S('Dobio sam napojnicu. Pedeset centi.', 'I got one tip. Fifty cents.', { scene: 'kitchen', shot: 'close', mood: 'bored', ton: 'deadpan', big: '0,50 €' }, { big: '€0.50' }),
    S('Sad imam bota koji prima narudžbe. Kad Prase upali stream, bot mu kaže: zatvoreno, brate.', "Now I have a bot that takes orders. When Kai goes live, it tells him: we're closed, bro.",
      { scene: 'room', shot: 'over', mood: 'smug', gesture: 'type', phone: { type: 'code' } }),
    CTA('Hoćeš raditi botove umjesto noćnih smjena? Napiši mi BOT u DM.', 'Want to build bots instead of working night shifts? DM me BOT.'),
  ] },

  'p10-mama-bot': { glazba: 'glazba/lofi-pozadina.mp3', segs: [
    ST('Mama mi piše pedeset poruka dnevno. Pa sam napravio bota da joj odgovara.', 'My mom texts me fifty times a day. So I built a bot to reply to her.',
      POV(['NAPRAVIO SI BOTA', 'DA ODGOVARA MAMI'], ['YOU BUILT A BOT', 'TO TEXT YOUR MOM'], ['MAMI', 'MOM']), { scene: 'room', shot: 'close', mood: 'smug', gesture: 'phone' }),
    S('Rekao sam mu samo: budi pristojan.', 'I only told it: be nice.',
      { scene: 'room', shot: 'over', mood: 'neutral', gesture: 'type', phone: { type: 'chat', prompt: 'Odgovaraj mami umjesto mene. Budi pristojan.', answer: 'Naravno! Od sada sam ja njezin pristojni sin. 🙂' } },
      { phone: { type: 'chat', prompt: 'Reply to my mom for me. Be nice.', answer: "Of course! From now on I'm her polite son. 🙂" } }),
    S('Prvi tjedan, savršeno. Mama je sretna. Ja spavam.', "Week one, perfect. Mom's happy. I'm sleeping.", { scene: 'room', shot: 'close', mood: 'sleep', fx: 'zzz' }),
    S('Drugi tjedan, mama kaže: sine, konačno si pristojan.', 'Week two, mom says: son, you finally have manners.', { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'happy', silent: true, gesture: 'phone', tag: 'MAMA' }, { tag: 'MOM' }),
    S('Treći tjedan, mama kaže da joj je bot najdraže dijete.', 'Week three, mom says the bot is her favorite child.', { scene: 'bakaKitchen', shot: 'close', speaker: 'baka', mood: 'happy', silent: true, fx: 'srce', hl: ['najdraže'] }, { hl: ['favorite'] }),
    S('Bot. Ima dva tjedna. Ja imam dvadeset četiri godine, jebote.', "The bot. It's two weeks old. I'm twenty four, goddammit.", { scene: 'room', shot: 'close', mood: 'shock', ton: 'shouting' }),
    S('Za Božić je mama kupila poklon botu. Meni čarape.', 'For Christmas, mom bought the bot a present. I got socks.', { scene: 'room', shot: 'close', mood: 'bored', ton: 'deadpan', hl: ['čarape.'] }, { hl: ['socks.'] }),
    S('Onda mi je bot poslao poruku.', 'Then the bot texted me.',
      { scene: 'room', shot: 'close', mood: 'shock', gesture: 'phone', phone: { type: 'notify', items: [{ icon: '🤖', blue: true, title: 'Bot', text: 'Brate, mama pita zašto nikad ne dolaziš.' }, { icon: '🤖', blue: true, title: 'Bot', text: 'Rekao sam joj da radiš u Mekiju.' }] } },
      { phone: { type: 'notify', items: [{ icon: '🤖', blue: true, title: 'Bot', text: 'Bro, mom asks why you never visit.' }, { icon: '🤖', blue: true, title: 'Bot', text: "I told her you work at Meki's." }] } }),
    S('Bot me cinkao mami. Moj vlastiti bot, u pičku materinu.', 'The bot snitched on me. My own bot, motherfucker.', { scene: 'room', shot: 'close', mood: 'angry', ton: 'frustrated' }),
    CTA('Hoćeš raditi botove koji zarađuju pare, a ne cinkaju te mami? Napiši mi BOT u DM.', "Want to build bots that make money instead of snitching to your mom? DM me BOT."),
  ] },

  'p11-razgovor-za-posao': { glazba: 'glazba/lofi-pozadina.mp3', segs: [
    ST('Prije tri godine. Razgovor za posao u Mekiju.', "Three years ago. Job interview at Meki's.", POV(['RAZGOVOR', 'ZA POSAO'], ['JOB', 'INTERVIEW'], ['POSAO', 'INTERVIEW']),
      { scene: 'kitchen', shot: 'dvoje', ...KUH2, mood: 'happy', otherMood: 'neutral', ton: 'calm' }),
    S('Šef pita: gdje se vidiš za pet godina?', 'Boss asks: where do you see yourself in five years?', { scene: 'kitchen', shot: 'close', ...SEF, mood: 'neutral' }),
    S('Rekao sam: na jahti.', 'I said: on a yacht.', { scene: 'kitchen', shot: 'close', mood: 'smug', ton: 'confident', hl: ['jahti.'] }, { hl: ['yacht.'] }),
    S('Šef se smijao deset minuta.', 'He laughed for ten minutes.', { scene: 'kitchen', shot: 'close', ...SEF, mood: 'happy', silent: true, ton: 'laughs' }),
    S('Onda je rekao: primljen si. Friteza. Četiri eura.', "Then he said: you're hired. Fryer. Four euros.", { scene: 'kitchen', shot: 'close', ...SEF, mood: 'smug' }),
    S('Tri godine kasnije. I dalje sam na fritezi.', "Three years later. I'm still at the fryer.", { scene: 'kitchen', shot: 'close', mood: 'bored', ton: 'deadpan', drzi: 'pomfrit' }),
    S('Šef me svaki dan pita: kako jahta, Perice?', "Every day he asks: how's the yacht, Perica?", { scene: 'kitchen', shot: 'close', ...SEF, mood: 'smug', ton: 'mocking' }),
    S('Svaki. Jebeni. Dan.', 'Every. Fucking. Day.', { scene: 'kitchen', shot: 'close', mood: 'angry', ton: 'frustrated' }),
    S('Onda sam naučio raditi botove za firme.', 'Then I learned to build bots for businesses.', { scene: 'room', shot: 'over', mood: 'neutral', gesture: 'type', phone: { type: 'code' } }),
    S('Danas sam na jahti. Poslao sam šefu sliku.', "Today I'm on a yacht. I sent my boss a picture.", { scene: 'yacht', shot: 'medium', mood: 'smug', gesture: 'phone', novac: true }),
    S('Šef je odgovorio: dobro, a kad se vraćaš na smjenu?', "He replied: okay, but when are you back on shift?", { scene: 'kitchen', shot: 'close', ...SEF, mood: 'shock', silent: true, gesture: 'phone' }),
    S('Za pet godina, šefe.', 'In five years, boss.', { scene: 'yacht', shot: 'close', mood: 'smug', ton: 'deadpan' }),
    CTA('Hoćeš i ti na jahtu? Napiši mi BOT u DM.', 'Want your own yacht story? DM me BOT.'),
  ] },

  'p12-kupci': { glazba: 'glazba/lofi-pozadina.mp3', segs: [
    ST('Radim na fritezi. Danas sam imao tri kupca koje neću zaboraviti.', "I work the fryer. Today I had three customers I'll never forget.", POV(['RADIŠ U', 'MEKIJU'], ['YOU WORK', "AT MEKI'S"], ['MEKIJU', "MEKI'S"]),
      { scene: 'kitchen', shot: 'close', mood: 'bored', ton: 'deadpan' }),
    S('Prvi je bio Grše. Naručio je pomfrit. Na autotune.', 'First was Drake. He ordered fries. In autotune.',
      { scene: 'kitchen', shot: 'close', ...SAMO('grse'), mood: 'happy', silent: true, fx: 'note', bubble: 'POMFRIIIIT 🎤', tag: 'GRŠE' }, { bubble: 'FRIIIIES 🎤', tag: 'DRAKE' }),
    S('Drugi je bio Bloodmaster. Pitao je imamo li pomfrit bez krumpira.', 'Second was MrBeast. He ordered ten thousand burgers. To give away.',
      { scene: 'kitchen', shot: 'close', ...SAMO('blood'), mood: 'neutral', silent: true, tag: 'BLOODMASTER' }, { tag: 'MRBEAST', hl: ['thousand'] }),
    S('Rekao sam: to je onda samo vruće ulje, brate.', 'I said: sir, we have twelve.', { scene: 'kitchen', shot: 'close', mood: 'bored', ton: 'deadpan' }),
    S('Treći je bio Oliver. Platio je pjesmom.', 'Third was Michael Bublé. He paid with a song.', { scene: 'kitchen', shot: 'close', ...SAMO('oliver'), mood: 'happy', silent: true, fx: 'note', tag: 'OLIVER' }, { tag: 'MICHAEL BUBLÉ' }),
    S('Šef mi je pjesmu odbio od plaće.', 'My boss took the song out of my paycheck.', { scene: 'kitchen', shot: 'close', ...SEF, mood: 'smug', silent: true }),
    S('Kako se pjesma odbija od plaće, u pičku materinu?', 'How do you take a song out of a paycheck, motherfucker?', { scene: 'kitchen', shot: 'close', mood: 'angry', ton: 'shouting' }),
    S('Četiri eura. Toliko košta pjesma.', "Four euros. That's what a song costs.", { scene: 'kitchen', shot: 'close', ...SEF, mood: 'smug', ton: 'deadpan' }),
    S('Znači danas sam radio besplatno. Za Olivera.', 'So today I worked for free. For Bublé.', { scene: 'kitchen', shot: 'close', mood: 'sad', ton: 'sighs' }),
    S('Sutra ne idem. Sutra radim botove.', "Tomorrow I'm not going. Tomorrow I build bots.", { scene: 'room', shot: 'over', mood: 'smug', gesture: 'type', phone: { type: 'code' } }),
    CTA('Hoćeš da ti kupci plaćaju parama, a ne pjesmom? Napiši mi BOT u DM.', 'Want clients who pay in money, not songs? DM me BOT.'),
  ] },

  'p13-majin-tata': { glazba: 'glazba/lofi-pozadina.mp3', segs: [
    ST('Maja me vodi upoznati njezinog tatu.', "Maja's taking me to meet her dad.", POV(['UPOZNAJEŠ', 'NJEZINOG TATU'], ['MEETING', 'HER DAD'], ['TATU', 'DAD']),
      { scene: 'salon', shot: 'wide', mood: 'happy', otherMood: 'happy', ton: 'excited' }),
    S('Otvore se vrata. To je moj šef.', "The door opens. It's my boss.", { scene: 'salon', shot: 'close', ...SAL('sef'), mood: 'shock', silent: true, big: 'ŠEF?!' }, { big: 'BOSS?!' }),
    S('Šef gleda mene. Ja gledam šefa.', 'He looks at me. I look at him.', { scene: 'salon', shot: 'close', ...SAL('pericaHome'), mood: 'shock', ton: 'whispers' }),
    S('Kaže: moja kći i moj radnik za četiri eura?', 'He says: my daughter, with my four-euro employee?', { scene: 'salon', shot: 'close', ...SAL('sef'), mood: 'angry', ton: 'shouting' }),
    S('Četiri eura i tri centa, šefe.', 'Four euros and three cents, sir.', { scene: 'salon', shot: 'close', ...SAL('pericaHome'), mood: 'smug', ton: 'deadpan' }),
    S('Pita me kako ću je uzdržavati.', "He asks how I'm going to provide for her.", { scene: 'salon', shot: 'close', ...SAL('sef'), mood: 'angry', silent: true }),
    S('Rekao sam: pomfritom.', 'I said: with fries.', { scene: 'salon', shot: 'close', ...SAL('pericaHome'), mood: 'happy', ton: 'proud', hl: ['pomfritom.'] }, { hl: ['fries.'] }),
    S('Maja kaže: tata, ja radim botove. Ja ću njega uzdržavati.', "Maja says: dad, I build bots. I'll provide for him.", { scene: 'salon', shot: 'close', ...SAL('ana'), mood: 'smug', silent: true }),
    S('Šef je sjeo. Pitao je koliko zarađuje.', 'He sat down. Asked how much she makes.', { scene: 'salon', shot: 'close', ...SAL('sef'), mood: 'shock', silent: true }),
    S('Pa je pitao može li i on raditi kod nje.', 'Then he asked if he could work for her.', { scene: 'salon', shot: 'close', ...SAL('sef'), mood: 'cry', silent: true }),
    S('Sad mi je šef zaposlenik moje cure. Jebote, kakav obrat.', 'Now my boss works for my girlfriend. What a fucking plot twist.', { scene: 'salon', shot: 'wide', mood: 'smug', otherMood: 'happy', ton: 'excited', konfeti: true }),
    CTA('Hoćeš biti Maja u ovoj priči? Napiši mi BOT u DM.', 'Want to be Maja in this story? DM me BOT.'),
  ] },
};

const pick = (lang, s) => {
  const seg = { ...s.o, text: lang === 'hr' ? s.hr : s.en };
  if (lang === 'hr') return seg;
  for (const k of ['hl', 'tag', 'big', 'title', 'card']) { if (k in s.e) seg[k] = s.e[k]; else delete seg[k]; }
  for (const k of ['bubble', 'phone']) if (k in s.e) seg[k] = s.e[k];
  return toEn(seg);
};
for (const [name, v] of Object.entries(VIDEI)) {
  for (const [lang, L] of [['hr', HR], ['en', EN]]) {
    const segments = v.segs.map(s => pick(lang, s));
    fs.writeFileSync(path.join(__dirname, '..', `${name}-${lang}.json`),
      JSON.stringify({ ...COMMON, ...L, naziv: `${name} (${lang})`, glazba: v.glazba, segments }, null, 2));
  }
}
console.log('Skripte zapisane:', Object.keys(VIDEI).length * 2);
