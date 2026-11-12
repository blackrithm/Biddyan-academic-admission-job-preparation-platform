import 'dart:async';

import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../services/speech_service.dart';
import '../widgets/brand_navigation.dart';

enum _VocabularyLayout { list, grid }

class VocabularyScreen extends StatefulWidget {
  const VocabularyScreen({super.key, this.service});

  final LearningContentService? service;

  @override
  State<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends State<VocabularyScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _favoriteIds = <String>{};
  final Set<String> _expandedIds = <String>{};
  String? _selectedLetter;
  String _query = '';
  bool _favoritesOnly = false;
  _VocabularyLayout _layout = _VocabularyLayout.list;
  late final Future<List<LearningContent>> _words;

  LearningContentService get _service =>
      widget.service ?? LearningContentService(apiClient);

  @override
  void initState() {
    super.initState();
    _words = _service.list(kind: 'vocabulary');
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const BrandHeader(),
        body: FutureBuilder<List<LearningContent>>(
          future: _words,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Text('Vocabulary লোড হয়নি: ${snapshot.error}'),
              );
            }

            final words = (snapshot.data ?? const <LearningContent>[])
                .map(_VocabularyWord.fromContent)
                .toList();
            final normalizedQuery = _query.trim().toLowerCase();
            final visibleWords = words.where((word) {
              if (_selectedLetter != null &&
                  !word.word.toUpperCase().startsWith(_selectedLetter!)) {
                return false;
              }
              if (_favoritesOnly && !_favoriteIds.contains(word.id)) {
                return false;
              }
              if (normalizedQuery.isEmpty) return true;
              return [
                word.word,
                word.meaning,
                word.synonyms,
                word.antonyms,
                word.sentence,
              ].any((value) => value.toLowerCase().contains(normalizedQuery));
            }).toList();
            final allVisibleExpanded = visibleWords.isNotEmpty &&
                visibleWords.every((word) => _expandedIds.contains(word.id));

