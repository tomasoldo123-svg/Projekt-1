# Klipovi za LARP videe

Pošalji ih u chat (bilo koja orijentacija, 5–15 s svaki). Ja ih preimenujem i ubacim.
Besplatni izvori bez vodenog žiga: aplikacija **Pexels** ili **Pixabay** (traži pojam, "Download").
Ili tvoje vlastite snimke s putovanja – one su najbolje jer su stvarne.

| Ime | Što tražiti (Pexels) |
|---|---|
| lambo.mp4 | "lamborghini" – auto u vožnji ili parkiran noću |
| lambo2.mp4 | "supercar" – drugi auto / drugi kadar |
| dubai.mp4 | "dubai skyline" ili "burj khalifa" |
| jahta.mp4 | "yacht" – jahta na moru |
| macka.mp4 | "bengal cat" |
| laptop-plaza.mp4 | "laptop beach" ili "laptop pool" |
| voznja.mp4 | "driving sports car" – pogled iz auta |
| grad-noc.mp4 | "city night" – grad noću iz zraka |

Perica klipovi (perica-friteza, perica-pauza, perica-sef) su već gotovi.

Pokretanje: `node larp.js skripte/larp1-zivjeti-ovako.json` (traje ~30 s).

## Trenutni klipovi (Mixkit – besplatna licenca za komercijalnu upotrebu, bez navođenja autora)
lambo=74, lambo2=63, dubai=39451, jahta=4446, vila=4045, macka=49058, laptop-plaza=41183, voznja=52427,
grad-noc=40654, kontrolna=64, parking=66 → https://mixkit.co/free-stock-video/ (ID na kraju URL-a)
Ponovno skidanje: `curl -o lambo.mp4 https://assets.mixkit.co/videos/74/74-1080.mp4`

## Pixabay (aktualno, mapa larp/px – nije u gitu)
Skripte koriste `"klipovi": "larp/px"`. ID-jevi (pixabay.com/videos/…-ID/):
lambo=152184, lambo2=135728, dubai=296958, dubai-fontana=163160, dubai-vatromet=46950, jahta=91774, gliser=114445,
macka=27038, vila=211152, vila-more=78557, avion=180279, novac=179649, rolex=231544, laptop=10822, auto-svjetla=181537.
`"fokus": 0.12` u segmentu pomiče rez lijevo (0) / desno (1) kad je glavni objekt sa strane.
API ključ se NE sprema u repo.

Novi (LARP 3–5): budilica=15629, guzva=98176, brojanje=50622, sampanjac=275054, monako=323513, grad-noc=19627,
rolls=98022, dubai-v2=303794, dubai-more=205449, zlato=69279, bogatas=144452, marina=23064.

## Novo u larp.js
- `"klip": ["a.mp4","b.mp4"]` – segment se reže na više brzih kadrova (uz `"od"` i `"fokus"` kao nizove).
- Udarni zoom na svakom rezu, bijeli bljesak, trešnja ekrana + bas-udarac na psovkama.
- `"ton": "shouting"` (ili angry, whispers, laughs, excited…) – emocija glasa, radi s modelom `eleven_v3`.
- `"tempo": 1.15` u `glas` – ubrza glas bez promjene visine.

Okomiti 4K (LARP 6–8): portofino=221920, novac-party=215096, dubai-v3=362590, jahta-v=363905, jahta-noc=347697,
jahta-v2=351290, sportski=327855, sportski2=377567, plaza=369878, uvala=365921, avion-v=321164,
sampanjac-toranj=360174, pustinja=293681.

## Novi formati (larp.js)
- `"perica": {"lik":"perica","velicina":700,"x":-150,"y":760}` – 3D Perica u kutu priča i reagira (zeleni ekran).
  Po segmentu `"pm"` = raspoloženje (shock, happy, angry, bored, smug), `"pg"` = gesta (point, wave).
- `"gore"` + `"dolje"` umjesto `"klip"` = podijeljeni ekran; `"oznake": ["TI","ON"]`, `"sat": "06:00"`.
- `"ocjena": "9/10"` = veliki broj iskoči (zeleno iznad 10, crveno ako je minus); `"ocjenaKasni"`, `"naslovDo"`.
- `"capY"`, `"ctaY"` = visina titlova i CTA gumba.
