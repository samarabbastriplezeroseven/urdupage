import 'dart:convert';
import 'dart:typed_data';

import '../models/rich_document.dart';
import '../theme/app_theme.dart';
import 'inpage_charset.dart';
import 'ole2_codec.dart';

/// Clean-room reader and writer for InPage `.inp` and `.B01` OLE2 compound files.
class InPageCodec {
  InPageCodec._();

  static const int _sec3Offset = 0x082C;
  static const String _docSignature = 'InPage Arabic Document';

  /// Returns true if [bytes] looks like an InPage OLE2 compound document.
  static bool canDecode(Uint8List bytes) {
    if (!Ole2Codec.isOle2(bytes)) return false;
    try {
      final streams = Ole2Codec.readStreams(bytes);
      return streams.containsKey('InPage100') ||
          streams.keys.any((k) => k.toLowerCase().contains('inpage'));
    } catch (_) {
      return false;
    }
  }

  /// Decodes an `.inp` or `.B01` byte payload into an [UrduDocument].
  static UrduDocument decode(
    Uint8List bytes, {
    required String id,
    required String title,
  }) {
    final streams = Ole2Codec.readStreams(bytes);
    final streamKey = streams.containsKey('InPage100')
        ? 'InPage100'
        : streams.keys.firstWhere(
            (k) => k.toLowerCase().contains('inpage'),
            orElse: () => throw const FormatException('Missing InPage100 stream.'),
          );

    final stream = streams[streamKey]!;
    if (stream.length < 0x900) {
      throw const FormatException('InPage100 stream is truncated.');
    }

    final bd = ByteData.sublistView(stream);
    var s3Start = _sec3Offset;
    var s4Start = stream.length;

    // Parse 7-entry section directory at 0x10..0x3A if valid.
    final secOffsets = <int, int>{};
    for (var i = 0; i < 7; i++) {
      final sid = bd.getUint16(16 + i * 6, Endian.little);
      final off = bd.getUint32(16 + i * 6 + 2, Endian.little);
      secOffsets[sid] = off;
    }
    if ((secOffsets[3] ?? 0) >= 0x800 && (secOffsets[3] ?? 0) < stream.length) {
      s3Start = secOffsets[3]!;
    }
    if ((secOffsets[4] ?? 0) > s3Start && (secOffsets[4] ?? 0) <= stream.length) {
      s4Start = secOffsets[4]!;
    }

    final s3 = Uint8List.sublistView(stream, s3Start, s4Start);
    final paraStart = _locateParagraphTable(s3);
    if (paraStart == null) {
      return _decodeFallbackUtf16(stream, id: id, title: title);
    }

    // Read length-prefixed 0x0D-terminated paragraph records.
    final s3Bd = ByteData.sublistView(s3);
    var cur = paraStart;
    final rawParagraphs = <Uint8List>[];
    var totalRawBytes = 0;

    while (cur + 4 <= s3.length) {
      final len = s3Bd.getUint32(cur, Endian.little);
      cur += 4;
      if (len == 0) break;
      if (len > 65536 || cur + len > s3.length) break;
      rawParagraphs.add(Uint8List.sublistView(s3, cur, cur + len));
      totalRawBytes += len;
      cur += len;
    }

    // Decode paragraphs and build global rawByteIndex -> unicodeCharIndex map.
    final textBuf = StringBuffer();
    final globalByteToChar = List<int>.filled(totalRawBytes + 1, 0);
    var rawByteOffset = 0;

    for (var pIdx = 0; pIdx < rawParagraphs.length; pIdx++) {
      final raw = rawParagraphs[pIdx];
      final decoded = InPageCharset.decodeParagraph(raw);
      final baseChar = textBuf.length;

      for (var b = 0; b <= raw.length; b++) {
        final idx = rawByteOffset + b;
        if (idx < globalByteToChar.length) {
          globalByteToChar[idx] = baseChar + decoded.byteToCharIndex[b];
        }
      }

      textBuf.write(decoded.text);
      rawByteOffset += raw.length;

      if (pIdx < rawParagraphs.length - 1) {
        textBuf.write('\n');
      }
    }

    final fullRawText = textBuf.toString();

    // Parse style runs immediately after 00 FF FF FF FF marker.
    final parsedRuns = <TextStyleRun>[];
    final sizeWeights = <double, int>{};

    if (cur + 5 <= s3.length &&
        s3[cur] == 0x00 &&
        s3[cur + 1] == 0xFF &&
        s3[cur + 2] == 0xFF &&
        s3[cur + 3] == 0xFF &&
        s3[cur + 4] == 0xFF) {
      cur += 5;
      var byteCursor = 0;
      var isFirstSentinel = true;

      while (cur + 8 <= s3.length) {
        final span = s3Bd.getUint32(cur, Endian.little);
        final rlen = s3Bd.getUint32(cur + 4, Endian.little);
        if (span == 0xFFFFFFFF || span == 0 || rlen == 0 || rlen > 512 || cur + 8 + rlen > s3.length) {
          break;
        }
        final payload = Uint8List.sublistView(s3, cur + 8, cur + 8 + rlen);
        cur += 8 + rlen;

        // First 1-byte sentinel run precedes paragraph 0.
        if (isFirstSentinel && span == 1 && rlen <= 16) {
          isFirstSentinel = false;
          continue;
        }
        isFirstSentinel = false;

        final startByte = byteCursor.clamp(0, totalRawBytes);
        final endByte = (byteCursor + span).clamp(0, totalRawBytes);
        byteCursor += span;

        final startChar = globalByteToChar[startByte];
        final endChar = globalByteToChar[endByte];
        final attrs = _parseStylePayload(payload);

        if (attrs.fontSize != null && endChar > startChar) {
          sizeWeights[attrs.fontSize!] =
              (sizeWeights[attrs.fontSize!] ?? 0) + (endChar - startChar);
        }

        if (endChar > startChar &&
            (attrs.bold || attrs.italic || attrs.underline || attrs.fontSize != null)) {
          parsedRuns.add(TextStyleRun(
            start: startChar,
            end: endChar,
            bold: attrs.bold,
            italic: attrs.italic,
            underline: attrs.underline,
            fontSize: attrs.fontSize,
          ));
        }

        if (byteCursor >= totalRawBytes) break;
      }
    }

    // Choose the dominant font size as document default; keep differing spans explicit.
    var dominantSize = 20.0;
    if (sizeWeights.isNotEmpty) {
      dominantSize = sizeWeights.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key
          .clamp(14.0, 36.0);
    }

    final trimmedText = fullRawText.trimRight();
    final adjustedRuns = parsedRuns
        .map((r) => r.fontSize == dominantSize ? r.copyWith(clearFontSize: true) : r)
        .toList();
    final normalizedRuns = TextStyleRun.normalize(adjustedRuns, trimmedText.length);

    final now = DateTime.now();
    return UrduDocument(
      id: id,
      title: title.isEmpty ? 'Imported InPage Document' : title,
      plainText: trimmedText,
      runsJson: TextStyleRun.encodeList(normalizedRuns),
      defaultFontFamily: AppFonts.notoNastaliq,
      defaultFontSize: dominantSize,
      lineHeight: AppFonts.recommendedHeight(AppFonts.notoNastaliq),
      textAlign: DocumentTextAlign.right,
      isRtl: true,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Encodes an [UrduDocument] into a valid InPage `.inp` / `.B01` OLE2 file.
  static Uint8List encode(UrduDocument doc) {
    final inPageStream = _buildInPage100Stream(doc);
    final docInfo = Uint8List(1316);
    return Ole2Codec.writeStreams({
      'InPage100': inPageStream,
      'DocumentInfo': docInfo,
    });
  }

  static Uint8List _buildInPage100Stream(UrduDocument doc) {
    // 1. Encode paragraphs & track char offsets -> global raw byte offsets.
    final normalizedText = doc.plainText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalizedText.split('\n');
    final encodedParas = <EncodedInPageParagraph>[];
    final globalCharToByte = List<int>.filled(normalizedText.length + 1, 0);

    var charCursor = 0;
    var byteCursor = 0;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final enc = InPageCharset.encodeParagraph(line);
      encodedParas.add(enc);

      for (var c = 0; c <= line.length; c++) {
        if (charCursor + c < globalCharToByte.length) {
          globalCharToByte[charCursor + c] = byteCursor + enc.charToByteIndex[c];
        }
      }

      charCursor += line.length;
      byteCursor += enc.bytes.length;
      if (i < lines.length - 1) {
        if (charCursor < globalCharToByte.length) {
          globalCharToByte[charCursor] = byteCursor;
        }
        charCursor += 1; // newline
      }
    }

    final totalTextBytes = byteCursor;

    // 2. Build header (0x0000..0x082C) + s3 story header (0x0627 bytes).
    final header = _buildHeaderAndStoryPreamble(doc);
    final s3Buf = BytesBuilder(copy: false);
    s3Buf.add(header.storyHeader);

    // 3. Write paragraph list.
    for (final ep in encodedParas) {
      _addUint32(s3Buf, ep.bytes.length);
      s3Buf.add(ep.bytes);
    }
    _addUint32(s3Buf, 0); // Paragraph terminator
    s3Buf.add(const [0x00, 0xFF, 0xFF, 0xFF, 0xFF]);

    // 4. Write character style runs covering totalTextBytes (plus 1-byte sentinel).
    _writeStyleRun(
      s3Buf,
      span: 1,
      fontSizePt: 10.0,
      bold: false,
      italic: false,
      underline: false,
      isRtl: doc.isRtl,
    );

    final charRuns = doc.runs;
    final byteRuns = _projectRunsToBytes(
      runs: charRuns,
      charToByte: globalCharToByte,
      totalTextBytes: totalTextBytes,
      defaultSize: doc.defaultFontSize,
    );

    for (final r in byteRuns) {
      if (r.span <= 0) continue;
      _writeStyleRun(
        s3Buf,
        span: r.span,
        fontSizePt: r.fontSize,
        bold: r.bold,
        italic: r.italic,
        underline: r.underline,
        isRtl: doc.isRtl,
      );
    }

    // 5. Write story frame metadata + clean visual line layout records.
    s3Buf.add(_buildStoryFramePreamble());
    _writeVisualLineRecords(s3Buf, encodedParas);
    // Layout end marker
    s3Buf.add(const [
      0xFF, 0xFF, 0xFF, 0xFF,
      0x98, 0x96, 0x4D, 0x00,
      0xFF, 0xFF, 0xFF, 0xFF,
      0x00, 0xE9, 0x19, 0x00,
      0xFF, 0xFF,
    ]);

    // 6. Assemble complete InPage100 stream with patched section table and 52-byte trailer.
    final s3Bytes = s3Buf.toBytes();
    final sec4Offset = _sec3Offset + s3Bytes.length;
    final totalLen = sec4Offset + 52;

    final out = Uint8List(totalLen);
    out.setRange(0, header.prefix.length, header.prefix);
    out.setRange(_sec3Offset, _sec3Offset + s3Bytes.length, s3Bytes);

    // Patch section directory offsets 4, 5, 6.
    final obd = ByteData.sublistView(out);
    obd.setUint32(16 + 4 * 6 + 2, sec4Offset, Endian.little);
    obd.setUint32(16 + 5 * 6 + 2, sec4Offset, Endian.little);
    obd.setUint32(16 + 6 * 6 + 2, totalLen, Endian.little);

    // Section 4/5 trailer (52 bytes)
    out[sec4Offset] = 0xFD;
    out[sec4Offset + 1] = 0xFF;
    out[sec4Offset + 2] = 0xFF;
    out[sec4Offset + 3] = 0xFF;
    out[totalLen - 4] = 0xFF;
    out[totalLen - 3] = 0xFF;
    out[totalLen - 2] = 0xFF;
    out[totalLen - 1] = 0xFF;

    return out;
  }

  static int? _locateParagraphTable(Uint8List s3) {
    final bd = ByteData.sublistView(s3);
    for (var off = 0; off < s3.length - 10; off++) {
      var cur = off;
      var count = 0;
      var hasInPageBytes = false;
      while (cur + 4 <= s3.length) {
        final len = bd.getUint32(cur, Endian.little);
        if (len == 0) {
          if (count >= 1 && (hasInPageBytes || count >= 2)) {
            return off;
          }
          break;
        }
        if (len > 16384 || cur + 4 + len > s3.length) break;
        if (s3[cur + 4 + len - 1] != 0x0D) break;
        for (var k = cur + 4; k < cur + 4 + len - 1; k++) {
          if (s3[k] == 0x04) {
            hasInPageBytes = true;
            break;
          }
        }
        cur += 4 + len;
        count++;
      }
    }
    return null;
  }

  static ({bool bold, bool italic, bool underline, double? fontSize}) _parseStylePayload(
      Uint8List payload) {
    var bold = false;
    var italic = false;
    var underline = false;
    double? fontSize;

    // Search attribute markers inside the variable-length TLV payload.
    for (var i = 0; i + 3 < payload.length; i++) {
      if (payload[i + 1] != 0x7F) continue;
      final tag = payload[i];
      if (tag == 0x00 && i + 5 < payload.length) {
        final rawSize = payload[i + 2] |
            (payload[i + 3] << 8) |
            (payload[i + 4] << 16) |
            (payload[i + 5] << 24);
        if (rawSize >= 12000 && rawSize <= 144000) {
          fontSize = (rawSize / 2000.0).clamp(10.0, 72.0);
        }
      } else if (tag == 0x02 && i + 3 < payload.length) {
        final weight = payload[i + 2] | (payload[i + 3] << 8);
        if (weight >= 600) bold = true;
      } else if (tag == 0x08 && payload[i + 2] != 0) {
        italic = true;
      } else if (tag == 0x80 && payload[i + 2] != 0 && payload[i + 2] != 0xFF) {
        underline = true;
      }
    }

    return (bold: bold, italic: italic, underline: underline, fontSize: fontSize);
  }

  static UrduDocument _decodeFallbackUtf16(
    Uint8List stream, {
    required String id,
    required String title,
  }) {
    final bd = ByteData.sublistView(stream);
    final buf = StringBuffer();
    var current = StringBuffer();
    for (var i = 0; i + 1 < stream.length; i += 2) {
      final u = bd.getUint16(i, Endian.little);
      final isText = (u >= 0x0600 && u <= 0x06FF) ||
          (u >= 0xFB50 && u <= 0xFDFF) ||
          (u >= 0xFE70 && u <= 0xFEFF) ||
          u == 0x0020 ||
          u == 0x000A ||
          u == 0x000D ||
          (u >= 0x0030 && u <= 0x0039);
      if (isText) {
        current.writeCharCode(u == 0x000D ? 0x000A : u);
      } else {
        if (current.length >= 6) {
          buf.writeln(current.toString().trim());
        }
        current = StringBuffer();
      }
    }
    if (current.length >= 6) buf.writeln(current.toString().trim());
    final text = buf.toString().trim();
    if (text.isEmpty) {
      throw const FormatException('No readable Urdu/Arabic text found in InPage file.');
    }
    final now = DateTime.now();
    return UrduDocument(
      id: id,
      title: title,
      plainText: text,
      runsJson: '[]',
      createdAt: now,
      updatedAt: now,
    );
  }

  static List<_ByteStyleRun> _projectRunsToBytes({
    required List<TextStyleRun> runs,
    required List<int> charToByte,
    required int totalTextBytes,
    required double defaultSize,
  }) {
    if (totalTextBytes <= 0) return const [];
    if (runs.isEmpty) {
      return [
        _ByteStyleRun(
          span: totalTextBytes,
          fontSize: defaultSize,
          bold: false,
          italic: false,
          underline: false,
        ),
      ];
    }

    final result = <_ByteStyleRun>[];
    var bytePos = 0;

    for (final r in runs) {
      final bStart = charToByte[r.start.clamp(0, charToByte.length - 1)];
      final bEnd = charToByte[r.end.clamp(0, charToByte.length - 1)];
      if (bStart > bytePos) {
        result.add(_ByteStyleRun(
          span: bStart - bytePos,
          fontSize: defaultSize,
          bold: false,
          italic: false,
          underline: false,
        ));
        bytePos = bStart;
      }
      if (bEnd > bytePos) {
        result.add(_ByteStyleRun(
          span: bEnd - bytePos,
          fontSize: r.fontSize ?? defaultSize,
          bold: r.bold,
          italic: r.italic,
          underline: r.underline,
        ));
        bytePos = bEnd;
      }
    }

    if (bytePos < totalTextBytes) {
      result.add(_ByteStyleRun(
        span: totalTextBytes - bytePos,
        fontSize: defaultSize,
        bold: false,
        italic: false,
        underline: false,
      ));
    }

    return result;
  }

  static void _writeStyleRun(
    BytesBuilder out, {
    required int span,
    required double fontSizePt,
    required bool bold,
    required bool italic,
    required bool underline,
    required bool isRtl,
  }) {
    final payload = BytesBuilder(copy: false);
    // Base flags + direction
    payload.add(const [0x01, 0x00, 0x10, 0x00, 0x00, 0x00]);
    if (isRtl) {
      payload.add(const [0x40, 0x00, 0x40, 0x7F, 0x80, 0x00, 0x00, 0x00, 0x00, 0x00]);
    } else {
      payload.add(const [0x80, 0x00, 0x00, 0x00, 0x00, 0x00]);
    }

    // Tag 00 7F: font size in 1/2000 pt units
    final rawSize = (fontSizePt.clamp(8.0, 72.0) * 2000.0).round();
    payload.add(const [0x00, 0x7F]);
    _addUint32(payload, rawSize);

    if (bold) {
      payload.add(const [0x02, 0x7F, 0xBC, 0x02]);
    }
    if (italic) {
      payload.add(const [0x08, 0x7F, 0x01, 0x00]);
    }
    if (underline) {
      payload.add(const [0x80, 0x7F, 0x02, 0x00]);
    }

    final payloadBytes = payload.toBytes();
    final bd = ByteData.sublistView(payloadBytes);
    // Update header length slot at payload[2] if needed, keeping exact rlen
    bd.setUint16(2, payloadBytes.length - 6, Endian.little);

    _addUint32(out, span);
    _addUint32(out, payloadBytes.length);
    out.add(payloadBytes);
  }

  static void _writeVisualLineRecords(
    BytesBuilder out,
    List<EncodedInPageParagraph> paras,
  ) {
    for (final ep in paras) {
      final totalLen = ep.bytes.length;
      // Split paragraphs into chunks <= 250 bytes so uint16 span fields remain valid.
      var offset = 0;
      while (offset < totalLen || totalLen == 0) {
        final chunk = totalLen == 0
            ? 0
            : (totalLen - offset > 250 ? 250 : totalLen - offset);
        final isLast = (offset + chunk >= totalLen);
        _addUint32(out, chunk);
        out.add(const [0x5C, 0xE8, 0x00, 0x00]); // Line marker
        _addUint32(out, isLast ? 1 : 0);
        _addUint32(out, 46); // Standard 1-line payload length
        out.add(const [0xEC, 0xB6, 0x00, 0x00]); // Visual frame tag
        out.add(const [0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x7A, 0x10, 0x00]);
        out.add(const [0x03, 0x7F, 0x01, 0x00, 0x00, 0x00]);
        final u16End = chunk.clamp(0, 65535);
        out.add([u16End & 0xFF, (u16End >> 8) & 0xFF]);
        out.add(const [0x7E, 0x3D, 0x10, 0x00, 0xC0, 0x7A, 0x10, 0x00]);
        out.add(const [0xF9, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]);
        out.add(const [0x08, 0x16, 0x00, 0x00]);
        offset += chunk;
        if (totalLen == 0 || isLast) break;
      }
    }
  }

  static ({Uint8List prefix, Uint8List storyHeader}) _buildHeaderAndStoryPreamble(
    UrduDocument doc,
  ) {
    final prefix = Uint8List(_sec3Offset);
    // Stream version header
    prefix[2] = 0x02;
    prefix[4] = 0x01;

    final pbd = ByteData.sublistView(prefix);
    const secDefaults = [0x0816, 0x0816, 0x0816, 0x082C, 0x082C, 0x082C, 0x0860];
    for (var i = 0; i < 7; i++) {
      pbd.setUint16(16 + i * 6, i, Endian.little);
      pbd.setUint32(16 + i * 6 + 2, secDefaults[i], Endian.little);
    }

    // Standard InPage 9-color palette labels
    const colors = [
      (0x348, 'None'),
      (0x376, 'White'),
      (0x3A4, 'Black'),
      (0x3D2, 'Gray'),
      (0x400, 'Red'),
      (0x42E, 'Yellow'),
      (0x45C, 'Green'),
      (0x48A, 'Cyan'),
      (0x4B8, 'Blue'),
      (0x4E6, 'Magenta'),
    ];
    for (final (off, name) in colors) {
      final bytes = ascii.encode(name);
      prefix.setRange(off, off + bytes.length, bytes);
    }

    // Signature at 0x0816..0x082C
    final sig = ascii.encode(_docSignature);
    prefix.setRange(0x0816, 0x0816 + sig.length, sig);

    // Story header (0x627 bytes)
    final storyHeader = Uint8List(0x627);
    storyHeader[0] = 0x01;
    storyHeader[2] = 0x02;
    storyHeader[16] = 0x01;
    storyHeader[20] = 0x06;
    storyHeader[22] = 0x07;

    // Encode page width/height metadata in InPage units (mm * 100 approx)
    final sbd = ByteData.sublistView(storyHeader);
    final wVal = (doc.isLandscape ? doc.pageSize.heightMm : doc.pageSize.widthMm) * 100;
    final hVal = (doc.isLandscape ? doc.pageSize.widthMm : doc.pageSize.heightMm) * 100;
    sbd.setUint32(0x110, wVal.round(), Endian.little);
    sbd.setUint32(0x114, hVal.round(), Endian.little);

    // Style & standard InPage font table entries
    void putStr(int off, String s) {
      final b = ascii.encode(s);
      storyHeader.setRange(off, off + b.length, b);
    }

    putStr(0x44E, 'Normal');
    putStr(0x4D9, 'Noori Nastaliq');
    putStr(0x50F, 'Naskh');
    putStr(0x545, 'Noori Character');
    putStr(0x57B, 'Arial');
    putStr(0x5B1, 'Simplified Arabic');
    putStr(0x5E7, 'ZoharSindhi');

    // Story text table sentinel right before paragraph records
    storyHeader[0x61D] = 0x01;
    storyHeader[0x621] = 0x0D;

    return (prefix: prefix, storyHeader: storyHeader);
  }

  static Uint8List _buildStoryFramePreamble() {
    final frame = Uint8List(294);
    frame[0] = 0x67;
    frame[2] = 0x65;
    frame[4] = 0xFF;
    frame[5] = 0xFF;
    frame[6] = 0xFF;
    frame[7] = 0xFF;
    frame[10] = 0x32;
    frame[20] = 0x01;
    frame[258] = 0xFF;
    frame[259] = 0xFF;
    frame[260] = 0xFF;
    frame[261] = 0xFF;
    frame[270] = 0x01;
    frame[274] = 0x02;
    frame[280] = 0x01;
    frame[282] = 0x08;
    return frame;
  }

  static void _addUint32(BytesBuilder out, int value) {
    out.add([
      value & 0xFF,
      (value >> 8) & 0xFF,
      (value >> 16) & 0xFF,
      (value >> 24) & 0xFF,
    ]);
  }
}

class _ByteStyleRun {
  const _ByteStyleRun({
    required this.span,
    required this.fontSize,
    required this.bold,
    required this.italic,
    required this.underline,
  });

  final int span;
  final double fontSize;
  final bool bold;
  final bool italic;
  final bool underline;
}
