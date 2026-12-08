# Perica – generator 3D videa (TikTok / Reels / Shorts)

Iz JSON skripte radi vertikalni MP4 1080x1920 s 3D likom, titlovima riječ po riječ, karticama KORAK 1/2/3,
mobitelom (chat, kod, e-račun, obavijesti), CTA "LINK U OPISU" i zvučnim efektima.

## Pokretanje
```
cd video
npm install
node render.js skripte/b1-perica-mrzi-posao.json                 # video bez glasa
node render.js skripte/b1-perica-mrzi-posao.json --glas glas.mp3  # s tvojim voiceoverom
node render.js skripte/b1-perica-mrzi-posao.json --kadrovi 2,10   # samo slike za brzu provjeru
```
Rezultat ide u `out/`: `.mp4`, `.srt` (titlovi) i `.tajming.txt` (koja rečenica u kojoj sekundi – po tome snimaš glas).

## Polja u skripti (po segmentu)
- `scene`: kitchen | locker | room | salon
- `shot`: wide | medium | close | low | side | over
- `mood`: neutral | bored | angry | shock | happy | smug   (`otherMood` za drugog lika)
- `gesture`: phone | type | point | wave
- `text` + `hl` (riječi u narančastom), `dur` (sekunde, inače se računa samo)
- `title`, `big` ("DAN 1"), `tag` ("PAUZA · 15 MIN"), `card`, `phone`, `cta`
- na vrhu: `handle` (tvoj @profil)

Novi video = kopiraj JSON, promijeni tekstove i scene.

## Novo (v2)
- `"titlovi": "rijec"` – jedna riječ odjednom, velikim slovima (psovke crvene i cenzurirane: J*BOTE). `"cenzura": false` ih ne cenzurira.
- `"glazba": "glazba/lofi-pozadina.mp3"` – pozadinska glazba (originalna, ElevenLabs Music), `"glazbaGlasnoca": 0.16`.
- Glas: izvorni hrvatski glasovi iz ElevenLabs biblioteke – Luka `ZLYZToA7aDsMbHwM9AOr` (zadani), Adnan `FXFcxnjikw0naYO1PPrU`, Karlo `pTD8166KADi6ZFJ5FEXi`, Marko `peXmQaCErbfrWCM5FqjH`.
- `--provjeri` – AI prepiše generirani glas natrag u tekst da provjeriš izgovor.

## Perica "bogat" (3D, HR + EN)
Izvor: `skripte/izvor/perica-bogat.js` → `node skripte/izvor/perica-bogat.js` zapiše `p1…p3-*-hr.json` i `-en.json`.
Render: `node render.js skripte/p1-perica-se-obogatio-hr.json --provjeri --obje` (`--obje` = i verzija bez glazbe).
Nove scene: `yacht` (more, bengalska mačka – `"macka":"osuda"`, shot `macka`), `lambo` (vožnja noću, shot `auto`), `dubai` (krov s bazenom).
Novi likovi: `pericaRich` (naočale, lanac), `sef` (brkovi). `"likovi": {"sef":[x,y,z,rotY], "perica":null}` po segmentu.
`"novac": true` = kiša novca; `"mood":"sick"` = zeleni Perica; shot `dvoje` = široki kadar za dva lika.
Psovke: kamera se trese + bas udarac; titlovi cenzurirani (J*BOTE, K*RAC, F*CK…), glas ne.
Glas `eleven_v3` + `"ton"` po segmentu (shouting, whispers, laughs…); `"jezik":"en"` za engleski.

## "U mom gradu" serija (Perica, friteza u Mekiju za 4 €/h)
Izvor: `skripte/izvor/u-mom-gradu.js` → `node skripte/izvor/u-mom-gradu.js` zapiše `umg1-djed-mraz.json`, `umg2-struja.json`, `umg3-baka-rucak.json`.
Render: `node render.js skripte/umg1-djed-mraz.json --provjeri`. Brzi pregled svih kadrova: `node preview.js skripte/umg1-djed-mraz.json out/pregled.png`.
Novi likovi: `kofs`, `prase`, `blood`, `grse`, `oliver`, `djed`, `baka` (izmišljene karikature).
Nove scene: `xmas`, `fireplace`, `stream`, `basement`, `roof`, `beach` (Hvar), `townNight`, `townDay`, `bakaKitchen`, `stage`, `garage`.
Novi kadrovi: `grupa`, `nebo`, `macka2`. Novi izrazi: `sad`, `cry`, `sleep`.
Nova polja po segmentu: `samo` (samo likovi iz `likovi`), `bubble` (oblačić), `chat` (true | "huss"), `bar` + `barOd` (traka elektrane),
`fx` (note | zzz | srce), `mrak`, `svijeca`, `bicikl`, `spava`, `zarulja`, `agregat`, `pokloni`, `konfeti`, `macka2` (true | "tuzna"),
`drzi` (krumpir | zdravko | lonac | mikrofon | popis), `hrana` (juha | sarma | pohano | kolac | lonac), `krumpiri` (broj), `saonice` (leti | krov),
`bezLaptopa`, `moods` ({lik: izraz}). Glazba: `glazba/bozic.mp3`, `glazba/grad.mp3`, `glazba/lofi-pozadina.mp3` (ElevenLabs Music).

## Huss huss huss = zvučni efekt (ne glas)

Segment `{ huss: 'huss1' | ['huss1','huss2'], hussBoom: true, text: 'Huss huss huss' }` se ne šalje u TTS.
`tts.js` u snimku glasa ubaci tišinu, a `render.js` na to mjesto pusti pravi meme zvuk iz `sfx/`
(`huss1.wav`, `huss2.wav`, `hussboom.wav`). Titl HUSS skače točno na svaki udarac.

## EN verzije i novi likovi

- `jezik: 'en'` u skripti prevodi chat, gledatelje, traku elektrane i obavijesti na mobitelu.
- EN parodijski likovi: `drake`, `speed`, `kai`, `beast`, `buble` (u EN skriptama zamjenjuju Grše, Kofsa, Prase, Bloodmastera, Olivera).
- `skripte/izvor/u-mom-gradu.js` → umg1–3 HR+EN, `skripte/izvor/perica10.js` → p4–p13 HR+EN (svi s CTA BOT).
- `out/lane.sh out/queue.txt` – renderira red skripti (može više paralelnih traka).
