<#
Builds the web demo of the desktop POS into build/web, ready to upload.

  powershell -File scripts/build_web.ps1                      # live API (default for release)
  powershell -File scripts/build_web.ps1 -ApiBaseUrl https://api.example.com/api/v1
  powershell -File scripts/build_web.ps1 -Entry lib/main_mobile.dart -Brand pakkhata

Why these flags:
  --no-web-resources-cdn  CanvasKit and fallback fonts ship inside the build instead
                          of loading from gstatic.com (works on slow / filtered networks).
  --no-wasm-dry-run       skips the dart2wasm compatibility report (we ship JS).

Do not keep a web server running from build/web while building: on Windows it
locks the folder and the build ends up with missing files.
#>
param(
  [string]$ApiBaseUrl = '',
  [string]$Entry = 'lib/main.dart',
  [string]$Brand = '',
  [string]$BaseHref = '/'
)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

$flags = @('build', 'web', '--release', '--target', $Entry, '--base-href', $BaseHref,
           '--no-web-resources-cdn', '--no-wasm-dry-run')
if ($ApiBaseUrl) { $flags += "--dart-define=API_BASE_URL=$ApiBaseUrl" }
if ($Brand)      { $flags += "--dart-define=APP_BRAND=$Brand" }

flutter @flags
if ($LASTEXITCODE -ne 0) { throw 'flutter build web failed' }

# A half-copied build (locked folder, antivirus) must never be uploaded.
$required = 'index.html', 'main.dart.js', 'flutter_bootstrap.js', 'manifest.json',
            'favicon.png', 'sqlite3.wasm', 'drift_worker.js', 'canvaskit/canvaskit.wasm'
$missing = $required | Where-Object { -not (Test-Path (Join-Path 'build/web' $_)) }
if ($missing) { throw "build/web is incomplete, missing: $($missing -join ', ')" }

# Cloudflare skips these on upload (smaller, faster deploys on slow links).
@('# Renderers this build never loads (renderer = canvaskit, JS build) and debug symbols.',
  'canvaskit/skwasm*', 'canvaskit/wimp*', '*.symbols') |
  Set-Content -Path build/web/.assetsignore -Encoding ascii

$size = '{0:N1} MB' -f ((Get-ChildItem build/web -Recurse -File | Measure-Object Length -Sum).Sum / 1MB)
Write-Host "OK: build/web ready ($size). Upload the folder's contents."
