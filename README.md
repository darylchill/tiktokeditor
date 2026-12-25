# tiktokeditor

An AI video editor for TikToks in your own styles. Load your clips and a script, press **Start**, and the AI
picks the shots, title and captions. You adjust the result and export a vertical MP4.

It runs on your Mac and opens in the browser. Version 0.1.0; see the [changelog](CHANGELOG.md).

## Start

You need:
- macOS with Flutter (Dart 3.14.3 or later) and Python 3
- Chrome, Edge or Brave
- one AI (see [Choosing an AI](#choosing-an-ai))

Double-click **Start tiktokeditor.command** in the project folder. It opens the app in your browser. The first start,
and any start after a change, takes about half a minute. Keep its Terminal window open while you edit; closing it
stops the app.

From a terminal, `./start.sh` does the same without opening the browser. The address is http://localhost:7077.

## Make a video

1. Choose an AI and say what video you want, such as "color exchange gifts". You can also add up to five example
   videos to copy the editing from.
2. Add your clips, and a voiceover if you have one. Without one, the clips keep their own sound.
3. Paste the script and press **Start**. The AI suggests a style, says why, and edits in it. **Suggest style** shows
   the suggestion first, and **Change** lets you choose another. A style you choose is never replaced by Start.
4. Adjust: trim, split, move, delete or speed up shots (1x, 1.5x, 2x), and edit the title and captions.
5. Check any flagged claims, then **Export**.

**Several videos at once:** each tab is its own project. If you choose several clips together, the app asks
whether they make one video or need a tab each. **Start all** edits every ready project, four at a time (one
with Ollama). **Export all** saves the finished ones and skips any that need your check.

> **Projects are not saved.** Reloading or closing the page loses them, so export first.

## Styles

| Style | For |
|---|---|
| `swelas` | Fast product demos, with cuts timed to the voice |
| `lucky7bodega` | One continuous take with a small title |
| `product-video` | Both merged. Adapts to your script and clips, and keeps text clear of each platform's buttons |
| `color-exchange` | Color exchange gifts. Write one label per line, such as `Something yellow`; each shows in its own color |

Each style is a folder in `skills/`. Changing it changes how the app edits.

**Teach it a new style:** add example videos as files (links do not work). If no style fits them, the AI drafts a
new one. To ask for one yourself, use **Change > Learn a new one from the examples**. Check the draft, name it and
press **Save style**; it can be suggested from then on. The AI sees still frames only, so check the pace. Every
learned style uses the claim checker and content rules of `product-video`.

## Choosing an AI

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
