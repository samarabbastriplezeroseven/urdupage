# UrduPage (اُردو پیج)

[![Build Android APK & Verify with REA](https://github.com/samarabbastriplezeroseven/urdupage/actions/workflows/build-apk.yml/badge.svg)](https://github.com/samarabbastriplezeroseven/urdupage/actions/workflows/build-apk.yml)

An offline-first, clean-room **Urdu & Arabic Nastaliq / Naskh rich-text editor** for Android (`com.jambertech.urdupage`), built with Flutter and verified with **[morluto/rea](https://github.com/morluto/rea)**.

## Features

- **Nastaliq & Naskh Rich-Text Editor:** Bold, italic, underline, per-span font family & size, text ink & highlight colors, RTL/LTR toggle, paragraph alignment (Right, Center, Left, Justify), paper themes (Classic White, Ivory Cream, Warm Sepia, Night Ink), and 50-step Undo/Redo.
- **Open-Source Calligraphic Fonts (Bundled Offline):**
  - `Noto Nastaliq Urdu` (Regular & Bold)
  - `Gulzar` (Nastaliq)
  - `Amiri` (Regular & Bold, ideal for Quranic/Arabic text)
  - `Scheherazade New` (Regular & Bold)
- **Built-In Multi-Layout Keyboard:** Switch seamlessly between **Urdu Phonetic**, **Urdu Aftab**, **Arabic (`العربية`)**, **English QWERTY**, quick diacritics (اعراب / حرکات) strip, or the Android system keyboard.
- **Quranic Surah & Ayah Picker:** Offline 114-Surah browser with Urdu translation (`quran_ur.json`), single or Ayah-range insertion in Arabic-only, Urdu-only, or Arabic + Urdu format.
- **Voice Typing & Read Aloud:** Dictate and listen in Urdu (`ur-PK`), Arabic (`ar-SA`), or English (`en-US`).
- **True-Ligature Nastaliq PDF Export & Print:** Renders pages through Flutter's HarfBuzz/Skia shaper along exact line boundaries into crisp A4 PDFs, alongside UTF-8 `.txt` and RTL `.html` export/import.
- **100% Offline & Private:** Local `sqflite` document library with search, pinning, duplication, and starter templates (Blank Urdu, Formal Application, Urdu Poetry/Ghazal, Quranic Note).

## Download APK

Grab the latest pre-built APKs (`universal`, `arm64-v8a`, and `armeabi-v7a`) from [GitHub Releases](https://github.com/samarabbastriplezeroseven/urdupage/releases).

## Architecture & REA Analysis

See [docs/rea-analysis-report.md](docs/rea-analysis-report.md) for the clean-room architecture analysis performed with `rea-agents@7.0.0` (`morluto/rea`).

## Build & Test Locally

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
