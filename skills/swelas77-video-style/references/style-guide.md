# Style guide

## Format A: handheld product demo (the current main format)

**Set.** White tabletop, cream/beige wall, white ribbed vase with pink stargazer lilies slightly
out of focus behind. Bright, soft, daylight-like. One constant set makes the feed recognisable.
Earlier posts used a crochet doily with a green plant, or a balcony/window for the ACV box.

**Framing.** Vertical 9:16. Hands only, no face. Product fills roughly half to two thirds of the
frame, label to camera, thumb below the brand name.

**Shots seen on covers** (order is a default):
1. Product held up, label readable
2. Finger pointing at an ingredient or supplement-facts panel
3. Opening the cap, box or pouch
4. Contents: softgels in the cap, blister pack, sachets fanned out, powder on a spoon
5. Texture or use: swatch, tea steeping, cotton pad
6. Several units together, for bundle offers

**Length.** Sample of 17: 5-58s, median 32s. Hook-text demos ran about 5-7s, narrated ones 12-58s.
Aim for 20-35s *(default)*.

**Captions (the signature).**
- Condensed heavy sans, ALL CAPS, white with black outline (Bebas/Anton-like; match by eye)
- Current word sits on a red rounded box; 1-4 words at a time, one line
- Centred, about 70-73% down the frame (estimated from covers), clear of TikTok's bottom UI
- Occasional variant: single green or white word, no box. Use one variant per video
- Keep lines within about 80% of the width

**Title overlay**, one of:
- *Current:* three centred lines near the top, white with thin black outline. Small brand, larger
  product name, small ingredients split by dots:
  `WELLSPRING` / `NIGHT TIME BEAUTY` / `MELATONIN • COLLAGEN • HYALURONIC ACID`
- *Earlier:* giant condensed white product name across the middle (`GLUCOSAMINE`). Bolder on the
  grid, but it hides the label.

**Voiceover.** Casual Taglish, like telling a friend. Openers seen: "Kung naghahanap ka ng...",
"Girl, ito yung...", "Eto yung...", "Guys...". Short sentences, one ingredient per line, spoken CTA to
the basket. English for ingredient names, Filipino for the connecting speech.

| Beat *(default timing)* | Job | Example |
|---|---|---|
| 0-3s | Name who it is for | "Kung naghahanap ka ng vitamin C na chewable, eto oh." |
| 3-8s | Show and name it | "Ito yung VitaGlow, sixty tablets isang box." |
| 8-20s | Two or three label facts, each with its own shot | "May vitamin C, vitamin E, at niacinamide." |
| 20-27s | How it is used, per label | "Chewable siya. Sundin lang yung nasa label." |
| last 3s | Disclaimer if supplement, then CTA | "Nasa basket sa baba kung gusto mo i-check." |

