# Instagram automation for @bigdogg.nl

Claude runs the account through the Windsor.ai for Social Media plugin, on two scheduled tasks:

- **Daily (every day, 07:35 Amsterdam):** reply to new DMs and comments, then draft or render the next
  post from `CALENDAR.md` and publish it. One post a day (`config.json` → `post_days`).
- **Weekly (Sunday evening):** 7-day report on reach, saves, shares and follower growth, plus link clicks
  if they show up. Then adjust the pillar mix and plan the next two weeks in `CALENDAR.md`.

Rules for content, voice, accuracy and approval are in `PLAYBOOK.md`.

## Files

| Path | What |
|---|---|
| `config.json` | Account, approval mode (`required` / `auto`), post days, link-in-bio URL |
| `PLAYBOOK.md` | Voice, pillars, accuracy rule, caption and comment rules |
| `CALENDAR.md` | What gets posted when, and its status |
| `posts/<date>-<slug>/post.json` | Carousel slides (input to `render.js`) |
| `posts/<date>-<slug>/caption.md` | The caption, exactly as it will be published |
| `reels/briefs/` | Recording briefs from ig-reel: what to record, the hook and the on-screen text |
| `reels/inbox/` | Drop app screen recordings here (vertical, under 90 seconds, under ~50 MB) |
| `skills/ig-human/` | Strips AI tells from captions and replies and scores them. Must PASS |
| `skills/ig-reel/` | Scores hooks and times Reel scripts. Used for Reels and carousel covers |
| `reports/` | Weekly reports |
| `render.js` | Renders a post to `out/slide-N.jpg` in BigDogg's colors and Plus Jakarta Sans |

## Render a post by hand

```bash
node marketing/instagram/render.js marketing/instagram/posts/2026-12-16-factuur-checklist
```

## Switching to fully automatic

Set `"approval": "auto"` in `config.json`. Tax facts that changed this year still get a confirmation.

## Promo Reels and sound

- `promo/build.py spec.json out.mp4`: turns screen recordings into a branded promo Reel. Each scene is a trimmed,
  sped-up clip in a rounded window under a header, ending on the logo card. Private details are covered with
  fake-data image patches (`overlay`), never just left in. Keep scene lengths on the 2.4 s bar grid.
- `audio/sound.py mix events.json out.wav`: the BigDogg theme (original, synthesized, same in every Reel) plus
  sound effects (whoosh on cuts, typing, pop, sparkle, ding, cash). Mux it onto the video with ffmpeg.
- Raw screen recordings never go in this repo: they contain real client and personal data.
