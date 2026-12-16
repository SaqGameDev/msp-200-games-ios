# MSP Games — iOS (200 Godot games)

All 200 paid games (Godot 4.8, bundle IDs `com.msp.<slug>`, no ads, no IAP,
no tracking, fully offline) staged for iPhone builds on GitHub Actions macOS
runners. Signed IPAs + real simulator screenshots come out as workflow
artifacts. Nothing here contains signing keys or passwords.

## Layout

- `games/<slug>/` — 200 Godot projects. Each `export_presets.cfg` has the
  original Android preset plus an iOS preset (bundle ID `com.msp.<slug>`,
  iPhone, min iOS 15.0, version 1.0.0, 1024 icon, privacy tracking off,
  `export_project_only=true`). Team ID is the placeholder `__APPLE_TEAM_ID__`,
  substituted from a secret at build time.
- `.github/workflows/ios-build.yml` — signed IPA matrix build.
- `.github/workflows/ios-screenshots.yml` — real screenshots from the iOS
  Simulator (`simctl io screenshot`; menu + demo gameplay via the framework's
  `--screen=menu|play` launch arg). No AI imagery, no mockups.
- `pricing.csv` — 200 deterministic USD price points (valid App Store points,
  mostly $3.69–$4.99, some up to $14.99).
- `appstore-metadata.csv` — name, subtitle, description, keywords, category,
  age-rating notes per game; privacy/support URLs are placeholders to fill.

## Public-during-builds procedure (owner decision)

This repo lives **private**. It is flipped **public only while Actions builds
run** (public repos get free macOS minutes), then flipped **back to private**
when runs finish. Code exposure during those windows is accepted by the owner.

Safety design for the public windows:

- Workflows are `workflow_dispatch` **only** — no `push`/`pull_request`
  triggers, so nobody can run untrusted code with the secrets.
- `permissions: contents: read` (least privilege); secrets are never echoed;
  artifacts contain only IPAs / screenshots.
- Only people with write access can dispatch workflows, even when public.

Flip procedure (done outside the workflow, by the account owner or an agent
with repo admin access):

1. Repo → Settings → General → Danger Zone → Change visibility → Public.
2. Actions → run `ios-build` (and/or `ios-screenshots`) with the wanted mode.
3. Wait for all matrix jobs to finish; download artifacts.
4. Settings → Change visibility → **Private** again.
5. Note: flipping public→private drops stars/watchers and disables some
   features; flipping back does not restore them. Secrets stay secret either
   way (Actions secrets are never exposed by visibility).

## Apple prerequisites (once)

1. Apple Developer Program membership ($99/yr), Team ID noted.
2. Paid Apps agreement accepted + banking/tax info complete in App Store
   Connect (required before any paid app can sell).
3. App Store Connect API key: Users and Access → Integrations → App Store
   Connect API → Team Keys → generate with **App Manager** role (Admin if
   automatic signing must create certificates). Download the `.p8` once.
4. App records: the App Store Connect API **cannot create app records**
   (`POST /v1/apps` → 403). Bundle IDs *can* be registered via API, and
   automatic signing registers them during the first archive. Each app record
   (Apps → + → New App: iOS, name ≤30 chars unique, bundle ID, SKU from
   `appstore-metadata.csv`) must be created in the web UI — 200 records is
   manual work; do it in waves (see below).
5. Privacy policy hosted at a public URL + support URL; fill both into
   `appstore-metadata.csv` and the in-app privacy text (`[SUPPORT EMAIL]`
   placeholder in `games/*/scripts/framework.gd`) before submission.

## GitHub secrets to add (Settings → Secrets and variables → Actions)

| Secret | Value |
|---|---|
| `APPLE_TEAM_ID` | 10-character Team ID |
| `ASC_KEY_ID` | API key ID |
| `ASC_ISSUER_ID` | Issuer ID (top of Integrations page) |
| `ASC_KEY_P8_BASE64` | `base64 -i AuthKey_XXXX.p8` output |
| `DIST_CERT_P12_BASE64` | optional fallback: distribution cert .p12, base64 |
| `DIST_CERT_PASSWORD` | optional: password for that .p12 |

Primary signing route is automatic signing with the ASC API key
(`-allowProvisioningUpdates` + authentication key flags). If Xcode cannot
create/find a distribution certificate with your key's role, add the optional
p12 pair and the workflow imports it into a temporary keychain.

## Running builds

Actions → **iOS build (signed IPAs)** → Run workflow:

- `mode=pilot` — Neon Brick Breaker only. Always pilot first after any change.
- `mode=range`, `arg=1-20` — catalogue slice (resumable chunking).
- `mode=list`, `arg=slug1,slug2` — specific games.
- `mode=all` — all 200 (matrix, `fail-fast: false`, default 5 parallel).

Each job: selects Xcode 26 (iOS 26 SDK — required for App Store uploads since
28 Apr 2026), installs Godot 4.8 + export templates (cached), exports the
Xcode project, archives with automatic signing, exports the IPA, uploads it
as artifact `ipa-<slug>`.

Screenshots: Actions → **iOS screenshots** → same modes. Default device
iPhone 17 Pro Max (6.9", 1320×2868); set device to `iPhone 14 Plus` for the
6.5" set (1284×2778). Godot's official template simulator library is
x86_64-only, so simulator builds use `ARCHS=x86_64` under Rosetta; if a newer
simulator runtime refuses x86_64 apps, switch to a community arm64 simulator
template (custom_template in the preset) — pilot will reveal this.

## Cost note

Private repo: macOS minutes bill at 10× the Linux rate (~$0.08/min); the
included free minutes cover only ~200 macOS minutes. Estimate 10–15 min per
game → all 200 ≈ 2,000–3,000 macOS minutes. Public repo: standard macOS
runners are free — hence the flip procedure above.

## Submission reality check

- Builds ≠ submissions. Upload IPAs via Transporter/Xcode or the ASC API
  upload endpoints after app records exist; set price (from `pricing.csv`),
  metadata, App Privacy = Data Not Collected, age rating, screenshots.
- **Submit in waves** (e.g. 10 strongest/most distinct first). 200 similar
  paid mini-games submitted at once risks App Review guideline 4.3 (spam /
  repetitive content) rejections and account scrutiny.
- Real-device smoke test at least the pilot IPA via TestFlight before
  submitting anything.
