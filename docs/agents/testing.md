# Testing

```bash
flutter test                                                       # the app and server
flutter test test/features/project/timing_test.dart                # one file
python3 -B -m unittest discover -s skills/publish-video/tests      # the posting check
```

The server tests need `python3`, because they run the real claim checker.

GitHub runs both suites, the format check, `dart analyze` and the web build on every pull request and every push to
`main` (`.github/workflows/checks.yml`). It does not do the browser check below. The workflow pins its Flutter version,
so raise it there when `pubspec.yaml` needs a newer one.

## What is covered

| Tests | Cover |
|---|---|
| `test/features/project/timing_test.dart` | Fitting shots, captions and sound |
| `test/features/project/notifier_test.dart` | Actions on one project |
| `test/features/editor/notifier_test.dart` | Tabs, queues and export |
| `test/features/editor/saving_test.dart` | Saving projects and bringing them back |
| `test/features/editor/screen_test.dart` | The screen, from an empty project to an export |
| `test/server/server_test.dart` | Requests, safety checks, saving, the prompt and the version |
| `test/server/styles_test.dart` | Suggesting, learning, saving and finding styles |
| `test/config/` | Label colors |

`test/fakes.dart` stands in for the browser. Test through the notifier or the screen, not by checking a fake.

## Not covered: check in a browser

`lib/services/browser/` and `web/media.js` have no automated tests. After changing them:

1. Build to a separate folder and port, so the user's running app is left alone:

   ```bash
   flutter build web --release --no-web-resources-cdn --no-wasm-dry-run -o /tmp/tiktokeditor-web
   PORT=7078 WEB_DIR=/tmp/tiktokeditor-web EXPORTS_DIR=/tmp/tiktokeditor-test dart run bin/server.dart
   ```

   To try saving a style, copy `skills/` elsewhere and set `STYLE_SKILLS_DIR` to the copy.

2. Load a real clip, press Start, play the preview and export.
3. Check the exported file: length, 1080 x 1920, sound, and that text and cuts match the preview. On a Mac,
   `avmediainfo <file>` shows the first three.
4. After changing how projects are saved: reload, and close and reopen the browser. The tabs, preview and export must
   be as before.
5. Look for errors in the browser console.

Suggest style and Start send still frames and the script to the chosen AI and uses the user's plan. Use their footage only when they
gave it for this.

If you could not do this check, say so. Passing tests do not show that preview or export works.
