# REA (`morluto/rea`) PC Desktop Analysis & `.inp` / `.B01` Interoperability Specification

This report documents the static artifact inspection of the PC reference installer (`pc version/Setup.exe`) using **[morluto/rea](https://github.com/morluto/rea)** (`rea-agents@7.0.0`) on the Oracle Cloud server (`140.245.225.183`), and the clean-room interoperability architecture implemented in **UrduPage v2.0.0** (`com.jambertech.urdupage`).

---

## 1. REA Inspection of PC Reference Installer (`Setup.exe`)

- **Tool:** `rea-node24 inspect-artifact ~/inpage-pc-analysis/Setup.exe --json`
- **Root Format:** Windows PE (`pe`)
- **Size:** `13,631,432` bytes
- **SHA-256:** `9cdbf8573fbb160e9be4076b0e85bfa138e6ced2ddd4fc7b655ef92eb93eed5d`
- **Packaging Metadata:** Smart Install Maker v5.04 wrapper packaging an InPage 2009 Pro / 2024 desktop distribution (multi-language desktop publishing suite supporting **Urdu, Arabic, English, Pashto, and Sindhi**).
- **Clean-Room Policy:** No proprietary executables, DLLs, dongle drivers, or copyrighted fonts were extracted or copied into UrduPage.

---

## 2. Clean-Room `.inp` / `.B01` File Container Specification (`InPage100`)

Both `.inp` documents and `.B01` automatic backups share the exact same **Microsoft OLE2 Compound File Binary Format (CFBF v3)** container:

1. **OLE2 Header (`D0 CF 11 E0 A1 B1 1A E1`)** with `512`-byte sectors and `64`-byte mini-sectors (`miniStreamCutoff = 4096`).
2. **Named Streams:**
   - `InPage100`: Primary document stream (`>= 4096` bytes, stored in regular FAT sectors).
   - `DocumentInfo`: `1316`-byte metadata stream (stored in MiniStream / MiniFAT).
3. **`InPage100` Internal Structure:**
   - **Header & Section Directory (`0x0000..0x0816`):** 7 section entries (`uint16 id`, `uint32 offset`) and 9 standard palette entries (`None`, `White`, `Black`, `Gray`, `Yellow`, `Green`, `Cyan`, `Blue`, `Magenta`).
   - **Signature (`0x0816..0x082C`):** `"InPage Arabic Document"` (22 ASCII bytes).
   - **Story Header (`s3`):** Page geometry, style sheet (`Normal`), and default font declarations (`Noori Nastaliq`, `Naskh`, `Noori Character`, `Arial`, `Simplified Arabic`, `ZoharSindhi`).
   - **Paragraph List:** Length-prefixed (`uint32`) paragraph records terminated by `0x0D`, ending with a `0x00000000` sentinel.
     - Urdu/Arabic/Pashto/Sindhi glyphs use two-byte `0x04 <codeByte>` sequences (e.g. `0x04 0x81` = `ا`, `0x04 0xA4` = `ی`, `0x04 0x81 0x04 0xB3` = `آ`), while ASCII digits/English (`0x20..0x7E`) and tabs (`0x09`) are stored inline.
   - **Character Style-Run Table:** Follows `00 FF FF FF FF`; each entry contains `(uint32 span, uint32 rlen, payload)` encoding font size (`val / 2000.0` pt), Bold (`02 7F BC 02`), Italic (`08 7F 01 00`), Underline (`80 7F 02 00`), and RTL flags.
   - **Visual Page-Frame & Line Layout Records:** Layout geometry + `52`-byte section trailer (`FD FF FF FF ... FF FF FF FF`).

---

## 3. PC Publishing Features Added to UrduPage v2.0.0

| PC Desktop Capability | Clean-Room Implementation in UrduPage v2.0.0 |
| --- | --- |
| **Native `.inp` & `.B01` Open/Save** | Pure-Dart `Ole2Codec` + `InPageCharset` + `InPageCodec` (`lib/inpage/`) supporting import, export, Android `ACTION_VIEW`/`ACTION_SEND` auto-open, and automatic `.B01` local backups |
| **5 Publishing Languages** | Built-in keyboards expanded with **Urdu Phonetic**, **Urdu Aftab**, **Urdu Monotype**, **Arabic**, **Pashto**, **Sindhi**, and **English QWERTY** |
| **Page Setup & Stamp Paper** | `PageSetupSheet` supporting `A4`, `Legal (Stamp Paper 8.5×14")`, `Letter`, `A5`, landscape mode, custom margins (with 1-tap `4"` Stamp Paper top margin), 1/2 columns, and page borders (`Single`, `Double`, `Ornate`) |
| **Find & Replace + Zoom** | Inline Find & Replace bar (`تلاش اور تبدیلی`), `75%–150%` canvas zoom, and character spacing control |
| **Pakistani Legal Templates** | Added `Sale Agreement / Stamp Paper` (`اقرار نامہ بیع — اسٹامپ پیپر`), `Rent Agreement` (`کرایہ نامہ`), `Pashto / Sindhi Note`, and witness signature block insertion |
