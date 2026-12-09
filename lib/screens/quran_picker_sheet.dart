import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/quran_repository.dart';
import '../theme/app_theme.dart';

class QuranInsertionResult {
  const QuranInsertionResult({
    required this.text,
    required this.format,
  });

  final String text;
  final QuranInsertFormat format;
}

class QuranPickerSheet extends ConsumerStatefulWidget {
  const QuranPickerSheet({super.key});

  @override
  ConsumerState<QuranPickerSheet> createState() => _QuranPickerSheetState();
}

class _QuranPickerSheetState extends ConsumerState<QuranPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<SurahInfo> _allSurahs = const [];
  SurahInfo? _selectedSurah;
  int _fromAyah = 1;
  int _toAyah = 1;
  QuranInsertFormat _format = QuranInsertFormat.arabicAndUrdu;
  bool _includeCitation = true;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await ref.read(quranRepositoryProvider).loadSurahs();
      if (!mounted) return;
      setState(() {
        _allSurahs = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load Quran data: $e';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _selectSurah(SurahInfo surah) {
    setState(() {
      _selectedSurah = surah;
      _fromAyah = 1;
      _toAyah = surah.verses.length < 3 ? surah.verses.length : 3;
    });
  }

  void _insertSelected() {
    final surah = _selectedSurah;
    if (surah == null) return;
    final repo = ref.read(quranRepositoryProvider);
    final formatted = repo.formatVerseSelection(
      surah: surah,
      fromAyah: _fromAyah,
      toAyah: _toAyah,
      format: _format,
      includeCitation: _includeCitation,
    );
    Navigator.of(context).pop(QuranInsertionResult(text: formatted, format: _format));
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(quranRepositoryProvider);
    final filtered = repo.filterSurahs(_allSurahs, _searchCtrl.text);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
              child: Row(
                children: [
                  if (_selectedSurah != null)
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => setState(() => _selectedSurah = null),
                    )
                  else
                    const Icon(Icons.menu_book_rounded, color: AppPalette.emerald),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _selectedSurah == null
                          ? 'Quran Picker • انتخابِ آیات'
                          : '${_selectedSurah!.id}. ${_selectedSurah!.arabicName} (${_selectedSurah!.urduTitle})',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Expanded(child: Center(child: Text(_error!)))
            else if (_selectedSurah == null)
              Expanded(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search Surah by name, Urdu title, or number (1–114)...',
                          prefixIcon: const Icon(Icons.search),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        controller: scrollController,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final s = filtered[idx];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppPalette.emeraldSoft,
                              foregroundColor: AppPalette.emerald,
                              child: Text('${s.id}', style: const TextStyle(fontSize: 13)),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${s.transliteration} • ${s.urduTitle}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  s.arabicName,
                                  textDirection: TextDirection.rtl,
                                  style: const TextStyle(
                                    fontFamily: AppFonts.amiri,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: AppPalette.emerald,
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Text('${s.totalVerses} Ayahs • ${s.revelationType}'),
                            onTap: () => _selectSurah(s),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              )
            else
              Expanded(
                child: _buildSurahDetail(_selectedSurah!, scrollController),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSurahDetail(SurahInfo surah, ScrollController scrollController) {
    final maxV = surah.verses.length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: QuranInsertFormat.values.map((f) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f.label),
                        selected: _format == f,
                        onSelected: (_) => setState(() => _format = f),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _fromAyah,
                      decoration: const InputDecoration(
                        labelText: 'From Ayah',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(maxV, (i) => i + 1)
                          .map((n) => DropdownMenuItem(value: n, child: Text('Ayah $n')))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _fromAyah = v;
                          if (_toAyah < _fromAyah) _toAyah = _fromAyah;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _toAyah,
                      decoration: const InputDecoration(
                        labelText: 'To Ayah',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(maxV - _fromAyah + 1, (i) => _fromAyah + i)
                          .map((n) => DropdownMenuItem(value: n, child: Text('Ayah $n')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _toAyah = v);
                      },
                    ),
                  ),
                ],
              ),
              CheckboxListTile(
                value: _includeCitation,
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Include Surah & Ayah citation'),
                onChanged: (v) => setState(() => _includeCitation = v ?? true),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            controller: scrollController,
            padding: const EdgeInsets.all(12),
            itemCount: surah.verses.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (_, idx) {
              final v = surah.verses[idx];
              final inRange = v.number >= _fromAyah && v.number <= _toAyah;
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  setState(() {
                    _fromAyah = v.number;
                    _toAyah = v.number;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: inRange ? AppPalette.emeraldSoft.withValues(alpha: 0.55) : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${v.arabicText} ﴿${v.number}﴾',
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontFamily: AppFonts.amiri,
                          fontSize: 22,
                          height: 1.85,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        v.urduTranslation,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontFamily: AppFonts.notoNastaliq,
                          fontSize: 16,
                          height: 2.0,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.add_circle_outline),
                label: Text(
                  _fromAyah == _toAyah
                      ? 'Insert Ayah $_fromAyah into Document'
                      : 'Insert Ayahs $_fromAyah–$_toAyah into Document',
                ),
                onPressed: _insertSelected,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
