import 'dart:typed_data';

/// Pure-Dart Microsoft OLE2 Compound File Binary Format (CFBF v3, 512B/4096B)
/// reader and writer for `.inp` and `.B01` InPage documents.
class Ole2Codec {
  Ole2Codec._();

  static const List<int> _magic = [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1];
  static const int _freeSect = 0xFFFFFFFF;
  static const int _endOfChain = 0xFFFFFFFE;
  static const int _fatSect = 0xFFFFFFFD;
  static const int _difSect = 0xFFFFFFFC;
  static const int _noStream = 0xFFFFFFFF;

  static bool isOle2(Uint8List bytes) {
    if (bytes.length < 512) return false;
    for (var i = 0; i < 8; i++) {
      if (bytes[i] != _magic[i]) return false;
    }
    return true;
  }

  static Map<String, Uint8List> readStreams(Uint8List bytes) {
    if (!isOle2(bytes)) {
      throw const FormatException('Not a valid OLE2 compound binary file.');
    }

    final bd = ByteData.sublistView(bytes);
    final secShift = bd.getUint16(30, Endian.little);
    final miniShift = bd.getUint16(32, Endian.little);
    final secSize = 1 << secShift;
    final miniSize = 1 << miniShift;
    final fatCount = bd.getUint32(44, Endian.little);
    final dirStart = bd.getUint32(48, Endian.little);
    final miniCutoff = bd.getUint32(56, Endian.little);
    final miniFatStart = bd.getUint32(60, Endian.little);
    final firstDifat = bd.getUint32(68, Endian.little);
    final difatCount = bd.getUint32(72, Endian.little);

    // 1. Collect FAT sector numbers from header DIFAT (109) + chained DIFAT sectors.
    final fatSectorIds = <int>[];
    for (var i = 0; i < 109 && fatSectorIds.length < fatCount; i++) {
      final sid = bd.getUint32(76 + i * 4, Endian.little);
      if (sid < _difSect) fatSectorIds.add(sid);
    }

    var difatCur = firstDifat;
    var difatIdx = 0;
    final difatSeen = <int>{};
    while (difatCur < _difSect &&
        difatIdx < difatCount &&
        fatSectorIds.length < fatCount &&
        !difatSeen.contains(difatCur)) {
      difatSeen.add(difatCur);
      final off = (difatCur + 1) * secSize;
      if (off + secSize > bytes.length) break;
      final slots = (secSize ~/ 4) - 1;
      for (var i = 0; i < slots && fatSectorIds.length < fatCount; i++) {
        final sid = bd.getUint32(off + i * 4, Endian.little);
        if (sid < _difSect) fatSectorIds.add(sid);
      }
      difatCur = bd.getUint32(off + slots * 4, Endian.little);
      difatIdx++;
    }

    // 2. Build FAT table.
    final fat = <int>[];
    for (final sid in fatSectorIds) {
      final off = (sid + 1) * secSize;
      if (off + secSize > bytes.length) break;
      for (var j = 0; j < secSize; j += 4) {
        fat.add(bd.getUint32(off + j, Endian.little));
      }
    }

    Uint8List readChain(int startSector, [int? maxBytes]) {
      final out = BytesBuilder(copy: false);
      var cur = startSector;
      final seen = <int>{};
      while (cur < _difSect && !seen.contains(cur)) {
        seen.add(cur);
        final off = (cur + 1) * secSize;
        if (off >= bytes.length) break;
        final end = (off + secSize) <= bytes.length ? off + secSize : bytes.length;
        out.add(Uint8List.sublistView(bytes, off, end));
        if (maxBytes != null && out.length >= maxBytes) break;
        if (cur >= fat.length) break;
        cur = fat[cur];
      }
      final all = out.toBytes();
      if (maxBytes != null && all.length > maxBytes) {
        return Uint8List.sublistView(all, 0, maxBytes);
      }
      return all;
    }

    // 3. Parse directory entries.
    final dirBytes = readChain(dirStart);
    final entries = <_DirEntry>[];
    for (var off = 0; off + 128 <= dirBytes.length; off += 128) {
      final ebd = ByteData.sublistView(dirBytes, off, off + 128);
      final nameLen = ebd.getUint16(64, Endian.little);
      final type = dirBytes[off + 66];
      final start = ebd.getUint32(116, Endian.little);
      final size = ebd.getUint32(120, Endian.little);
      if ((type == 1 || type == 2 || type == 5) && nameLen >= 2 && nameLen <= 64) {
        final codeUnits = <int>[];
        for (var j = 0; j < nameLen - 2; j += 2) {
          codeUnits.add(ebd.getUint16(j, Endian.little));
        }
        entries.add(_DirEntry(
          name: String.fromCharCodes(codeUnits),
          type: type,
          startSector: start,
          size: size,
        ));
      }
    }

    if (entries.isEmpty) return const {};

    // 4. MiniStream & MiniFAT.
    final root = entries.firstWhere((e) => e.type == 5, orElse: () => entries.first);
    final miniStream = root.size > 0 && root.startSector < _difSect
        ? readChain(root.startSector, root.size)
        : Uint8List(0);

    final miniFat = <int>[];
    if (miniFatStart < _difSect) {
      final mfBytes = readChain(miniFatStart);
      final mfBd = ByteData.sublistView(mfBytes);
      for (var i = 0; i + 4 <= mfBytes.length; i += 4) {
        miniFat.add(mfBd.getUint32(i, Endian.little));
      }
    }

    Uint8List readMiniChain(int start, int size) {
      final out = BytesBuilder(copy: false);
      var cur = start;
      final seen = <int>{};
      while (cur < _difSect && !seen.contains(cur) && out.length < size) {
        seen.add(cur);
        final off = cur * miniSize;
        if (off >= miniStream.length) break;
        final end = (off + miniSize) <= miniStream.length ? off + miniSize : miniStream.length;
        out.add(Uint8List.sublistView(miniStream, off, end));
        if (cur >= miniFat.length) break;
        cur = miniFat[cur];
      }
      final all = out.toBytes();
      return all.length > size ? Uint8List.sublistView(all, 0, size) : all;
    }

    final result = <String, Uint8List>{};
    for (final e in entries) {
      if (e.type != 2) continue;
      if (e.size == 0) {
        result[e.name] = Uint8List(0);
      } else if (e.size < miniCutoff && miniStream.isNotEmpty) {
        result[e.name] = readMiniChain(e.startSector, e.size);
      } else {
        result[e.name] = readChain(e.startSector, e.size);
      }
    }
    return result;
  }