**Cheerful delivery (the account's default voice).** The account owner chose a bright, happy read, like
a friend excited to show you something. Use it for own recordings and AI voices unless the user asks
for another mood.
- AI voices, both ElevenLabs with model `eleven_v4`:

  | Voice | Voice ID | Use |
  |---|---|---|
  | **Trisha** (female) | `dnAENevCsYcH48CLVbqv` | Default |
  | **Luigi** (male) | `XfrpynvzEP8gcG1UgOVl` | When the user asks for a male voice |

  Use one voice per video. Keep to these two even if a search shows other "cheerful" voices: non-Filipino
  ones are likely to mispronounce Taglish. If one is unavailable, say so and offer another Filipino
  voice of the same gender
- Match the script to the speaker: "Girl, ito yung..." suits Trisha; for Luigi use a neutral opener such
  as "Guys..." or "Kung naghahanap ka ng..."
- Direct the mood with tags at the start of a line. A tag holds until the next one, so use one only
  where the mood changes:

  | Line | Tag | Ending |
  |---|---|---|
  | Hook | `[cheerful] [excited]` | `!` |
  | Label facts | `[happy]` | `.` |
  | Reveal or contents | `[cheerful]` | `!` |
  | Safety or use advice, such as sunscreen | `[warmly]` | `.` |
  | Supplement disclaimer | `[calm and clear]` | `.` |
  | Basket CTA | `[cheerful]` | `!` |

- Always change to `[calm and clear]` for the disclaimer and back to `[cheerful]` after it. A health
  notice read excitedly sounds like part of the pitch
- Cheerful is about tone, not claims: no added hype words, and the wording stays as checked
- Tags are only for the voice generator. Leave them out of captions, on-screen text and the script
  pasted into tiktokeditor
- Generating speech spends the user's credits, about one per character, tags included. Make one
  take, and don't regenerate unless asked

**Voids (silent gaps in the voice).** The account owner wants continuous talking. A void is any
silence between spoken words. Many short voids drag as much as one long one, so fix them all.
- Hard limit: every void stays under 1 second, including before the first word and after the last
- Aim for 0.3-0.5s between lines and 0.1-0.25s at commas *(default)*. Don't cut to zero: a short
  breath keeps it natural, and tiktokeditor needs about 0.3s to hear where a line starts
- Recording: read straight through, and re-read a fumbled line instead of stopping to think
- AI voice: leave out pause tags such as `[short pause]`; full stops and line breaks are enough.
  With a tag after every line, three test voiceovers had 0.5-0.9s voids and were 19-25% silence
- Editing: cut the silence, never the start or end of a word. Don't speed up the voice to hide voids.
  tiktokeditor shortens voids in a loaded voiceover to 0.4s by itself
- Keep the supplement disclaimer clear and unhurried; tighten the gaps around it, not the words

**Cutting** *(default, not observed)*: hard cuts on each new fact, a change every 2-4s, no fancy
transitions, slight punch-in on the label, music well under the voice.

**Sound.** Prefer a voiceover made for the video, recorded or
AI, over reused audio: it matches the product, avoids rights problems and avoids repeating someone
else's claims. Label the AI voice on TikTok (see `content-rules.md`, section 3).

## Format B: hook-text demo

Same hand and product shot, about 5-7s, no narration. One text block in the top half: TikTok's
rounded label style, black text on white or white on translucent dark. First-person or POV line.
A variant shows a replied-to comment sticker. Use only real comments and real experiences.

## Format C: zodiac text post

- One still image, posted as a photo with music. No product
- Current look: dark brown grainy, motion-blurred texture; large centred white serif:
  `LIBRA` / `OCTOBER` / `PREDICTIONS` / `2026`, a gap, then `Read the captions...`
- Earlier looks: charcoal with purple sans and zodiac emoji; pale pink with brown serif
- The content lives in the caption, in Taglish:
  1. Theme: "Libra, this October, magiging theme mo ang..."
  2. `💰 1. MONEY`, `💼 2. CAREER`, `❤️ 3. LOVE` (in a relationship / single), `🌿 4. HEALTH`,
     `✨ 5. PERSONAL LIFE`
  3. `🍀 LUCKY DAY`, `🔢 LUCKY NUMBERS`, `🎨 LUCKY COLOR`
  4. A question that names the sign, to invite comments
  5. About 5 hashtags: sign+month, sign, #Horoscope, #ZodiacSigns, month
- Write "may possibility", not certainty. Keep health to rest, food and water; no diagnosis, no
  guaranteed money. Make all 12 signs as a set and write each one fresh, because near-duplicates
  risk being treated as unoriginal

## Post caption for A and B

Product name or one Taglish line, then about 5 hashtags *(default)*: brand, product,
ingredient, category. Skip hashtags naming a disease.

## CapCut steps

1. New 9:16 project, 1080x1920. Place clips in table order, hard cuts
2. Record or import the voiceover. Find the flat parts of its waveform, split on both sides, delete
   the silence and close the gap until each void is 0.3-0.5s. Then trim clips to the voice
3. Auto captions in Filipino, then correct every word: Taglish and ingredient names often fail
4. Style: condensed bold, caps, white, black outline, red active-word highlight. Save as preset
5. Add the three-line title for the opening seconds
6. Add the disclaimer, readable and long enough to read
7. Music low, cleared for commercial use
8. Export 1080p; pick a cover with the label sharp and the title visible
