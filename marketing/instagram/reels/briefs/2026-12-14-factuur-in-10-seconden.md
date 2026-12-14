# Reel brief: Een factuur in 10 seconden

**Pillar:** Product · **Length:** about 25 seconds · **Format:** vertical screen recording + voice-over
**Drop the file in:** `marketing/instagram/reels/inbox/factuur-in-10-seconden.mp4`

## Before you record

- **Use a demo account**, not your real administration: no real client names, amounts or addresses on screen.
  The repo is public and the video goes on Instagram.
- **Time the real flow first.** The hook promises 10 seconds, from tapping *AI Factuur* to the created invoice.
  If it takes longer, don't fake it: tell me the real time and I'll rewrite and re-score the hook with that number.
- **Phone settings:** Do Not Disturb on, battery and clock tidy, light mode, Dutch app language.
- **Specs:** 1080×1920 (vertical), MP4, under 90 seconds and under 100 MB.

## Hooks (scored with ig-reel `hookscore.py`)

| Score | Spoken hook | |
|---|---|---|
| **100** | Factuur maken kost je geen 10 minuten. Maar 10 seconden. | **use this** |
| 93.8 | Je factuur maken kost je geen 10 minuten meer, maar 10 seconden. | |
| 81.4 | Stop met facturen invullen, zeg gewoon wat je hebt gedaan. | |

The spoken hook takes about 3.6 seconds, just past the 3-second mark. That's acceptable only because the
on-screen hook card is up at frame 1 and the screen is already moving.

## Beat sheet (ig-reel `beats.py`: 71 words, ~25.8 s at 165 wpm)

| Time | Voice-over | What's on screen |
|---|---|---|
| 0:00 | Factuur maken kost je geen 10 minuten. Maar 10 seconden. | Invoices screen, thumb already moving to the AI button. Card: **10 min → 10 sec** |
| 0:03.6 | AI Factuur. | Tap *AI Factuur*; the "Omschrijf je factuur" screen opens |
| 0:04.4 | Ik zeg gewoon wat ik gedaan heb. | Tap the microphone ("Spreek je tekst in") |
| 0:06.9 | Vijf dagen coaching voor ToraTora. | Speak the prompt; the text appears as you talk |
| 0:08.7 | 95 euro per uur, 8 uur per dag. | Prompt complete in the field |
| 0:11.6 | Genereer. | Tap *Genereer* |
| 0:12.0 | Klant, regels en 21 procent btw staan er al in. | "AI heeft je factuur verwerkt": slow scroll over client and lines |
| 0:15.6 | Totaal 4.598 euro, en ik heb geen enkel vakje aangeraakt. | Hold on the total (€3.800 + €798 btw = €4.598). Card: **€4.598 · 0 vakjes** |
| 0:19.6 | Klopt. Aanmaken. | Tap *Factuur aanmaken* |
| 0:20.4 | Je klant betaalt meteen via iDEAL. | The created invoice with its payment link or QR code |
| 0:22.6 | 30 dagen gratis, link in bio. | Card: **30 dagen gratis · link in bio** |
| 0:24.7 | Tien seconden. Echt. | Back on the finished invoice: loops back to the hook |

Check the prompt really produces 5 × 8 h × €95 = €3.800 excl. btw. If the AI reads it differently,
re-record or change the numbers on the cards to match the screen.

## On-screen cards

Six words or fewer each, inside the safe zone: between y=230 and y=1440, and clear of the right 230 px.
I add these with ffmpeg before posting, so record without them.

1. 0:00–0:03.6 · **10 min → 10 sec**
2. 0:06.9–0:11.6 · **Gewoon inspreken**
3. 0:15.6–0:19.6 · **€4.598 · 0 vakjes**
4. 0:22.6–end · **30 dagen gratis · link in bio**

Captions for the voice-over: most people watch muted first, and I can't transcribe your audio here.
Add auto-captions in CapCut or Instagram's Edits app before exporting, but keep them in the lower part of
the safe zone (around y=1200–1440) so they don't cover the cards.

## Caption (ig-human: 77.5 PASS)

```
Typ of zeg wat je gedaan hebt. BigDogg maakt er een complete factuur van 👇

Ik zei: "5 dagen coaching voor ToraTora, 95 euro per uur, 8 uur per dag." Eén tik op Genereer en je klant, de regels, 21% btw en het totaal van €4.598 staan erin. Jij checkt het even en maakt 'm aan. Je klant betaalt via iDEAL en jij ziet 'm vanzelf op betaald springen.

Hoe lang ben jij nu kwijt aan één factuur? Zet het in de comments.

30 dagen gratis proberen, zonder creditcard. Link in bio.

#zzp #zzper #factureren #freelancer
```

## Scores

- Hook: 100 STRONG
- Script ig-human: 51.7 REVIEW, held back only by BURSTINESS. That measures sentence-length variety and
  marks down short, even lines. They're deliberate here: one short spoken line per beat. Read it aloud;
  if any line sounds written rather than said, change it.
- Caption ig-human: 77.5 PASS
