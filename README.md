# tiktokeditor

AI video editor for TikToks in your own styles. Pick a skill, load clips and a script, press **Start**,
adjust, export.

```bash
./start.sh
```

Then open http://localhost:7077 in Chrome, Edge or Brave.

**Release:** `./release.sh` tests everything and builds `dist/tiktokeditor-v<version>`, which runs with its own
`start.sh` and needs no Flutter. It carries a copy of the skills, so later skill changes need a new
release. Raise the version in `pubspec.yaml` and `lib/config/version.dart`.

- **Projects:** each tab holds its own clips, voiceover, script and skill. Choose several clips at once and
  the app asks whether they make one video or need a tab each. **Start all** edits the ready ones
  in tab order, four at a time (one with Ollama); **Export all** saves the finished ones and skips any that need your check.
- **AIs:** Claude and Codex use their installed, signed-in command-line apps. Gemini needs an API key
  (type it in, or set `GEMINI_API_KEY`). Local uses Ollama with a model that can see images.
- **Privacy:** videos stay in the browser. Still frames and the script go to the AI you choose; with
  Ollama nothing leaves the Mac.
- **Skills** menu: `swelas`, `lucky7bodega`, or `product-video` (both merged; it adapts the pace to your
  script and clips, and keeps text clear of the buttons on every platform). It sets how the AI cuts, how the title and captions look
  and which claims are flagged. Style and rules come from the matching folder in `skills/`, so
  changing a skill there changes the edit. On this Mac `../.claude/skills` links to
  them, so Claude Code uses the same files. `STYLE_SKILLS_DIR` points it elsewhere.
- **Exports** are saved in one folder per skill, such as `~/Movies/tiktokeditor/swelas`. `EXPORTS_DIR` moves them. A repeated
  name gets a number, so nothing is replaced.
- **Adding a style:** make its folder in `skills/`, then add one entry in `lib/config/video_styles.dart`.
- **Packages:** `flutter_riverpod` (state), `material_ui` and `web` (Flutter and Dart teams), and Mediabunny (MPL-2.0, in `web/vendor`).

| Place | Job |
|---|---|
| `lib/main.dart`, `app.dart` | Connects the browser services and starts the app |
| `lib/config/` | The Skills menu (`video_styles.dart`), theme and version |
| `lib/features/editor/` | The screen, project tabs, queues and export |
| `lib/features/project/` | One project: its edit and actions. `timing/` fits shots, captions and sound |
| `lib/features/ai/` | The AI choice, shared by all projects |
| `lib/services/` | What the features need from outside. `browser/` and `web/media.js` do it in the browser |
| `skills/` | How each style is planned, cut and checked. The AI is given these |
| `lib/server/` | Local server and AI connections. No Flutter |

Tests in `test/` follow the same folders. `services/browser/` and `web/media.js` have none: check them in a browser.

Voids over 0.4 seconds in a voiceover are shortened to 0.4 when it loads; your file is not changed.

Limits: caption timing is estimated from loudness; projects are not saved between page reloads; no AI
voice, music, effects or posting yet.
