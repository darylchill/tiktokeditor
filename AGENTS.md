# tiktokeditor: guide for AI agents

AI video editor for TikToks. A Flutter web app plus a small Dart server on `127.0.0.1`. The browser previews and
exports the video; the server only talks to the AI, runs the claim checker and saves files.

This is the main guide for every agent. `CLAUDE.md` only points here, so edit this file.

## Read when needed

| Before you | Read |
|---|---|
| Change code in `lib/` or `web/` | [docs/agents/architecture.md](docs/agents/architecture.md) |
| Write tests, or say something works | [docs/agents/testing.md](docs/agents/testing.md) |
| Add or change anything in `skills/` | [docs/agents/skills.md](docs/agents/skills.md) |
| Question or change a design decision | [docs/design.md](docs/design.md) |

## Commands

```bash
flutter pub get
dart format lib test bin
dart analyze
flutter test
./start.sh      # builds if something changed, then runs at http://localhost:7077
./release.sh    # tests, then builds dist/tiktokeditor-v<version>
```

## Rules

**Ask first**
- Adding a package. It must be maintained and support Flutter 3.45 or later.
- Committing, pushing, or changing version numbers.
- Posting or uploading a video. Approval covers one exact post.
- Deleting or replacing anything in `~/Movies/tiktokeditor`. Those are finished videos, with no other copy.

**Code**
- Use `package:material_ui/material_ui.dart`. Never import `package:flutter/material.dart`, even in one file.
- Follow the dependency direction: `editor -> project -> ai, styles`. Features reach the browser and server only through
  the interfaces in `lib/services/`.
- Write the failing test first, then the smallest change that passes it.
- Give new classes and functions a dated comment: `/// 20261225 - What it does.`
- Do not edit `web/vendor/`, `build/` or `dist/`.

**Safety: do not weaken these**
- The server listens on `127.0.0.1` only and refuses requests from other websites.
- The browser sends a style's name, never a path. `StyleStore` looks it up among the app's own and saved styles.
- A learned style never gets its own content rules or claim checker, is saved only after a person reviews it, and
  never replaces another style.
- Full videos never go to an AI, only still frames, the request and the script. API keys stay in memory and are never logged.
- The AI returns data only, limited by a schema. Its plan is fitted to the real clip lengths.
- Script wording is never changed silently.
- Exports never replace a file, and **Export all** never exports a blocked claim.

## Easy to get wrong

- **Projects are saved in the user's browser**, per address. Never clear its data, and never reload or close a tab
  the user is working in: that cuts off an AI edit or export.
- **The running app serves `build/web`.** Building again changes what the user gets on their next reload. To try
  a change separately, build to another folder and port, as in [testing.md](docs/agents/testing.md).
- **Style changes in `skills/` apply on the next Start**, with no rebuild. Dart and `web/` changes need one.
- **The version is in two files**, `pubspec.yaml` and `lib/config/version.dart`. A test keeps them equal.

## Done means

1. Formatted, `dart analyze` clean, and the whole `flutter test` suite passing.
2. Anything in `lib/services/browser/` or `web/media.js` also checked in a real browser.
3. `CHANGELOG.md` updated for changes a user would notice, and any doc the change made wrong.
4. A report of what was checked and what was not.
