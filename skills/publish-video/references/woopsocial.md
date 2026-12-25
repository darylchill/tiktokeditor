# WoopSocial

Read from https://docs.woopsocial.com and its pricing page on 2026-12-25. The live tool schema wins over
this page, and over the older notes in the social-media-skills plugin.

## Setup, once, by the user

1. Create a WoopSocial account. Free plan: 2 social accounts, 1 GB storage, API and MCP included.
2. Connect the social accounts in its dashboard. Instagram needs a Business or Creator account.
3. Add it to Claude: the WoopSocial page in Claude's connector directory, or
   `claude mcp add --transport http woopsocial https://api.woopsocial.com/mcp`, then sign in when asked.

It is a third party: it stores the uploaded video and can post to the connected accounts.

## Posting

1. `projects_list`, then `social_accounts_list`. Confirm the account names with the user.
2. TikTok: `social_accounts_get_platform_inputs` for the allowed privacy levels and longest video.
3. `media_uploads_create_session`, then PUT each part's raw bytes to its `uploadUrl` with `curl`. Every
   part except the last is exactly `partSizeInBytes`. Then `media_uploads_complete_session` until `READY`.
   Upload addresses are temporary secrets: do not print them.
4. `posts_validate`. Fix errors in format, never by changing a disclosure or privacy choice.
5. `posts_create` with what was approved. Leave out `retryPolicy`.
6. `posts_get` for each account's `deliveryStatus`.

Set `autoDeleteMediaAfterPublish: true` to save the 1 GB of storage. The Mac keeps the original.

## Fields that matter

| Platform | Set |
|---|---|
| TikTok | `postType: VIDEO`, **`postMode: MEDIA_UPLOAD`** (left out, it posts publicly), `isAiGeneratedContent` (off unless set), `isYourBrand`, `isBrandedContent`, `allowComment`, `allowDuet`, `allowStitch`, `autoAddMusic: false`. `privacyLevel` only for `DIRECT_POST` |
| Instagram | `postType: REEL` |
| Facebook | `postType: REEL`. Pages, not personal profiles |
| YouTube | `title`, `privacy`, `madeForKids` (ask the user) |

- With `MEDIA_UPLOAD`, TikTok may ignore the caption and settings. Give the user the caption to paste, and
  remind them to switch on the disclosure and AI label in the app.
- `schedule`: `PUBLISH_NOW`, `SCHEDULE_FOR_LATER` with a UTC time, or `DRAFT` (a WoopSocial draft only).
- The `WOOPTEST` platform never publishes. Use it to test the whole path.

## Not tested yet

No real upload has been made with this skill. Do the first one through `WOOPTEST`, then update this line.
