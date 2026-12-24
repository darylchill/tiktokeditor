# tiktokeditor: design (2026-12-24)

**Goal.** Load clips and a script, press Start, get an editable TikTok in the chosen style (swelas,
lucky7bodega or product-video). Runs on one Mac.

**Approach.** Flutter web UI plus a small Dart server on 127.0.0.1. The browser previews and exports
the video; the server only talks to the AI. Packages: `web` and Mediabunny (approved 2026-12-24),
`material_ui`, and `flutter_riverpod` for state.

| Considered | Why not |
|---|---|
| FFmpeg render | Larger install, captions built twice so preview can differ from export |
| Browser recorder (MediaRecorder) | No package, but exports in real time and only while the tab is visible |
| Cloud render | Uploads full videos, costs money |

**Flow.** clips -> contact sheets -> AI (sheets + script + skill) -> JSON edit plan -> validated and
fitted in Dart -> timeline -> canvas preview -> Mediabunny MP4.

**Rules.**
- The AI returns data only, and its plan is clamped to real clip lengths. Claude gets no tools;
  Codex runs in its read-only sandbox, so it could read files on this Mac but not change them.
- Script wording is never changed silently: added or reworded caption words raise a warning.
- The Skills menu picks one entry from a fixed list in `video_styles.dart`, never a path from the browser.
  Switching restyles text at once; shots change on the next Start.
- Exports are saved by the local server in `~/Movies/tiktokeditor/<skill>`, using the same fixed list. If saving fails,
  the browser downloads the video instead.
- Claim warnings come from the skill's own `check_claims.py`.
- Videos stay in the browser. Still frames and the script go to the chosen AI.
- The AI sees up to 48 frames per clip and says which spoken line each shot illustrates. The app does
  the timing: lines are matched to the pauses in the voice all together, and cuts land where lines start.
- When a voiceover loads, voids (silent gaps) over 0.4s are cut to 0.4s, following the skill. The file
  itself is untouched. Clips that keep their own sound are not trimmed.
- With no voiceover and only room noise in the clips, captions are paced for reading.
- API keys live in memory only.
- A line the AI returns more often than the script holds it is dropped, so no extra caption appears.
- Each project tab is one `projectProvider(number)`. `editorProvider` keeps the open ones alive, tells the
  player which to show, and runs the queue.
- Start all edits four projects at a time. The browser allows six connections to the server, and using all
  of them holds up claim checks and saving. Ollama gets one, since it shares the Mac's memory and waiting
  edits could pass the five-minute limit. Exports run one at a time to spare browser memory.
- Editing and exporting are separate queues, because titles vary between runs and need reading first.
  Export all never exports a blocked claim; a single Export can, after a warning.
- A release is a folder (compiled server, built web app, copy of the skills), not a hosted site: hosting
  would need accounts, AI keys and a way to pay for them.

**Code.** Features depend one way: editor -> project -> ai. They reach the browser and server only through
the small interfaces in `lib/services`, which `main.dart` connects, so tests run without a browser. The
playing position stays in the player, not in Riverpod, because it changes on every frame.

**Limits in v1.** Caption timing is estimated from voice loudness. No AI voice, music, effects, saved projects or TikTok posting.
