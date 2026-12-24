# Changelog

## Unreleased

- Project tabs: each has its own clips, voiceover, script, skill, edit and undo. The AI choice is shared
- Choosing several clips at once asks if they are for one video or need a project each
- **Start all** edits every ready project, four at a time (one with Ollama). A failed one does not stop the rest
- **Export all** exports every finished edit, and skips any with a blocked claim or an outdated cut
- The browser asks before a reload or closed page throws work away
- When the AI finds no usable shots, the error now says why
- A video with no brand or product in its title is saved under its project, such as `project-4.mp4`
- The editing skills now live in the project, in `skills/`
- Code reorganised by feature with Riverpod. Nothing changes on screen

Known limit: projects are still not saved, so a reload you confirm loses them all.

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
