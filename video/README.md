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
