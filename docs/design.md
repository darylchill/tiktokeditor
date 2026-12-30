# tiktokeditor: design (2026-12-24)

**Goal.** Load clips and a script, press Start, get an editable TikTok in the chosen style (swelas,
lucky7bodega, product-video or color-exchange). Runs on one Mac.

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
- A prompt replaced the Skills menu (2026-12-25). The AI suggests a style from the request, script, clips and up to
  five example videos, and gives a reason. That costs one extra AI request per project. It stays visible and
  changeable, because the style decides cuts, text and export folder. A style chosen by hand is never replaced by
  Start, and changing the request asks again.
- If no style fits the examples, the AI drafts one. A person reviews and saves it. The AI may not write safety
  rules: learned styles share the rules and checker of `product-video`, and their text sizes are kept in range.
  Examples are files, because the app cannot open TikTok links.
- The browser sends a style's name, never a path.
  Switching restyles text at once; shots change on the next Start.
- Exports are saved by the local server in `~/Movies/tiktokeditor/<style>`, for known styles only. If saving fails,
  the browser downloads the video instead.
- Claim warnings come from the style's `check_claims.py`.
- Open projects are saved in the browser's own database (IndexedDB), half a second after a change, and come back on
  the next visit. The local server was the other choice, but it would have to take in every full video. Media is
  stored apart from the text, so typing never writes a video again. The decoded sound cannot be stored, so it is read
  again. API keys are not part of a project, so they are never saved.
- One window owns the saved projects, through a browser lock. Two would overwrite each other's.
- A file that does not fit is named, and the rest is still saved. A file that cannot be read later is removed with its
  shots, and named too.
- The browser may close and clear its database at any time, mostly on a full disk. The app then opens it again and saves
  everything still open. It does this once by itself and then waits for a change, so a full disk is not filled again and
  again. Clips read back from the cleared database cannot be read any more, so they are named.
- Videos stay in the browser. Still frames, the request and the script go to the chosen AI.
- The AI sees up to 48 frames per clip and says which spoken line each shot illustrates. The app does
  the timing: lines are matched to the pauses in the voice all together, and cuts land where lines start.
- When a voiceover loads, voids (silent gaps) over 0.4s are cut to 0.4s, following the skill. The file
  itself is untouched. Clips that keep their own sound are not trimmed.
- `color-exchange` times its text to the shots, not the sound: laughter and noise would put a color's name
  over the wrong gifts. Each shot remembers its line, so the label survives trimming and moving. A shot
  added by hand has no line, so no label.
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

**Code.** Features depend one way: editor -> project -> ai and styles. They reach the browser and server only through
the small interfaces in `lib/services`, which `main.dart` connects, so tests run without a browser. The
playing position stays in the player, not in Riverpod, because it changes on every frame.

**Limits in v1.** Caption timing is estimated from voice loudness. No AI voice, music, effects or TikTok posting.
Saved projects stay in one browser.