  /// Writes a valid 512-byte sector OLE2 CFBF v3 file from flat [streams].
  static Uint8List writeStreams(Map<String, Uint8List> streams) {
    const int secSize = 512;
    const int miniSize = 64;
    const int miniCutoff = 4096;

    // Sort stream names in CFBF directory order (length first, then uppercase UTF-16).
    final names = streams.keys.toList()..sort(_cfbfNameCompare);

    final fat = <int>[];
    int allocSectorChain(int count) {
      if (count <= 0) return _endOfChain;
      final first = fat.length;
      for (var i = 0; i < count; i++) {
        fat.add(i == count - 1 ? _endOfChain : fat.length + 1);
      }
      return first;
    }

    // Separate mini-streams (<4096B) and regular streams (>=4096B).
    final miniBuf = BytesBuilder();
    final miniFat = <int>[];
    final streamMeta = <String, ({int start, int size})>{};
    final sectorPayloads = <Uint8List>[];

    void addRegularPayload(Uint8List data, int startSector) {
      final totalSectors = (data.length + secSize - 1) ~/ secSize;
      for (var i = 0; i < totalSectors; i++) {
        final sec = Uint8List(secSize);
        final off = i * secSize;
        final chunkLen = (off + secSize <= data.length) ? secSize : data.length - off;
        sec.setRange(0, chunkLen, data, off);
        while (sectorPayloads.length <= startSector + i) {
          sectorPayloads.add(Uint8List(secSize));
        }
        sectorPayloads[startSector + i] = sec;
      }
    }

    // 1. Allocate regular streams first.
    for (final name in names) {
      final data = streams[name]!;
      if (data.length >= miniCutoff) {
        final numSectors = (data.length + secSize - 1) ~/ secSize;
        final start = allocSectorChain(numSectors);
        addRegularPayload(data, start);
        streamMeta[name] = (start: start, size: data.length);
      }
    }

    // 2. Pack mini-streams into MiniStream + MiniFAT.
    for (final name in names) {
      final data = streams[name]!;
      if (data.length < miniCutoff) {
        if (data.isEmpty) {
          streamMeta[name] = (start: _endOfChain, size: 0);
          continue;
        }
        final blocks = (data.length + miniSize - 1) ~/ miniSize;
        final firstMini = miniFat.length;
        for (var i = 0; i < blocks; i++) {
          miniFat.add(i == blocks - 1 ? _endOfChain : miniFat.length + 1);
          final blk = Uint8List(miniSize);
          final off = i * miniSize;
          final chunkLen = (off + miniSize <= data.length) ? miniSize : data.length - off;
          blk.setRange(0, chunkLen, data, off);
          miniBuf.add(blk);
        }
        streamMeta[name] = (start: firstMini, size: data.length);
      }
    }

    final miniStreamBytes = miniBuf.toBytes();
    var rootStart = _endOfChain;
    if (miniStreamBytes.isNotEmpty) {
      final numSectors = (miniStreamBytes.length + secSize - 1) ~/ secSize;
      rootStart = allocSectorChain(numSectors);
      addRegularPayload(miniStreamBytes, rootStart);
    }

    // 3. Allocate MiniFAT sectors if needed.
    var miniFatStart = _endOfChain;
    var miniFatSectorCount = 0;
    if (miniFat.isNotEmpty) {
      final mfBytes = Uint8List(((miniFat.length * 4 + secSize - 1) ~/ secSize) * secSize);
      final mfBd = ByteData.sublistView(mfBytes);
      for (var i = 0; i < miniFat.length; i++) {
        mfBd.setUint32(i * 4, miniFat[i], Endian.little);
      }
      for (var i = miniFat.length * 4; i < mfBytes.length; i += 4) {
        mfBd.setUint32(i, _freeSect, Endian.little);
      }
      miniFatSectorCount = mfBytes.length ~/ secSize;
      miniFatStart = allocSectorChain(miniFatSectorCount);
      addRegularPayload(mfBytes, miniFatStart);
    }

    // 4. Build balanced directory tree entries (Root at 0, streams at 1..N).
    final dirCount = 1 + names.length;
    final dirSectors = (dirCount * 128 + secSize - 1) ~/ secSize;
    final dirStart = allocSectorChain(dirSectors);
    final dirBytes = Uint8List(dirSectors * secSize);

    int buildTree(int lo, int hi, int color) {
      if (lo > hi) return _noStream;
      final mid = (lo + hi) >> 1;
      final left = buildTree(lo, mid - 1, 1 - color);
      final right = buildTree(mid + 1, hi, 1 - color);
      final entryIndex = 1 + mid;
      final name = names[mid];
      final meta = streamMeta[name]!;
      _writeDirEntry(
        buffer: dirBytes,
        offset: entryIndex * 128,
        name: name,
        type: 2,
        color: color,
        leftSibling: left,
        rightSibling: right,
        childId: _noStream,
        startSector: meta.start,
        size: meta.size,
      );
      return entryIndex;
    }

    final rootChild = names.isEmpty ? _noStream : buildTree(0, names.length - 1, 1);
    _writeDirEntry(
      buffer: dirBytes,
      offset: 0,
      name: 'Root Entry',
      type: 5,
      color: 1,
      leftSibling: _noStream,
      rightSibling: _noStream,
      childId: rootChild,
      startSector: rootStart,
      size: miniStreamBytes.length,
    );
    addRegularPayload(dirBytes, dirStart);

    // 5. Allocate FAT sectors themselves (iterate until stable).
    var fatSectorCount = ((fat.length * 4 + secSize - 1) ~/ secSize).clamp(1, 109);
    while (fatSectorCount * (secSize ~/ 4) < fat.length + fatSectorCount) {
      fatSectorCount++;
    }
    final fatSectorIds = <int>[];
    for (var i = 0; i < fatSectorCount; i++) {
      fatSectorIds.add(fat.length);
      fat.add(_fatSect);
    }

    // Write FAT sectors into sectorPayloads.
    for (var fIdx = 0; fIdx < fatSectorCount; fIdx++) {
      final sec = Uint8List(secSize);
      final sbd = ByteData.sublistView(sec);
      for (var slot = 0; slot < secSize ~/ 4; slot++) {
        final idx = fIdx * (secSize ~/ 4) + slot;
        sbd.setUint32(slot * 4, idx < fat.length ? fat[idx] : _freeSect, Endian.little);
      }
      final sid = fatSectorIds[fIdx];
      while (sectorPayloads.length <= sid) {
        sectorPayloads.add(Uint8List(secSize));
      }
      sectorPayloads[sid] = sec;
    }

    // 6. Assemble header + all sectors.
    final totalBytes = (1 + sectorPayloads.length) * secSize;
    final out = Uint8List(totalBytes);
    final hbd = ByteData.sublistView(out);
    for (var i = 0; i < 8; i++) {
      out[i] = _magic[i];
    }
    hbd.setUint16(24, 0x003E, Endian.little); // MinorVersion
    hbd.setUint16(26, 0x0003, Endian.little); // MajorVersion (v3)
    hbd.setUint16(28, 0xFFFE, Endian.little); // Little-endian
    hbd.setUint16(30, 0x0009, Endian.little); // Sector shift 512B
    hbd.setUint16(32, 0x0006, Endian.little); // Mini sector shift 64B
    hbd.setUint32(44, fatSectorCount, Endian.little);
    hbd.setUint32(48, dirStart, Endian.little);
    hbd.setUint32(56, miniCutoff, Endian.little);
    hbd.setUint32(60, miniFatStart, Endian.little);
    hbd.setUint32(64, miniFatSectorCount, Endian.little);
    hbd.setUint32(68, _endOfChain, Endian.little); // No chained DIFAT needed (<7 MB)
    hbd.setUint32(72, 0, Endian.little);
    for (var i = 0; i < 109; i++) {
      hbd.setUint32(
        76 + i * 4,
        i < fatSectorIds.length ? fatSectorIds[i] : _freeSect,
        Endian.little,
      );
    }

    for (var i = 0; i < sectorPayloads.length; i++) {
      out.setRange((i + 1) * secSize, (i + 2) * secSize, sectorPayloads[i]);
    }
    return out;
  }

