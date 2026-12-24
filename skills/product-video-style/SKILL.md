---
name: product-video-style
description: Plan, script and edit short product videos for TikTok, Instagram Reels, Facebook Reels and YouTube Shorts. Merges what the swelas77 and lucky7bodega styles share (handheld demos, Taglish voiceover, red word-highlight captions, cheerful voice) and adapts the pacing, title and shots to the user's own script and clips. Use whenever the user wants a product, affiliate or shop video, wants one video for several platforms, asks for the merged, combined or adaptive style, or supplies a script and clips without naming an account style. If they name swelas77 or lucky7bodega, use that account's skill instead.
---

# Product video style

One vertical product video that works on several platforms, shaped by the script and the clips the user has.

## Where this comes from

Merged on 2026-12-24 from `swelas77-video-style` and `lucky7bodega-video-style`.

- **Shared by both, so fixed here:** hands-only product demo, casual Taglish voice, white all-caps
  captions with a red box on the spoken word, short opening title, cheerful delivery, voids under 1
  second, basket-style ending, the same claim rules.
- **Different, so decided per video:** cutting pace, title lines, shot order.
- **New here:** text position for several platforms, and the pacing method. These are editing judgment,
  not something measured. No view data shows this mix performs better than either original.

## Workflow

1. **Get the facts.** Product, label or materials, price or promo with its end date, whether the user
   really uses it, whether it is affiliate, gifted or their own, and which platforms. Never fill gaps
   with invented benefits, experience or luck.
2. **Screen the product and claims** with `references/content-rules.md`.
3. **Read the script and clips, then choose the pacing** with `references/style-guide.md`. Say which
   you chose and why, because it is the main decision in the edit.
4. **Write the production table**, or edit the supplied footage with the tools available. The user's
   script leads: keep their wording and order, and change only what breaks a rule, saying what and why.
5. **Check every word.** Save overlay, voiceover and caption text to a file and run
   `python3 scripts/check_claims.py <file>`. Fix BLOCK items, judge REVIEW items. It only knows a word
   list, so also read the text against the rules yourself.

## Output format

1. **Pacing and why**, one or two lines naming what in the script and clips decided it
2. **Production table**: Time | Shot or hand action | On-screen text | Voiceover | Edit note
3. **Cover**: frame plus title text
4. **Post text per platform** the user will post on (see the style guide)
5. **AI voice script**, unless the user records their own: lines with delivery tags, voice name and ID
6. **Disclosure and compliance**: settings per platform, disclaimer, claims removed and why, what to verify
7. **Script gaps**: lines no clip can show, with the one shot that would fix each

Where anything conflicts with `content-rules.md`, the rules win.
