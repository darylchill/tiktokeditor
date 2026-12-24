# tiktokeditor

AI video editor for TikToks in your own styles. Pick a skill, load clips and a script, press **Start**,
adjust, export.

```bash
./start.sh
```

Then open http://localhost:7077 in Chrome, Edge or Brave.

**Release:** `./release.sh` tests everything and builds `dist/tiktokeditor-v<version>`, which runs with its own
`start.sh` and needs no Flutter. It carries a copy of the skills, so later skill changes need a new
release. Raise the version in `pubspec.yaml` and `lib/src/version.dart`.

- **AIs:** Claude and Codex use their installed, signed-in command-line apps. Gemini needs an API key
  (type it in, or set `GEMINI_API_KEY`). Local uses Ollama with a model that can see images.
- **Privacy:** videos stay in the browser. Still frames and the script go to the AI you choose; with
  Ollama nothing leaves the Mac.
- **Skills** menu: `swelas`, `lucky7bodega`, or `product-video` (both merged; it adapts the pace to your
  script and clips, and keeps text clear of the buttons on every platform). It sets how the AI cuts, how the title and captions look
  and which claims are flagged. Style and rules come from the matching folder in `../.claude/skills`, so
  changing a skill changes the edit. `STYLE_SKILLS_DIR` points it elsewhere.
- **Exports** are saved in one folder per skill, such as `~/Movies/tiktokeditor/swelas`. `EXPORTS_DIR` moves them. A repeated
  name gets a number, so nothing is replaced.
- **Adding a style:** make its skill folder, then add one entry in `lib/src/styles.dart`.
- **Packages:** `web` (Dart team) and Mediabunny (MPL-2.0, in `web/vendor`).

| File | Job |
|---|---|
| `lib/src/plan.dart` | Edit maths: fitting shots, caption timing (tested) |
| `lib/src/styles.dart` | The Skills menu: cutting rules, text look and skill folder per style |
| `lib/src/controller.dart` | Editor state (tested) |
| `lib/src/browser.dart`, `web/media.js` | Preview, text drawing, reading clips, MP4 export |
| `lib/src/editor_screen.dart`, `timeline.dart` | Screen |
| `lib/src/server.dart`, `ai.dart` | Local server and AI connections (tested) |

Voids over 0.4 seconds in a voiceover are shortened to 0.4 when it loads; your file is not changed.

Limits: caption timing is estimated from loudness; work is not saved between page reloads; no AI
voice, music, effects or posting yet.