  static void _writeDirEntry({
    required Uint8List buffer,
    required int offset,
    required String name,
    required int type,
    required int color,
    required int leftSibling,
    required int rightSibling,
    required int childId,
    required int startSector,
    required int size,
  }) {
    final bd = ByteData.sublistView(buffer, offset, offset + 128);
    final units = name.codeUnits.take(31).toList();
    for (var i = 0; i < units.length; i++) {
      bd.setUint16(i * 2, units[i], Endian.little);
    }
    bd.setUint16(64, (units.length + 1) * 2, Endian.little);
    buffer[offset + 66] = type;
    buffer[offset + 67] = color;
    bd.setUint32(68, leftSibling, Endian.little);
    bd.setUint32(72, rightSibling, Endian.little);
    bd.setUint32(76, childId, Endian.little);
    bd.setUint32(116, startSector, Endian.little);
    bd.setUint32(120, size, Endian.little);
  }

  static int _cfbfNameCompare(String a, String b) {
    if (a.length != b.length) return a.length.compareTo(b.length);
    return a.toUpperCase().compareTo(b.toUpperCase());
  }
}

class _DirEntry {
  const _DirEntry({
    required this.name,
    required this.type,
    required this.startSector,
    required this.size,
  });

  final String name;
  final int type;
  final int startSector;
  final int size;
}
