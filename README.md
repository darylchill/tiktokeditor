<p align="center">
  <img src="web/icons/Icon-512.png" alt="tiktokeditor icon" width="140">
</p>

# tiktokeditor

An AI video editor for TikToks. Say what video you want, load your clips and a script, press **Start**, and the AI
picks the shots, title and captions. You adjust the result and export a vertical MP4.

It runs on your Mac and opens in the browser. Version 0.2.2; see the [changelog](CHANGELOG.md).

<p align="center">
  <img src="docs/images/editor.jpg" alt="The editor with a finished edit of a coffee mug video: clips on the left, preview in the middle, script and warnings on the right, timeline below" width="900">
</p>

## Start

You need:
- macOS with Flutter (Dart 3.14.3 or later) and Python 3
- Chrome, Edge or Brave
- one AI (see [Choosing an AI](#choosing-an-ai))

Double-click **Start tiktokeditor.command** in the project folder. It opens the app in Chrome, Edge or
Brave, never Firefox or Safari, which may not read phone videos or export. The first start, and any start after a
change, takes about half a minute. Keep its Terminal window open while you edit; closing it
stops the app.

From a terminal, `./start.sh` does the same without opening the browser. The address is http://localhost:7077.

## Make a video

1. Choose an AI and say what video you want, such as "color exchange gifts". You can also add up to five example
   videos to copy the editing from.
2. Add your clips, and a voiceover if you have one. Without one, the clips keep their own sound. You can also drag
   the files from Finder and drop them anywhere on the page. To use the sound of an MP4 as the voiceover, press
   **Add voiceover** instead.
3. Paste the script and press **Start**. The assistant chooses how to edit and says why. To see its choice first,
   press **Suggest style**; to pick another, press **Change**.
4. Adjust: trim, split, move, delete or speed up shots (1x, 1.5x, 2x), and edit the title and captions.
5. Check any flagged claims, then **Export**.

**Several videos at once:** each tab is its own project. If you choose several clips together, the app asks
whether they make one video or need a tab each. **Start all** edits every ready project, four at a time (one
with Ollama). **Export all** saves the finished ones and skips any that need your check.

**Projects are saved as you work.** Reload or close the page, and your tabs come back with their clips, script and
edit. They are kept by this browser on this Mac:

- Each project keeps a copy of its clips, so moving the originals does no harm. Close exported projects to free the
  space. If it runs out, the app names the files it could not save.
- Keep some disk space free. On an almost full disk, Chrome may clear the saved projects. If the app is open, it saves
  them again and names any clip you must add again; if it is closed, they are lost.
- Use one window. A second one says that its work is not saved.
- Clearing the browser's data for the app deletes them, and another browser or `PORT` does not show them.
- An AI edit or export cut off by a reload has to be started again. The browser asks before that happens.

## The AI assistant

There is no style to pick first. The assistant reads your request, script and still frames from your clips, chooses
how to edit, and tells you why.

- **Say what you want** in your own words, such as "fast product demo" or "color exchange gifts".
- **Show it an example:** add videos as files (links do not work), and it follows how they are edited.
- **Teach it something new:** if nothing it knows fits your examples, it drafts a new way of editing. You check it,
  name it and press **Save style**, and it can suggest that from then on. It sees still frames only, so check the pace.
- **Color exchange videos:** write one label per line, such as `Something yellow`. Each shows in its own color.

What it learns never loosens the safety rules: the claim checker and content rules always apply.

## Choosing an AI

You need one of these. If neither Claude nor Codex is ready, the app shows the commands that install one and sign in.
Press **Check again** there when Terminal has finished; the app does not need a restart.

| AI | What it needs |
|---|---|
| Claude | Claude Code installed and signed in |
| Codex | Codex installed and signed in |
| Gemini | An API key, typed in the app or set as `GEMINI_API_KEY`. The app never saves it |
| Local | Ollama running, with a model that can see images |

**Privacy:** while you edit, your videos stay on your Mac. Still frames from the clips and examples, your
request and the script go to the AI you choose.
With Ollama running on this Mac, nothing leaves it.

## Your exported videos

They are saved in `~/Movies/tiktokeditor/`, in one folder per style. A repeated name gets a number, so nothing is
replaced.

**Posting** is done with Claude Code, not in the app: ask it to "post the latest export". The
[publish-video skill](skills/publish-video/SKILL.md) checks the file, writes the captions and asks for your
approval before uploading through WoopSocial, which you connect once. TikTok videos go to your TikTok inbox, so
you press Post. No real upload has been tested yet.

## Settings

Set these before `./start.sh`, such as `PORT=8080 ./start.sh`.

| Name | Changes | Normally |
|---|---|---|
| `PORT` | The address | `7077` |
| `EXPORTS_DIR` | Where videos are saved | `~/Movies/tiktokeditor` |
| `STYLE_SKILLS_DIR` | Where styles are read from | `skills` |
| `GEMINI_API_KEY` | The Gemini key | not set |

## Release

```bash
./release.sh
```

This runs the tests and builds `dist/tiktokeditor-v<version>`, which has its own **Start tiktokeditor.command** and needs no Flutter.
It carries a copy of the styles, so later changes to them need a new release. Raise the version first, in both
`pubspec.yaml` and `lib/config/version.dart`.

## Limits

- Caption timing is estimated from how loud the voice is.
- Silent gaps over 0.4 seconds in a voiceover are shortened to 0.4. Your file is not changed.
- There is no AI voice, music or effects yet.

## Working on the code

Start with [AGENTS.md](AGENTS.md), for people and AI agents. [docs/design.md](docs/design.md) explains why it is built
this way.

Built with Flutter, `flutter_riverpod`, `material_ui`, `web` and Mediabunny (MPL-2.0, in `web/vendor`).

## License

[MIT](LICENSE). Mediabunny, in `web/vendor`, keeps its own license (MPL-2.0).
