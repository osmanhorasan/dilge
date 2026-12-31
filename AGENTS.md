# Dilge — Agent Notes

Offline Turkish-English vocabulary Flutter app. Repo: https://github.com/osmanhorasan/dilge (public).
Google Play package: `com.dilge.app` — **never change this after first Play upload.**

## Git identity

- All commits must be plain `Osman Horasan` — **no Devin co-author/generated-with trailers** (user preference, history was rewritten once to remove them).

## Build / verify pipeline

1. `flutter analyze` — must be clean (0 issues)
2. `flutter test` — 2/2 must pass
3. `flutter build apk --release` (~10-13 min) or `flutter build appbundle --release` (~13 min)
4. Device install: `MSYS2_ARG_CONV_EXCL="*" adb push` to `/data/local/tmp/` then `adb shell pm install` (plain adb install of 235MB fails)
   - adb at `C:\android-sdk\platform-tools\adb.exe`, device: Redmi Note 12 `45uwv86hzponuwhe` (1080x2400)
   - MIUI blocks pm install (INSTALL_FAILED_USER_RESTRICTED) unless "USB üzerinden yükle" is on AND user approves popup; fallback: push to `/sdcard/Download/` and user installs manually
   - Device occasionally drops off USB — retry `adb kill-server && adb start-server`

## ⚠️ Play Store version code rule

**Every upload consumes the versionCode forever, even if the release is never published.**
Before each new AAB build for Play, bump `pubspec.yaml` `version: X.Y.Z+N` — the `+N` must be higher than any previously uploaded code. Uploaded so far: `1` (consumed, failed release), `2` (1.0.1+2, overlay removal), `3` (1.0.1+3, exact-alarm removal).

## Release signing

- Upload key: `android/upload-keystore.jks`, password `dilge2026store` (also in `android/key.properties`) — both gitignored, user must keep backup
- `build.gradle.kts` signs release with it, falls back to debug if key.properties missing
- Loss of this key = can't update the app on Play. Critical.

## Play Store facts

- Closed testing required: **12 testers × 14 days** before production access (new personal account rule)
- Store assets in `store-assets/` (icon-512, feature graphics, play-ss1..6 captioned screenshots)
- Privacy policy hosted at https://osmanhorasan.github.io/dilge/ (GitHub Pages from `/docs`, source PRIVACY.md)
- Icon is the green star-node + winding path (`assets/icon/icon.png`, PIL-generated; regenerate platform icons with `dart run flutter_launcher_icons` and splash with `dart run flutter_native_splash:create`). The old compass logo was dropped — too similar to another app's icon.
- Declarations: ads=No, data safety=nothing collected, target audience 18+, IARC category "Diğer Tüm Uygulama Türleri" (Everyone), AI-generated content label = YES (illustrations are AI-generated)

## Permissions — do NOT re-add without checking Play policy

- **No exact alarms**: USE_EXACT_ALARM/SCHEDULE_EXACT_ALARM removed (Dec 2025) — Play only allows exact alarms for alarm-clock/calendar core-function apps. All notifications use `inexactAllowWhileIdle`, which is fine for reminders. Manifest has `tools:node="remove"` entries to strip plugin-merged copies.
- **No foreground service / overlay** — see below.

## Architecture notes

- **No foreground service / overlay** — removed Dec 2025 (v1.0 era) because Play requires video declaration for FOREGROUND_SERVICE_SPECIAL_USE and MIUI blocked it anyway. Word exposure is covered by: word-drop notifications ("kelime düşüşü"), home-screen widget (`WordWidgetProvider` — still present, uses home_widget package), daily reminder.
- If re-adding an overlay: needs the permission declarations AND a YouTube video of the feature; also MethodChannel names — some legacy channel strings use `bilge/` prefix, keep consistent.
- `assets/data/*.json` contain the Turkish word "bilge" as vocabulary data — intentional, do not rename.
- Friend codes use `DG1F:` prefix (was BG1F: pre-rename). Backup file `dilge-yedek.json`, hashtag `#Dilge`.
- `progressReadyProvider` must use `.notifier` reads — plain `ref.watch(progressProvider)` there caused settings changes to reset navigation to home tab (fixed bug, don't reintroduce).
- Dataset: 7,298 words, levels A1-C2; images `assets/brand/*.webp` are AI-generated (matters for the Play AI-content declaration).

## App size

AAB ~236MB total; per-device ~198MB — just under Play's 200MB/device limit. If size ever exceeds: compress audio further (ffmpeg available). Don't add large assets carelessly.

## Repo hygiene

- Repo is public, MIT code license (copyright Osman Horasan), dataset CC BY 4.0 (ATTRIBUTION.md)
- Never commit: `key.properties`, `*.jks`, anything with secrets
- `store-assets/` raw captures may contain personal device content — check before committing screenshots taken outside the app
