# Changelog

## Unreleased

- A new project shows the steps to a first video and ticks them off: get an AI, add clips, add a script, Start, Export
- Without Claude or Codex, the app shows how to install one and sign in, with commands to copy. Before, it switched to
  Gemini and asked for a key
- It notices when Claude or Codex is installed but not signed in, and finds one installed while the app is open
- When a project becomes busy while you are asked what several clips are for, it now says the files were not added.
  Before, they were left out without a word
- Projects are saved as you work. After a reload or a closed page, every tab comes back with its clips, voiceover,
  script, edit and undo steps
- When the browser's storage is full, or a file cannot be brought back, the app says which files
- If the browser clears the saved projects, as Chrome can when the disk is almost full, the app saves everything it still
  has again and names any clip you must add again. Before, nothing was saved from then on
- The browser asks before leaving only when something would be lost: changes not saved yet, or an AI edit or export
  under way
- With the app open in two windows, the second says that its work is not saved

## 0.2.2 (2026-12-25)

- Drag clips and a voiceover from Finder and drop them anywhere on the page. Before, dropping a file could open it in
  place of the editor
- The starter opens only Chrome, Edge or Brave. If you have none, it says so and offers the Chrome download page,
  instead of opening a browser that cannot edit
- When a clip cannot be read, the error names its format and says what to do

## 0.2.1 (2026-12-25)

- The app has its own icon, in the browser tab, the header and when installed from the browser

## 0.2.0 (2026-12-25)

An AI assistant chooses how to edit, and you can work on several videos at once.

**AI assistant**
- Say what video you want. The assistant chooses a style and says why, and you can change it. This replaces the
  Skills menu
- Add up to five example videos to copy their editing. If no style fits, the AI drafts a new one for you to review
  and save
- When the AI finds no usable shots, the error now says why

**Several videos at once**
- Project tabs: each has its own clips, voiceover, script, style, edit and undo. The AI choice is shared
- Choosing several clips at once asks if they are for one video or need a project each
- **Start all** edits every ready project, four at a time (one with Ollama). A failed one does not stop the rest
- **Export all** exports every finished edit, and skips any with a blocked claim or an outdated cut

**Editing**
- New style `color-exchange`, for color exchange gift videos. Each color's name shows in that color and stays
  with its shots when you trim, split or move them
- Each shot can play at 1x, 1.5x or 2x. Its sound speeds up too, at the normal pitch

**Starting and saving**
- Double-click **Start tiktokeditor.command** to start the app and open it in the browser
- The browser asks before a reload or closed page throws work away
- A video with no brand or product in its title is saved under its project, such as `project-4.mp4`

**Project**
- Now open source, under the MIT license
- New Claude Code skill `publish-video` checks a finished video, writes the captions and posts it after your
  approval. It is in the source, not in the release
- The styles now live in `skills/`, and the code is organised by feature with Riverpod
- `./start.sh` skips the build when nothing changed
- New README, and guides for AI agents

Tested: suggesting a style, editing and exporting with Claude. Not tested yet: suggesting and learning styles with
Codex, Gemini or Ollama, and a real upload with `publish-video`.

Known limits:

- Projects are still not saved, so a reload you confirm loses them all
- The AI sees still frames only, so check the pace of a style it learned

## 0.1.0 (2026-12-24)

First version. A web app that runs on your own Mac.

- Load clips, a script and an optional voiceover, choose an AI and a skill, press Start, adjust, export
- Skills: `swelas`, `lucky7bodega` and `product-video` (adapts to the script and clips)
- Claim warnings before posting, from each skill's own word list and the AI
- Voids in a voiceover are shortened to 0.4 seconds
- Exports: 1080 x 1920 MP4, saved in `~/Movies/tiktokeditor/<skill>`

Needs: an Apple silicon Mac, Chrome, Edge or Brave, Python 3, and one AI (Claude or Codex signed in, a
Gemini API key, or Ollama with a model that can see images).

Tested: each skill, from clips to export, with Claude (`swelas`, `lucky7bodega`) and Codex (`product-video`).
Not tested yet: Gemini and Ollama.

Known limits:

- Work is lost when the page reloads
- Caption timing is estimated from loudness, so check it
- No AI voice, music, effects or posting inside the editor
- A clean claim check is not proof that a post follows the rules
- The AI's title and cuts vary between runs, so read the title before exporting
