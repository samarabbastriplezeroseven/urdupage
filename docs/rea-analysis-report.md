# REA (`morluto/rea`) Analysis Report & Clean-Room Architecture Mapping

This report documents the static analysis performed with **[morluto/rea](https://github.com/morluto/rea)** (`rea-agents@7.0.0`) on the reference Android bundle (`InPage_1.1.7_APKPure.xapk`) on the Oracle Cloud Ubuntu server (`140.245.225.183`), and how **UrduPage (`com.jambertech.urdupage`)** implements an original, 100% clean-room offline alternative.

---

## 1. Analysis Environment (Oracle Server)

- **Host:** Oracle Cloud Ubuntu (`x86_64`, Kernel `7.0.0-1015-oracle`)
- **Runtime:** Isolated Node.js `v24.24.0` (`~/opt/node-v24.24.0`)
- **Tooling:** `rea-agents@7.0.0` (`~/opt/rea/bin/rea-node24`)
- **Evidence Location (on Oracle Server):** `~/inpage-analysis/rea_evidence/`
  - `xapk_artifact.json` (`rea inspect-artifact`)
  - `base_apk_artifact.json` (`rea inspect-artifact`)
  - `base_apk_sig.json` (`rea inspect-apk-signature`)
  - `flutter_build.json` (`rea identify-flutter-build`)
  - `dart_aot.json` (`rea inspect-dart-aot --abi armeabi-v7a`)

---

## 2. REA Findings (Reference Bundle)

### Package & Signing Facts (`inspect-apk-signature`)
- **Package ID / Version:** `com.cspl.inpage` (`1.1.7`, `versionCode 21`, `minSdk 24`, `targetSdk 36`)
- **Bundle Type:** APKPure Split-APK XAPK (`com.cspl.inpage.apk` + `config.armeabi_v7a.apk` + locale/density splits)
- **Base APK (`com.cspl.inpage.apk`):** `27,499,682` bytes, SHA-256 `fbbe2624c6b7b1e52629a3e7654c6cfac2267de9357e1bd0d07c32759509ca04`
- **Signature Schemes:** APK Signature Scheme v2 & v3 present (RSA-4096 / SHA-512), v1 absent.

### Flutter & Dart AOT Profile (`identify-flutter-build` & `inspect-dart-aot`)
- **Flutter Detected:** `true` (`armeabi-v7a` split APK `config.armeabi_v7a.apk`, `29,512,267` bytes)
- **Dart SDK:** `3.11.0 (stable)` (`android_arm`)
- **Snapshot Profile:** `legacy-split`
- **Snapshot Hash:** `78da37fed6bf1489361a312568249f3f`
- **Engine (`libflutter.so`) Build ID:** `d921449f3dddcc3555ad16e9cfaa913f98e4604a`
- **String Pool Coverage:** `500` `package:` URIs across `41` unique package roots and `213` `dart:` URIs.

### High-Level Module Surface Observed (`package:InPage/...`)
REA's string-pool projection identified the following functional areas:
- **Editor & Formatting:** `editor_scafold_widget.dart`, `color_picker_widget.dart`, `bookmark_controller.dart`, `floating_autoscroll_button.dart`, `horizontal_suggestions.dart`
- **Keyboard System:** `features/keyboard/presentation/screens/urdu_keyboard_host.dart`
- **Quran & TTS Integration:** `inpage_editor/widgets/quranic_widgets/quranix_tts_dialog.dart`
- **File Save / Open:** `local_file_saver.dart`, `cloud_file_saver.dart`, `open_file_widget.dart`, `save_file_widget.dart`
- **Fonts & Localization:** `font_selection_widget.dart`, `app_localizations_en.dart`, `app_localizations_ur.dart`
- **Account / Cloud / Security Services:** `login_screen.dart`, `register_screen.dart`, `forgot_password.dart`, `profile_screen.dart`, `security_orchestrator.dart`

---

## 3. Clean-Room Design for `UrduPage` (`com.jambertech.urdupage`)

No proprietary code, fonts, graphics, Quran datasets, or backend endpoints were copied from the reference XAPK. Every component in **UrduPage** is authored from scratch using permissive open-source assets:

| Feature Area | Clean-Room Implementation in UrduPage | Open-Source / Original Assets |
| --- | --- | --- |
| **Rich Text Engine** | Custom `RichUrduTextController` + `TextStyleRun` span tree (`lib/editor/rich_urdu_controller.dart`) with 50-step Undo/Redo, bold/italic/underline, font/size/ink/highlight, RTL/LTR & alignment | Original Dart code (`flutter_riverpod`) |
| **Typography** | Native HarfBuzz/Skia Nastaliq & Naskh rendering with tuned line-heights (`2.25x` Nastaliq, `1.75x` Naskh) | SIL OFL: `NotoNastaliqUrdu`, `Gulzar`, `Amiri`, `ScheherazadeNew` |
| **Built-in Keyboards** | 4-layout docked keyboard (`UrduKeyboardWidget`): Phonetic, Aftab, Arabic, English QWERTY + diacritics quick-bar + system keyboard switch | Original layout tables (`lib/keyboards/`) |
| **Offline Storage** | Local SQLite database (`sqflite`) + `SharedPreferences` — zero login, zero cloud, zero DRM | Original schema (`lib/data/document_repository.dart`) |
| **Quran Picker** | Offline 114-Surah browser with single/range Ayah insertion (Arabic only, Urdu only, or Arabic + Urdu) | `quran-json` (`quran_ur.json`, MIT/CC-BY-SA) |
| **Voice & Audio** | Urdu/Arabic/English voice typing + Read Aloud with speed control | `speech_to_text`, `flutter_tts` |
| **PDF / HTML / TXT Export** | Line-boundary Skia/HarfBuzz page rasterization embedded into A4 PDF (`ExportService.buildPdfBytes`) so Nastaliq ligatures never break, plus UTF-8 TXT & RTL HTML5 export | `pdf`, `printing`, `share_plus`, `file_picker` |
| **Branding & Icons** | Emerald & gold geometric Qalam emblem (`mipmap-*/ic_launcher.png`) | Original generated PNGs |
