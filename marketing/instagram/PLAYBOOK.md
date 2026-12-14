# @bigdogg.nl Instagram playbook

The scheduled tasks read this file before each run. It defines what the account posts and how.

## Mission

Grow followers among Dutch freelancers (zzp'ers), post content they save and share, and turn them into
paying BigDogg customers (30-day free trial, then €9,99/month).

## Audience

Dutch zzp'ers: creatives, developers, consultants and tradespeople in their first five years, who dread
admin, btw and the tax return. Mostly on their phones, between jobs.

## Voice

- **Dutch, informal "je"**, like a sharp accountant friend: direct, warm, a bit dry. No corporate tone.
- Short sentences. One idea per slide.
- Help first, sell last: the product appears on the final slide and in the caption's last paragraph only.
- No fear-mongering about the Belastingdienst, and no promises about tax savings.

## Content pillars (rotate)

| Pillar | Share | Examples |
|---|---|---|
| Kennis (know-how) | 40% | Invoice requirements, btw deadlines, KOR, deductible costs, urencriterium |
| Geld (money) | 20% | Setting your hourly rate, reserving for tax, getting paid faster |
| Product | 25% | Reels made from app screen recordings: AI invoice in 30 seconds, btw return in one click, PDF import |
| Herkenning (relatable) | 15% | Freelancer life, admin memes as text posts, polls in captions |

Timely topics take priority: btw deadlines (end of the month after each quarter), the income tax return
(1 March to 1 May), the year-end close.

## Accuracy rule (non-negotiable)

BigDogg is a finance brand: one wrong tax fact costs more trust than ten good posts earn.

- Check **every** tax rule, amount, percentage and deadline against belastingdienst.nl or kvk.nl
  **for the current year** before drafting. Amounts change every 1 January.
- Name the source on the last line of the caption ("Bron: Belastingdienst, …").
- If a fact can't be verified, drop it or pick another topic. Never guess.
- No individual tax advice. For edge cases, write "check je eigen situatie met de Belastingdienst of een adviseur".

## Formats

- **Carousel** (default): 4–7 slides, rendered with `render.js` from `posts/<date>-<slug>/post.json`.
  Slide types: `cover`, `list`, `text`, `cta`. Wrap a word in `*stars*` to show it in gold. Always end with
  a `cta` slide. If render.js reports overflow, shorten the text.
- **Reel**: from a screen recording in `reels/inbox/`, matched to its brief in `reels/briefs/`. A recording in
  the inbox goes out on the next run, ahead of the planned carousel. Before posting, burn in the brief's
  on-screen cards with ffmpeg `drawtext` (Plus Jakarta Sans from `assets/fonts`, inside the safe zone, at the
  brief's timings), check a few frames with ffprobe/ffmpeg screenshots, and commit the edited file so its raw
  URL exists. Use the brief's caption. After publishing, move the file to `reels/used/`.

## Captions

1. Hook line (it shows before "meer").
2. 2–4 short paragraphs of value.
3. A save/share prompt ("Bewaar dit voor je volgende aangifte").
4. CTA: "30 dagen gratis, geen creditcard nodig. Link in bio."
5. Source line when the post contains facts.
6. 3–4 hashtags: one broad (#zzp or #ondernemen) plus specific ones (#btwaangifte #factureren).
   Five or more counts as a hashtag wall and fails ig-human.

## Quality gates (skills in `skills/`)

Run these before anything is shown for approval or published. Read each skill's SKILL.md the first time.

1. **Every caption, comment reply and Reel script → `ig-human`.** Run `humanize.py`, rewrite the
   structural tells it flags by hand, then run `detect.py` until the verdict is PASS. Two rounds is normal.
   If it takes five, write a new draft. Show the score with the text.
2. **Every carousel cover title → `ig-reel`'s `hookscore.py`.** The cover is the hook. Write three
   options from different formulas in `skills/ig-reel/hooks.json`, score them, and use the winner.
   Under 50 means none of them is the hook yet.
3. **Every Reel → `ig-reel`.** For each `needs-reel` row in CALENDAR.md, write a recording brief in
   `reels/briefs/<date>-<slug>.md`: three scored hooks with the winner, the beat sheet from
   `beats.py` (15–30 seconds), the on-screen text cards with timings, and exactly what to show
   in the app. The founder records from the brief and drops the video in `reels/inbox/`.

## Comments

- Reply to every genuine comment within a day, in Dutch, in the brand voice, in at most 2 sentences.
- Questions about someone's own tax situation: give the general rule plus the source, and don't advise.
- Hide spam and scams. Never delete critical comments; answer them calmly.
- Never promise features that don't exist. Check the app's Play Store listing in `play_store/` when unsure.

## Comments

The free Windsor.ai plan caches each `get_data` query, and a cached comment read can be hours old
(`cache_age` in the response, in seconds), while `media_comments_count` is current. Read comments with
this field set, which came back fresh on 2026-12-14 when the shorter set was stale:
`["comment_id","comment_text","comment_timestamp","comment_username","media_permalink"]` with
`date_from` two days ago and `date_to` tomorrow. If `cache_age` is still large, change the date range by a
day and read again. If a post's count is still higher than the rows you can read, note it in the run
summary ("N comments not readable yet") so the founder can answer them in the app.

Reply with `execute_action` → `reply_to_comment` (`params`: `comment_id`, `message`). Answer in the
commenter's language. Skip comments by bigdogg.nl itself and ones already answered (a reply from
bigdogg.nl with that `comment_parent_id`). For replies under about 40 words, ig-human reports burstiness
as "too short to judge"; that alone doesn't block a reply if every other signal scores 75 or higher.
Never promise launch dates, new countries or features.

## DMs

**Currently unavailable (checked 2026-12-14):** Instagram refuses Windsor.ai Direct message access,
because Windsor.ai's Instagram sign-in doesn't request the messaging permission, and reconnecting doesn't
add it. DMs are answered by the founder in the Instagram app. Each run, try one Messages read; if it
returns that error, skip DMs without retrying and don't count it as a failure. If it ever works, use
the rules below.

Windsor.ai's `reply_to_message` only works within 24 hours of the person's last message, and never
starts a conversation.

- Read the Messages fields every run. Reply to every DM that hasn't been answered, in Dutch, in at most
  3 short sentences, passed through ig-human.
- Product questions: answer from `play_store/description_nl.txt` and end with the trial link. Never
  promise features or prices that aren't in it.
- **Always ask the founder first, even in `auto` mode:** account, billing or bug problems, complaints,
  partnership or press requests, and anything about someone's own tax situation. Draft a reply and flag it.
- Don't resend in a thread the account answered last, and never send the same text twice.

## Publishing (how the scheduled runs post)

The Instagram account id in Windsor.ai is `17841424190572605` (bigdogg.nl). Act on no other account.

**Reaching Windsor.ai in a scheduled run.** Scheduled runs don't get the Windsor.ai connector, so the
`mcp__Windsor_ai_*` tools are usually missing. Then call the same tools through `windsor.py` (run from
`marketing/instagram/`); the API key is a network secret the proxy adds, never put it anywhere:
- `python3 windsor.py call get_connectors '{}'` (check first: bigdogg.nl must be the only Instagram account)
- `python3 windsor.py call get_fields '{"connector":"instagram"}'`, then `get_data` the same way
- `python3 windsor.py call upload_files '{"connector":"instagram","action":"upload_image","account":"17841424190572605"}'`
- `python3 windsor.py call execute_action '{"connector":"instagram","action":"create_carousel_post","account":"17841424190572605","params":{...}}'`
The tool names and arguments are the same as the connector's. A non-zero exit prints Windsor's error.
If even `get_connectors` fails (401/403), stop and report that the Windsor.ai API key on the cloud
environment is missing or expired.

**Carousel or image:**
1. `node marketing/instagram/render.js <post-dir>` writes JPEGs (Instagram rejects PNG) to `<post-dir>/out/`.
2. Call Windsor `upload_files` (connector `instagram`, action `upload_image`, that account). It returns an
   `upload_url`. Upload with curl, one `-F` per slide, field name `file`, in slide order:
   `curl -sS -X POST "<upload_url>" -F "file=@slide-1.jpg" -F "file=@slide-2.jpg" ...`
3. The JSON response lists one `image_url` per slide. The links expire after 30 minutes and the
   upload link after 10, so upload only once the post is approved.
4. `execute_action` → `create_carousel_post` with `image_urls` in order and the caption from `caption.md`.
   Instagram's API can't schedule: it publishes right away.

**Reel:** Windsor.ai can't host video. The repo is public, so commit the video, push, and pass its raw link:
`https://raw.githubusercontent.com/florisdrevel/bigdogg-app/claude/gallant-ritchie-lij82x/marketing/instagram/reels/inbox/<file>.mp4`
as `video_url` to `create_video_post` (MP4 or MOV, 3 s–15 min, 9:16). Check first that the link returns
HTTP 200. Move the file to `reels/used/` only after publishing.

## New-account phase (fewer than 1,000 followers)

Carousels mostly reach followers, and there are hardly any yet. Reels are shown to non-followers.

- Get Reels out as soon as recordings exist. For the first Reels, consider `trial_params`
  (`graduation_strategy: SS_PERFORMANCE`): a trial Reel goes to non-followers first and is shared with
  followers only if it performs.
- Carousels keep building the profile, so visitors who arrive from a Reel find 6–9 useful posts.
- The weekly report tracks reach from non-followers and profile visits. Follower gains per day aren't
  available until 100 followers.

## Public repo

This repository is public: anything in `marketing/` (playbook, calendar, drafts, reports) can be read by
anyone. Never write customer names, DM contents or private numbers into these files.

## What we can't automate

The Instagram API doesn't allow following, liking or commenting on other accounts' posts, or starting a
DM conversation, and Instagram restricts accounts that automate those another way. It also can't edit
the bio or profile link: those are set by hand in the app. Growth comes from content, consistency and comment replies. Collaborations
and DMs stay manual.

## Approval

`config.json` → `approval`:

- `"required"`: show the rendered slides and the exact caption, and publish only after an explicit yes.
- `"auto"`: publish without asking, but **still** stop and ask when a post contains a tax fact that changed
  this year, or when a comment is a complaint or a question about a real account issue.
