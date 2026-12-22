# Web demo (PakPOS desktop POS in the browser)

A client opens a link in Chrome and uses the real POS: no install. Same code as
the Windows app (`lib/main.dart`); the browser keeps its own local database
(SQLite compiled to WebAssembly) and syncs like any other device.

## Build

```powershell
powershell -File scripts/build_web.ps1
# other API:  -ApiBaseUrl https://api.example.com/api/v1
```

Output: `build/web` (about 6 MB downloaded on first visit, cached after).
Stop any local web server that serves `build/web` before building (Windows
locks the folder and the build comes out incomplete; the script checks for it).

## Host (free, any static host)

Deployed as a Cloudflare Worker with static assets (`wrangler.jsonc`, name
`pakpos-demo`, serves `build/web`). Cloudflare reads `_headers` (cache rules,
`application/wasm`) automatically. Live: https://pakpos-demo.saeedurahman760.workers.dev

```
powershell -File scripts/build_web.ps1
npx wrangler deploy          # first time: npx wrangler login
```

On a very slow uplink wrangler can fail with "fetch failed" because it uploads
several files in parallel; retry, or upload from a faster connection.
Any other static host (Netlify, Pages) also works if it honours `_headers`.
Needs HTTPS (browsers refuse secure storage on plain http, except localhost).

## Backend: allow the demo's address (required)

The browser blocks API calls unless the backend lists the page's origin. On
Railway set (comma separated, no trailing slash, no `*`, no localhost in
production):

```
ALLOWED_ORIGINS=https://demo.yourdomain.com
```

Without this the page loads but login fails (`No 'Access-Control-Allow-Origin'`
in the browser console). Product pictures come from Cloudinary, which already
allows any origin.

## What a client sees

- Landing, then **Watch Demo** or Login, **Try demo**, pick a business. No
  password. Demo data resets daily.
- A phone-sized window gets a "best viewed on a laptop" screen (with
  *Continue anyway*), see `WebScreenGate`.
- Exports and receipt PDFs download through the browser; printing opens the
  browser print dialog.

## Maintenance

- After a drift / sqlite3 upgrade rebuild the two database files in `web/`:
  `sqlite3.wasm` (release `sqlite3-<locked version>` of simolus3/sqlite3.dart)
  and `drift_worker.js` (command inside `tool/web_worker/drift_worker.dart`).
- Icons: `python tool/make_web_icons.py`.
- Debug first-sync timing: add `--dart-define=SYNC_TIMINGS=true` to a
  `--profile` build and read the browser console.
