---
name: swelas77-video-style
description: Plan, script and edit TikTok content in the @swelas77 (Swelas 77) house style - Taglish handheld product demos with word-highlight captions, and "Read the captions..." zodiac text posts - with on-screen text and voiceover checked against TikTok's Community Guidelines. Use whenever the user mentions swelas77, Swelas 77, "our TikTok style", a TikTok Shop or affiliate product video, a supplement/beauty/wellness demo, a horoscope or zodiac post, or asks for a Taglish voiceover, text overlay, hook, caption or CapCut edit plan for this account, even if they don't name the style.
---

# Swelas 77 video style

Turn a product or topic into a shootable, editable, guideline-checked TikTok in this account's look.

## What the evidence covers

Built 2026-12-24 from public covers and video lengths. **Cut timing, transitions, zooms, sound effects
and spoken delivery were not observed**. Items marked *(default)* below are sensible editing choices, not
findings. If the user supplies MP4s or screen recordings, study those and replace the defaults with what
they show.

## Pick the format

| Format | Use for | Reference |
|---|---|---|
| A. Handheld product demo | Shop and affiliate products | `references/style-guide.md` |
| B. Hook-text demo | Same products, silent or music-led | `references/style-guide.md` |
| C. Zodiac text post | Reach and follows, no product | `references/style-guide.md` |

## Workflow

1. **Get the facts.** Ask for the product name, label photo or ingredient list, price or promo with
   its end date, FDA registration status, whether the user has really used it, and whether it is an
   affiliate/gifted/own product. Do not fill gaps with invented benefits or experience: the caption
   and voiceover are advertising claims the account owner answers for.
2. **Screen the product.** Read `references/content-rules.md`. Some products (medicines, weight-loss
   products) are a problem whatever the wording. Say so before scripting.
3. **Write the production table** (format below), following `references/style-guide.md`. Time the
   voiceover as continuous talking in the account's cheerful voice: voids (silent gaps) always under 1 second, ideally 0.3-0.5s.
4. **Check every word.** Save all overlay, voiceover and caption text to a file and run
   `python3 scripts/check_claims.py <file>`. Fix BLOCK items and make a judgment on REVIEW items.
   The script only knows a word list, so also read the text against `content-rules.md` yourself;
   a clean result does not mean the post is compliant.
5. **Hand over the edit.** Give the CapCut steps, or edit supplied footage with whatever tool the
   session has. Tighten voids in the voiceover before timing shots and captions to it.

## Output format

1. **Format and why**, one line
2. **Production table**: Time | Shot | On-screen text | Voiceover (Taglish) | Edit note
3. **Cover**: frame plus title text
4. **Caption and hashtags**
5. **AI voice script**, for narrated videos unless the user records their own: the voiceover lines with
   the cheerful delivery tags, ready to paste, plus the voice name and ID from the style guide
   (Trisha by default, Luigi when the user wants a male voice)
6. **Disclosure and compliance**: settings to switch on, disclaimer, claims removed and why, and
   anything the user must verify
7. **CapCut steps**

## Companion skills

Use these when installed; the style guide is enough without them.

| Need | Skill |
|---|---|
| Hook and script | `social-media-skills:tiktok-script`, `social-media-skills:hook-writer` |
| Timeline edit | `social-media-skills:capcut` |
| Captions | `social-media-skills:captions-and-clipping` |
| AI narration | `social-media-skills:ai-voiceover` |
| Zodiac text posts | `social-media-skills:tiktok-photo-mode` |
| Post settings | `social-media-skills:tiktok-video-publishing` |
| Render an MP4 from library footage | `video-editor-ai-megascenes:library-video-edit` (needs sign-in) |

Where general advice conflicts with this account's look, follow the style guide. Where anything
conflicts with `content-rules.md`, the rules win.
