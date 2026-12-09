# UrduPage (اُردو پیج) v2.0.0

[![Build Android APK & Verify with REA](https://github.com/samarabbastriplezeroseven/urdupage/actions/workflows/build-apk.yml/badge.svg)](https://github.com/samarabbastriplezeroseven/urdupage/actions/workflows/build-apk.yml)

An offline-first, clean-room **Urdu, Arabic, Pashto & Sindhī Nastaliq / Naskh desktop-class editor** for Android (`com.jambertech.urdupage`), with native **`.inp` & `.B01` InPage file import/export**, built with Flutter and verified with **[morluto/rea](https://github.com/morluto/rea)**.

## Features

- **Native InPage (`.inp` & `.B01`) Auto-Import & Export:**
  - Pure-Dart OLE2 (`InPage100`) reader & writer for `.inp` and `.B01` files.
  - Auto-opens `.inp` / `.B01` files directly from Android Files, WhatsApp, Telegram, or Email, plus File Picker import.
  - Automatically maintains local `.B01` backups with 1-tap restore, and exports `.inp` or `.inp + .B01`.
- **InPage PC Publishing Tools:**
  - **Page Setup:** `A4`, `Legal / Stamp Paper (8.5×14")`, `US Letter`, `A5`, Portrait/Landscape, custom margins (with 1-tap **4″ Stamp Paper top margin**), 1–2 column PDF layout, and Single/Double/Ornate page borders.
  - **Legal & Literary Templates:** Sale Agreement (Stamp Paper), Rent Agreement, Formal Application, Poetry/Ghazal, Quranic Note, and Pashto/Sindhi Note, plus 1-tap Witness Signature Block insertion.
  - **Find & Replace, Zoom (75%–150%), Line & Character Spacing.**
- **7 Built-In Keyboards + Diacritics:** **Urdu Phonetic**, **Urdu Aftab**, **Urdu Monotype**, **Arabic (`العربية`)**, **Pashto (`پشتو`)**, **Sindhi (`سنڌي`)**, **English QWERTY**, quick diacritics strip, and Android system keyboard toggle.
- **Open-Source Calligraphic Fonts (Bundled Offline):** `Noto Nastaliq Urdu`, `Gulzar`, `Amiri`, and `Scheherazade New`.
- **Quranic Surah & Ayah Picker:** Offline 114-Surah browser with Urdu translation (`quran_ur.json`).
- **Voice Typing & Read Aloud:** Urdu (`ur-PK`), Arabic (`ar-SA`), and English (`en-US`).
- **True-Ligature Nastaliq PDF Export & Print:** HarfBuzz/Skia line-boundary rendering into A4/Legal PDFs, plus UTF-8 `.txt` and RTL `.html`.

## Download APK

Grab the latest pre-built APKs (`universal`, `arm64-v8a`, and `armeabi-v7a`) from [GitHub Releases](https://github.com/samarabbastriplezeroseven/urdupage/releases).

## Architecture & REA Analysis

- [docs/rea-analysis-report.md](docs/rea-analysis-report.md) — Android reference bundle analysis (`rea-agents@7.0.0`)
- [docs/rea-pc-analysis-report.md](docs/rea-pc-analysis-report.md) — PC Desktop (`Setup.exe`) analysis & `.inp` / `.B01` interoperability spec
