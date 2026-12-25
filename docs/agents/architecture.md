# Architecture

What goes where. For why it is built this way, see [design.md](../design.md).

## From clips to video

```text
clips -> contact sheets -> POST /api/plan -> AI -> edit plan (JSON)
      -> fitted to the real clips -> timeline -> preview -> MP4 -> POST /api/export
```

Before the first plan, `POST /api/suggest` picks the style, unless the person chose one.

| Step | Where |
|---|---|
| Suggest a style, or draft one from examples | `lib/server/suggest.dart` |
| Read clips and make contact sheets (up to 48 frames each) | `inspectClip` in `web/media.js` |
| Build the prompt and call the AI | `lib/server/ai.dart` |
| Turn the reply into an edit | `start` in `lib/features/project/notifier.dart` |
| Fit shots, captions and sound | `lib/features/project/timing/` |
| Draw titles and captions, for both preview and export | `lib/services/browser/text_drawing.dart` |
| Make the MP4 | `exportMp4` in `web/media.js`, with Mediabunny |
| Save it | `lib/server/server.dart` |

## Folders

| Place | Job |
|---|---|
| `bin/server.dart` | Starts the server and reads the settings |
| `lib/main.dart`, `app.dart` | Connects the browser services and starts the app |
| `lib/config/` | Style list, label colors, theme and version |
| `lib/features/ai/` | The AI choice, shared by all projects |
| `lib/features/styles/` | The styles that can be chosen, with the learned ones |
| `lib/features/project/` | One project: its edit, its actions and how it is saved as JSON |
| `lib/features/editor/` | The screen, project tabs, queues, export, and saving (`saving.dart`) |
| `lib/services/` | Interfaces for what features need from outside |
| `lib/services/browser/`, `web/media.js` | The real versions, which only run in a browser |
| `lib/server/` | Local server and AI connections. No Flutter imports |

`lib/config/video_styles.dart` is used by the app and the server, so it cannot import Flutter either.

## Where new code goes

| You are adding | Put it in |
|---|---|
| An action on one project | `features/project/notifier.dart` |
| Something across projects, such as a queue | `features/editor/notifier.dart` |
| A calculation about time | `features/project/timing/`, as plain Dart with tests |
| A button or panel | `features/editor/widgets/` |
| Something that needs the browser | An interface in `services/`, its real version in `services/browser/`, a fake in `test/fakes.dart`, and the connection in `main.dart` |
| Another AI | `lib/server/ai.dart`: the call, and an entry in `listProviders` |

## State

- Riverpod 3 `Notifier` classes. The screen watches state and calls the notifier.
- Each tab is `projectProvider(number)`. `editorProvider` keeps the open ones alive.
- After an `await`, change state only through `_update`, because the project may have been closed meanwhile.
- Change the edit through `_change`, which also clears the "saved" note. For changes to shots, call `beginEdit`
  first so Undo works.
- `savingProvider` saves every open project after a change. A new field in `ProjectState` that should survive a reload
  also goes in `saved_project.dart`, with a fallback for projects saved without it.
- The playing position stays in the player, not in Riverpod, because it changes on every frame.

## Server

| Request | Does |
|---|---|
| `GET /api/providers` | Lists the AIs, whether each is ready, and the command to sign in if only that is missing |
| `POST /api/suggest` | Returns a style and the reason, or a draft of a new style |
| `GET /api/styles` | Lists the learned styles |
| `POST /api/styles` | Saves a reviewed draft |
| `POST /api/plan` | Returns an edit plan |
| `POST /api/check` | Runs the style's `check_claims.py` |
| `POST /api/export` | Saves the video |

Throw `AiException` for a problem the user can act on; its message appears on screen. AI calls stop after five
minutes. At most four edits run at once, because the browser allows six connections to the server and claim checks
and saving need some.
