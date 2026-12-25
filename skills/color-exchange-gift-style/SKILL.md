---
name: color-exchange-gift-style
description: Plan, script and edit "color exchange gift" videos for TikTok - the trend where friends, family or a couple swap small gifts one color at a time, with each color's name on screen ("something YELLOW") while the gifts come out. Covers what to buy and film, round order, cuts, color labels and TikTok's rules. Use whenever the user mentions a color exchange gift, colour gift exchange, rainbow gift challenge, "something [color]" swap, color-themed Christmas party or kris kringle, or wants gifts or products grouped by color or zodiac lucky color, even if they don't name the style. For ordinary product demos use product-video-style instead.
---

# Color exchange gift style

A row of short rounds. Each round: a color is named, everyone brings out a gift in that color, people react.

## What the evidence covers

Built 2026-12-25 from seven public TikToks, each sampled at 40 evenly spaced frames, plus their page data.
All came from one TikTok search, "color exchange gift".
**No audio was listened to**, so who calls the color, and how, is not known. Frames were 0.8 to 11 seconds
apart, so round lengths are estimates. Items marked *(default)* are editing choices, not findings.

| Video | Type | Length | Views | Shares |
|---|---|---|---|---|
| bipika284 | Two friends | 7:21 | 16.2M | 82.9K |
| imadriandagdag16 | Two people | 0:49 | 5.4M | 10.9K |
| shebbyyyyyyyyy_ | Large family | 0:44 | 4.6M | 20.5K |
| itsrheyahvee | Friends' party | 0:55 | 829K | 24.3K |
| crixxhaaa | Couple | 3:34 | 566K | 8.5K |
| sophias.draft | Friends, top view | 1:50 | 314K | 1.4K |
| jenbarangan | Friends, top view | 0:31 | 103K | 557 |

These are search winners, so they show what the trend looks like, not that copying it brings views.

## Pick the format

| Format | Use when | Rounds |
|---|---|---|
| A. Group swap | 4 or more people. The color label is the star | 6 to 15 rounds, about 3 to 6s each |
| B. Two people | A couple, friends or siblings. The faces are the star | 6 to 9 rounds, about 8s each in a short video |

Details for both are in `references/style-guide.md`.

## Workflow

1. **Get the facts.** Who joins, the colors in order, what each gift is, and whether any gift is the
   user's own product, affiliate or free. Never invent a gift, price or reaction.
2. **Screen the gifts and words** with `references/content-rules.md`.
3. **Plan the rounds** with `references/style-guide.md`. If filming has not happened yet, give the
   shot list first: the camera position cannot be fixed in the edit.
4. **Check every word.** Save the on-screen text and caption to a file and run
   `python3 scripts/check_claims.py <file>`. Fix BLOCK items and judge REVIEW items. It only knows a
   word list, so also read the text against the rules yourself.
5. **Hand over the edit**, or edit supplied footage with the tools available.

If the footage lacks a color that is in the script, say so and drop the round. Never put a color's label
over gifts of another color: the match is the whole point of the video.

## Output format

1. **Format and why**, one line
2. **Round table**: Time | Color label | Gift | Shot | Edit note
3. **Cover**: frame plus title text
4. **Caption and hashtags**
5. **Disclosure and compliance**: settings to switch on, anything removed and why, what to verify
6. **Script for tiktokeditor**: one label per line, such as `Something yellow`, in round order

Where anything conflicts with `content-rules.md`, the rules win.
