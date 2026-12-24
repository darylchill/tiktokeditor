# Changelog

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