            return LayoutBuilder(
              builder: (context, constraints) {
                final horizontalPadding =
                    constraints.maxWidth < 600 ? 16.0 : 24.0;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        12,
                        horizontalPadding,
                        16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _VocabularyHeader(
                            wordCount: words.length,
                            favoriteCount: _favoriteIds.length,
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const ValueKey('vocabulary-search'),
                                  controller: _searchController,
                                  onChanged: (value) =>
                                      setState(() => _query = value),
                                  textInputAction: TextInputAction.search,
                                  decoration: InputDecoration(
                                    hintText: 'শব্দ বা বাংলা অর্থ দিয়ে খুঁজুন...',
                                    prefixIcon: const Icon(Icons.search),
                                    suffixIcon: _query.isEmpty
                                        ? null
                                        : IconButton(
                                            key: const ValueKey(
                                                'vocabulary-clear-search'),
                                            tooltip: 'খোঁজা মুছুন',
                                            onPressed: () {
                                              _searchController.clear();
                                              setState(() => _query = '');
                                            },
                                            icon: const Icon(Icons.close),
                                          ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SegmentedButton<_VocabularyLayout>(
                                showSelectedIcon: false,
                                segments: const [
                                  ButtonSegment(
                                    value: _VocabularyLayout.list,
                                    icon: Icon(Icons.format_list_bulleted),
                                    tooltip: 'তালিকা',
                                  ),
                                  ButtonSegment(
                                    value: _VocabularyLayout.grid,
                                    icon: Icon(Icons.grid_view_rounded),
                                    tooltip: 'গ্রিড',
                                  ),
                                ],
                                selected: {_layout},
                                onSelectionChanged: (value) => setState(
                                  () => _layout = value.first,
                                ),
                                style: const ButtonStyle(
                                  visualDensity: VisualDensity.compact,
                                  padding: WidgetStatePropertyAll(
                                    EdgeInsets.symmetric(horizontal: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 42,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                _FilterPill(
                                  label: 'সব',
                                  selected: !_favoritesOnly &&
                                      _selectedLetter == null,
                                  onTap: () => setState(() {
                                    _favoritesOnly = false;
                                    _selectedLetter = null;
                                  }),
                                ),
                                const SizedBox(width: 7),
                                _FilterPill(
                                  label: '☆ পছন্দ',
                                  selected: _favoritesOnly,
                                  onTap: () => setState(
                                    () => _favoritesOnly = true,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                for (var code = 65; code <= 90; code++) ...[
                                  _FilterPill(
                                    key: ValueKey(
                                      'vocabulary-letter-${String.fromCharCode(code)}',
                                    ),
                                    label: String.fromCharCode(code),
                                    selected: _selectedLetter ==
                                        String.fromCharCode(code),
                                    onTap: () => setState(
                                      () => _selectedLetter =
                                          String.fromCharCode(code),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${visibleWords.length}টি শব্দ দেখানো হচ্ছে',
                                  style: const TextStyle(
                                    color: AppConstants.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (visibleWords.isNotEmpty)
                                TextButton.icon(
                                  onPressed: () => setState(() {
                                    if (allVisibleExpanded) {
                                      _expandedIds.removeAll(
                                        visibleWords.map((word) => word.id),
                                      );
                                    } else {
                                      _expandedIds.addAll(
                                        visibleWords.map((word) => word.id),
                                      );
                                    }
                                  }),
                                  icon: Icon(
                                    allVisibleExpanded
                                        ? Icons.unfold_less
                                        : Icons.unfold_more,
                                    size: 18,
                                  ),
                                  label: Text(
                                    allVisibleExpanded
                                        ? 'সব বন্ধ'
                                        : 'সব খুলুন',
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Expanded(
                            child: visibleWords.isEmpty
                                ? const _VocabularyEmptyState()
                                : _layout == _VocabularyLayout.list
                                    ? ListView.separated(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        itemCount: visibleWords.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(height: 8),
                                        itemBuilder: (context, index) {
                                          final word = visibleWords[index];
                                          return _VocabularyEntry(
                                            key: ValueKey(
                                                'vocabulary-word-${word.id}'),
                                            entry: word,
                                            isFavorite: _favoriteIds
                                                .contains(word.id),
                                            isExpanded:
                                                _expandedIds.contains(word.id),
                                            onToggleFavorite: () => setState(() {
                                              if (!_favoriteIds.add(word.id)) {
                                                _favoriteIds.remove(word.id);
                                              }
                                            }),
                                            onToggleExpansion: () =>
                                                _toggleExpanded(word.id),
                                          );
                                        },
                                      )
                                    : GridView.builder(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        gridDelegate:
                                            const SliverGridDelegateWithMaxCrossAxisExtent(
                                          maxCrossAxisExtent: 320,
                                          mainAxisExtent: 260,
                                          crossAxisSpacing: 12,
                                          mainAxisSpacing: 12,
                                        ),
                                        itemCount: visibleWords.length,
                                        itemBuilder: (context, index) {
                                          final word = visibleWords[index];
                                          return _VocabularyEntry(
                                            key: ValueKey(
                                                'vocabulary-word-${word.id}'),
                                            entry: word,
                                            isGrid: true,
                                            isFavorite: _favoriteIds
                                                .contains(word.id),
                                            isExpanded:
                                                _expandedIds.contains(word.id),
                                            onToggleFavorite: () => setState(() {
                                              if (!_favoriteIds.add(word.id)) {
                                                _favoriteIds.remove(word.id);
                                              }
                                            }),
                                            onToggleExpansion: () =>
                                                _toggleExpanded(word.id),
                                          );
                                        },
                                      ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      );

  void _toggleExpanded(String id) => setState(() {
        if (!_expandedIds.add(id)) _expandedIds.remove(id);
      });
}

class _VocabularyHeader extends StatelessWidget {
  const _VocabularyHeader({
    required this.wordCount,
    required this.favoriteCount,
  });

  final int wordCount;
  final int favoriteCount;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppConstants.primary.withValues(alpha: .08)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1000343A),
              blurRadius: 16,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 14,
          spacing: 16,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppConstants.primary,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x2600343A),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 13),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'শব্দভান্ডার',
                        style: TextStyle(
                          color: AppConstants.primary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'শব্দে ট্যাপ করুন — অর্থ, প্রতিশব্দ, বিপরীত শব্দ ও উদাহরণ দেখুন',
                        style: TextStyle(
                          color: AppConstants.mutedText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _CountPill(
                  icon: Icons.menu_book_outlined,
                  label: '$wordCountটি শব্দ',
                ),
                _CountPill(
                  icon: Icons.star_outline_rounded,
                  label: '$favoriteCountটি পছন্দ',
                  color: AppConstants.golden,
                ),
              ],
            ),
          ],
        ),
      );
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.icon,
    required this.label,
    this.color = AppConstants.primary,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: AppConstants.background),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected
            ? AppConstants.primary
            : Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            constraints: const BoxConstraints(minWidth: 40),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: selected
                    ? AppConstants.primary
                    : const Color(0xFFE2E8E5),
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? Colors.white : AppConstants.mutedText,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
}

class _VocabularyWord {
  const _VocabularyWord({
    required this.id,
    required this.word,
    required this.meaning,
    required this.partOfSpeech,
    required this.synonyms,
    required this.antonyms,
    required this.sentence,
  });

  final String id;
  final String word;
  final String meaning;
  final String partOfSpeech;
  final String synonyms;
  final String antonyms;
  final String sentence;

  factory _VocabularyWord.fromContent(LearningContent item) =>
      _VocabularyWord(
        id: item.id,
        word: item.title,
        meaning: item.summary,
        partOfSpeech: item.metadata['partOfSpeech']?.toString() ??
          item.metadata['part_of_speech']?.toString() ??
          '',
        synonyms: item.metadata['synonyms']?.toString() ?? '',
        antonyms: item.metadata['antonyms']?.toString() ?? '',
        sentence: item.content,
      );
}

class _VocabularyEmptyState extends StatelessWidget {
  const _VocabularyEmptyState();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.menu_book_outlined,
              size: 42,
              color: AppConstants.primary.withValues(alpha: .42),
            ),
            const SizedBox(height: 10),
            const Text(
              'এই খোঁজে কোনো শব্দ পাওয়া যায়নি',
              style: TextStyle(
                color: AppConstants.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'অন্য শব্দ বা অক্ষর দিয়ে চেষ্টা করুন।',
              style: TextStyle(color: AppConstants.mutedText),
            ),
          ],
        ),
      );
}

class _VocabularyEntry extends StatelessWidget {
  const _VocabularyEntry({
    super.key,
    required this.entry,
    required this.isFavorite,
    required this.isExpanded,
    required this.onToggleFavorite,
    required this.onToggleExpansion,
    this.isGrid = false,
  });

  final _VocabularyWord entry;
  final bool isFavorite;
  final bool isExpanded;
  final bool isGrid;
  final VoidCallback onToggleFavorite;
  final VoidCallback onToggleExpansion;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onToggleExpansion,
          child: Padding(
            padding: EdgeInsets.all(isGrid ? 15 : 12),
            child: isGrid ? _buildGridEntry(context) : _buildListEntry(context),
          ),
        ),
      );

  Widget _buildListEntry(BuildContext context) => Column(
        children: [
          Row(
            children: [
              _WordMark(word: entry.word, compact: true),
              const SizedBox(width: 12),
              Expanded(child: _WordTitle(entry: entry)),
              _EntryActions(
                entry: entry,
                isFavorite: isFavorite,
                onToggleFavorite: onToggleFavorite,
              ),
              Icon(
                isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                color: AppConstants.mutedText,
              ),
            ],
          ),
          if (isExpanded) ...[
            const SizedBox(height: 11),
            const Divider(height: 1),
            const SizedBox(height: 10),
            _WordDetails(entry: entry),
          ],
        ],
      );

  Widget _buildGridEntry(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.partOfSpeech.toUpperCase(),
                  style: const TextStyle(
                    color: AppConstants.mutedText,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _EntryActions(
                entry: entry,
                isFavorite: isFavorite,
                onToggleFavorite: onToggleFavorite,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 7),
          Center(child: _WordMark(word: entry.word)),
          const SizedBox(height: 8),
          Center(
            child: Text(
              entry.word,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: isExpanded
                ? SingleChildScrollView(child: _WordDetails(entry: entry))
                : Center(
                    child: Text(
                      entry.meaning.isEmpty
                          ? 'বিস্তারিত দেখতে ট্যাপ করুন'
                          : entry.meaning,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppConstants.mutedText,
                        fontSize: 13,
                      ),
                    ),
                  ),
          ),
          if (!isExpanded)
            const Text(
              'বিস্তারিত দেখতে ট্যাপ করুন',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppConstants.primary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      );
}

class _WordMark extends StatelessWidget {
  const _WordMark({required this.word, this.compact = false});

  final String word;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 42.0 : 54.0;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFE7F2EF),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Text(
        word.isEmpty ? '?' : word[0].toUpperCase(),
        style: TextStyle(
          color: AppConstants.primary,
          fontSize: compact ? 19 : 23,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _WordTitle extends StatelessWidget {
  const _WordTitle({required this.entry});

  final _VocabularyWord entry;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 7,
            runSpacing: 3,
            children: [
              Text(
                entry.word,
                style: const TextStyle(
                  color: AppConstants.primary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (entry.partOfSpeech.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFDCE6E2)),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    entry.partOfSpeech.toUpperCase(),
                    style: const TextStyle(
                      color: AppConstants.mutedText,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          if (entry.meaning.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              entry.meaning,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppConstants.mutedText,
                fontSize: 12,
              ),
            ),
          ],
        ],
      );
}

class _EntryActions extends StatelessWidget {
  const _EntryActions({
    required this.entry,
    required this.isFavorite,
    required this.onToggleFavorite,
    this.compact = false,
  });

  final _VocabularyWord entry;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'উচ্চারণ শুনুন',
            visualDensity: VisualDensity.compact,
            onPressed: () =>
                unawaited(SpeechPlaybackService.instance.speakText(entry.word)),
            icon: const Icon(Icons.volume_up_outlined, size: 19),
          ),
          IconButton(
            key: ValueKey('vocabulary-favorite-${entry.id}'),
            tooltip: isFavorite ? 'পছন্দ থেকে সরান' : 'পছন্দে রাখুন',
            visualDensity: VisualDensity.compact,
            onPressed: onToggleFavorite,
            icon: Icon(
              isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
              size: 20,
              color: isFavorite ? AppConstants.golden : AppConstants.mutedText,
            ),
          ),
        ],
      );
}

class _WordDetails extends StatelessWidget {
  const _WordDetails({required this.entry});

  final _VocabularyWord entry;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (entry.synonyms.isNotEmpty)
            _WordTagGroup(
              label: 'প্রতিশব্দ · Synonym',
              value: entry.synonyms,
              color: AppConstants.primary,
              background: const Color(0xFFE5F2EF),
            ),
          if (entry.antonyms.isNotEmpty) ...[
            if (entry.synonyms.isNotEmpty) const SizedBox(height: 9),
            _WordTagGroup(
              label: 'বিপরীত শব্দ · Antonym',
              value: entry.antonyms,
              color: AppConstants.accent,
              background: const Color(0xFFF9E9E8),
            ),
          ],
          if (entry.sentence.isNotEmpty) ...[
            if (entry.synonyms.isNotEmpty || entry.antonyms.isNotEmpty)
              const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F5F2),
                borderRadius: BorderRadius.circular(10),
                border: const Border(
                  left: BorderSide(color: AppConstants.primary, width: 3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'উদাহরণ · Example',
                    style: TextStyle(
                      color: AppConstants.mutedText,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.sentence,
                    style: const TextStyle(
                      color: AppConstants.primary,
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
}

class _WordTagGroup extends StatelessWidget {
  const _WordTagGroup({
    required this.label,
    required this.value,
    required this.color,
    required this.background,
  });

  final String label;
  final String value;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final tags = value
        .split(RegExp(r'[,;|]'))
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 5,
          children: [
            for (final tag in tags)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  tag,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}