# Skills

Two kinds live in `skills/`:

| Kind | Used by |
|---|---|
| Video styles: `swelas77-video-style`, `lucky7bodega-video-style`, `product-video-style`, `color-exchange-gift-style` | The app and Claude Code |
| `publish-video` | Claude Code only. Not in the app or its release |

On this Mac, Claude Code finds them through links in `../.claude/skills`. Edit the files here, never a copy.

## What the app reads from a style

| File | Used for |
|---|---|
| `SKILL.md`, `references/style-guide.md`, `references/content-rules.md` | Sent to the AI in full. All three are required |
| `scripts/check_claims.py` | The flagged claims |

- Keep the three documents short. Every word is sent with every edit, and local models have the least room.
- The checker reads text and prints lines like `BLOCK line 2: "words" - reason` or `REVIEW line 2: ...`. It exits
  with 1 when something is blocked. The app reads this exact format, so do not change it alone.
- Each style has its own checker, so apply a rule change to every style it concerns.
- `evals/` holds example requests and what a good answer looks like. The app does not use it.

## Learned styles

The app saves a style learned from example videos as `skills/<name>-style/`, with `SKILL.md`,
`references/style-guide.md` and `style.json` (shots, title and text sizes). It has no content rules or checker: the
app uses those of `product-video-style`. Do not add copies, or a learned style could loosen the rules.

Changes to these files apply after the page reloads. To use one in Claude Code, link it as in step 5 below.
`release.sh` copies learned styles too.

## Add a style by hand

1. Make `skills/<folder>/` with the four files above.
2. Add an entry to `videoStyles` in `lib/config/video_styles.dart`. `id` is the name on screen and the export
   folder. `summary` says when to use it, and the AI suggests styles by it.
   `planning` tells the AI how to choose shots; the rest sets how text looks.
3. Set `colorLabels: true` only if the on-screen text should follow the shots instead of the voice.
4. Add tests, then check one real edit in the browser.
5. Link it for Claude Code, from the project folder:

   ```bash
   ln -s ../../tiktokeditor/skills/<folder> ../.claude/skills/<folder>
   ```

6. Add it to the table in `README.md`. `release.sh` picks it up from `video_styles.dart`.

## Content rules

- Base rules on TikTok's current Community Guidelines, and note the date you checked.
- Never invent product benefits, personal experience or view counts.
- Passing `check_claims.py` does not mean the text is safe. It only knows a word list.
- For `publish-video`, keep the approval step, and keep the TikTok inbox as the default.
