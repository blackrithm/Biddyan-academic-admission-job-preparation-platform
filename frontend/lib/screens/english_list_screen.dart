import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../services/bookmark_service.dart';
import '../widgets/brand_navigation.dart';

enum _EnglishSection { englishList, phrases }

enum _EnglishMode { read, practice }

class EnglishListScreen extends StatefulWidget {
  const EnglishListScreen({super.key, this.service});

  final LearningContentService? service;

  @override
  State<EnglishListScreen> createState() => _EnglishListScreenState();
}

class _EnglishListScreenState extends State<EnglishListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _expandedIds = <String>{};
  final Set<String> _bookmarkedIds = <String>{};
  final Set<String> _pendingBookmarkIds = <String>{};
  final Map<String, bool> _checkedAnswers = <String, bool>{};
  _EnglishSection _section = _EnglishSection.englishList;
  _EnglishMode _mode = _EnglishMode.read;
  String? _selectedTopic;
  String _query = '';
  bool _bookmarksOnly = false;
  bool _hasChangedExpansion = false;
  late final Future<List<LearningContent>> _items;

  LearningContentService get _service =>
      widget.service ?? LearningContentService(apiClient);

  @override
  void initState() {
    super.initState();
    _items = _service.list(kind: 'english_booster');
    _loadBookmarks();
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
          future: _items,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Text('English Booster লোড হয়নি: ${snapshot.error}'),
              );
            }

            final entries = (snapshot.data ?? const <LearningContent>[])
                .map(_EnglishEntry.fromContent)
                .toList();
            final sectionEntries = entries
                .where((entry) =>
                    (_section == _EnglishSection.phrases) ==
                    (entry.topic == 'Phrase & Idioms'))
                .toList();
            final topics =
                sectionEntries.map((entry) => entry.topic).toSet().toList();
            final query = _query.trim().toLowerCase();
            final filteredEntries = sectionEntries.where((entry) {
              if (_selectedTopic != null && entry.topic != _selectedTopic) {
                return false;
              }
              if (_bookmarksOnly && !_bookmarkedIds.contains(entry.id)) {
                return false;
              }
              if (query.isEmpty) return true;
              return [
                entry.title,
                entry.topic,
                entry.prompt,
                entry.answer,
                entry.explanation,
              ].any((value) => value.toLowerCase().contains(query));
            }).toList();
            final completedCount = filteredEntries
                .where((entry) => _checkedAnswers.containsKey(entry.id))
                .length;
            final correctCount = filteredEntries
                .where((entry) => _checkedAnswers[entry.id] == true)
                .length;
            final allExpanded = filteredEntries.isNotEmpty &&
                filteredEntries.asMap().entries.every(
                      (item) => _isExpanded(item.value, item.key),
                    );

            return LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 640;
                final horizontalPadding = compact ? 14.0 : 24.0;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        10,
                        horizontalPadding,
                        16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _EnglishHeader(
                            title: _section == _EnglishSection.englishList
                                ? 'English List'
                                : 'Phrase & Idioms',
                            exerciseCount: sectionEntries.length,
                            topicCount: topics.length,
                            mode: _mode,
                            correctCount: correctCount,
                            bookmarkCount: _bookmarkedIds.length,
                          ),
                          const SizedBox(height: 12),
                          SegmentedButton<_EnglishSection>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: _EnglishSection.englishList,
                                icon: Icon(Icons.format_list_bulleted),
                                label: Text('English List'),
                              ),
                              ButtonSegment(
                                value: _EnglishSection.phrases,
                                icon: Icon(Icons.chat_bubble_outline),
                                label: Text('Phrase & Idioms'),
                              ),
                            ],
                            selected: {_section},
                            onSelectionChanged: (value) => setState(() {
                              _section = value.first;
                              _selectedTopic = null;
                            }),
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                              padding: WidgetStatePropertyAll(
                                EdgeInsets.symmetric(horizontal: 10),
                              ),
                            ),
                          ),
                          const SizedBox(height: 9),
                          if (compact)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _searchField(),
                                const SizedBox(height: 8),
                                _modeSelector(),
                              ],
                            )
                          else
                            Row(
                              children: [
                                Expanded(child: _searchField()),
                                const SizedBox(width: 10),
                                _modeSelector(),
                              ],
                            ),
                          const SizedBox(height: 9),
                          SizedBox(
                            height: 40,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                _TopicPill(
                                  key: const ValueKey('english-topic-all'),
                                  label: 'সব topic',
                                  selected:
                                      _selectedTopic == null && !_bookmarksOnly,
                                  icon: Icons.check,
                                  onTap: () => setState(
                                    () {
                                      _selectedTopic = null;
                                      _bookmarksOnly = false;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 7),
                                _TopicPill(
                                  key: const ValueKey(
                                      'english-bookmarks-filter'),
                                  label: 'বুকমার্ক',
                                  selected: _bookmarksOnly,
                                  icon: Icons.bookmark_outline,
                                  onTap: () => setState(() {
                                    _bookmarksOnly = !_bookmarksOnly;
                                    _selectedTopic = null;
                                  }),
                                ),
                                const SizedBox(width: 7),
                                for (final topic in topics) ...[
                                  _TopicPill(
                                    key: ValueKey('english-topic-$topic'),
                                    label: topic,
                                    selected: _selectedTopic == topic,
                                    icon: _topicIcon(topic),
                                    onTap: () => setState(() {
                                      _selectedTopic = topic;
                                      _bookmarksOnly = false;
                                    }),
                                  ),
                                  const SizedBox(width: 7),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${filteredEntries.length}টি অনুশীলন দেখানো হচ্ছে',
                                  style: const TextStyle(
                                    color: AppConstants.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (filteredEntries.isNotEmpty)
                                TextButton.icon(
                                  onPressed: () => _toggleAll(filteredEntries),
                                  icon: Icon(
                                    allExpanded
                                        ? Icons.unfold_less
                                        : Icons.unfold_more,
                                    size: 17,
                                  ),
                                  label: Text(
                                    allExpanded ? 'সব বন্ধ' : 'সব খুলুন',
                                  ),
                                ),
                            ],
                          ),
                          if (_mode == _EnglishMode.practice &&
                              filteredEntries.isNotEmpty) ...[
                            Row(
                              children: [
                                Text(
                                  '$completedCount/${filteredEntries.length} সম্পন্ন · $correctCount সঠিক',
                                  style: const TextStyle(
                                    color: AppConstants.mutedText,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${completedCount * 100 ~/ filteredEntries.length}%',
                                  style: const TextStyle(
                                    color: AppConstants.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                minHeight: 5,
                                value: completedCount / filteredEntries.length,
                                backgroundColor: const Color(0xFFE1E9E5),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          const SizedBox(height: 2),
                          Expanded(
                            child: filteredEntries.isEmpty
                                ? const _EnglishEmptyState()
                                : ListView.separated(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    itemCount: filteredEntries.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: 8),
                                    itemBuilder: (context, index) {
                                      final entry = filteredEntries[index];
                                      return _EnglishEntryCard(
                                        key: ValueKey(
                                            '${_mode.name}-${entry.id}'),
                                        number: index + 1,
                                        entry: entry,
                                        mode: _mode,
                                        isExpanded: _isExpanded(entry, index),
                                        isBookmarked:
                                            _bookmarkedIds.contains(entry.id),
                                        checkedAnswer:
                                            _checkedAnswers[entry.id],
                                        onToggleExpansion: () =>
                                            _toggleExpansion(entry, index),
                                        onToggleBookmark: () =>
                                            _toggleBookmark(entry.id),
                                        onAnswerChecked: (correct) =>
                                            _setAnswer(entry.id, correct),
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

  Widget _searchField() => TextField(
        key: const ValueKey('english-list-search'),
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'অনুশীলন বা বাক্য দিয়ে খুঁজুন...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  key: const ValueKey('english-list-clear-search'),
                  tooltip: 'খোঁজা মুছুন',
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                  icon: const Icon(Icons.close),
                ),
        ),
      );

  Widget _modeSelector() => SegmentedButton<_EnglishMode>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(
            value: _EnglishMode.read,
            icon: Icon(Icons.menu_book_outlined),
            label: Text('Read mode'),
          ),
          ButtonSegment(
            value: _EnglishMode.practice,
            icon: Icon(Icons.edit_note_outlined),
            label: Text('Practice mode'),
          ),
        ],
        selected: {_mode},
        onSelectionChanged: (value) => setState(() {
          _mode = value.first;
          _checkedAnswers.clear();
        }),
        style: const ButtonStyle(
          visualDensity: VisualDensity.compact,
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 10),
          ),
        ),
      );

  bool _isExpanded(_EnglishEntry entry, int index) =>
      _expandedIds.contains(entry.id) || (!_hasChangedExpansion && index == 0);

  void _toggleExpansion(_EnglishEntry entry, int index) {
    final wasExpanded = _isExpanded(entry, index);
    setState(() {
      _hasChangedExpansion = true;
      if (wasExpanded) {
        _expandedIds.remove(entry.id);
      } else {
        _expandedIds.add(entry.id);
      }
    });
  }

  void _toggleAll(List<_EnglishEntry> entries) {
    setState(() {
      final allExpanded = entries.asMap().entries.every(
            (item) => _isExpanded(item.value, item.key),
          );
      _hasChangedExpansion = true;
      if (allExpanded) {
        _expandedIds.removeAll(entries.map((entry) => entry.id));
      } else {
        _expandedIds.addAll(entries.map((entry) => entry.id));
      }
    });
  }

  void _setAnswer(String id, bool? correct) => setState(() {
        if (correct == null) {
          _checkedAnswers.remove(id);
        } else {
          _checkedAnswers[id] = correct;
        }
      });

  Future<void> _loadBookmarks() async {
    try {
      final ids = await BookmarkService(apiClient).list('learning_content');
      if (!mounted) return;
      setState(() {
        _bookmarkedIds
          ..clear()
          ..addAll(ids);
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('বুকমার্ক লোড হয়নি: $error')),
        );
      }
    }
  }

  Future<void> _toggleBookmark(String id) async {
    if (!_pendingBookmarkIds.add(id)) return;
    final wasBookmarked = _bookmarkedIds.contains(id);
    setState(() {
      if (wasBookmarked) {
        _bookmarkedIds.remove(id);
      } else {
        _bookmarkedIds.add(id);
      }
    });
    try {
      await BookmarkService(apiClient)
          .set('learning_content', id, !wasBookmarked);
    } catch (error) {
      if (mounted) {
        setState(() {
          if (wasBookmarked) {
            _bookmarkedIds.add(id);
          } else {
            _bookmarkedIds.remove(id);
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('বুকমার্ক সংরক্ষণ হয়নি: $error')),
        );
      }
    } finally {
      _pendingBookmarkIds.remove(id);
    }
  }
}

class _EnglishHeader extends StatelessWidget {
  const _EnglishHeader({
    required this.title,
    required this.exerciseCount,
    required this.topicCount,
    required this.mode,
    required this.correctCount,
    required this.bookmarkCount,
  });

  final String title;
  final int exerciseCount;
  final int topicCount;
  final _EnglishMode mode;
  final int correctCount;
  final int bookmarkCount;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(17),
          border:
              Border.all(color: AppConstants.primary.withValues(alpha: .08)),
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
          spacing: 12,
          runSpacing: 12,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFF118F7D),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x26118F7D),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.assignment_turned_in_outlined,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppConstants.primary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$exerciseCountটি অনুশীলন · $topicCountটি টপিক',
                        style: const TextStyle(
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
              spacing: 7,
              runSpacing: 7,
              children: [
                _HeaderPill(
                  icon: Icons.format_list_bulleted,
                  label: '$exerciseCountটি অনুশীলন',
                ),
                _HeaderPill(
                  icon: Icons.bookmark_outline,
                  label: '$bookmarkCountটি বুকমার্ক',
                ),
                if (mode == _EnglishMode.practice)
                  _HeaderPill(
                    icon: Icons.check_circle_outline,
                    label: '$correctCount/$exerciseCount সঠিক',
                    color: const Color(0xFF24734C),
                  ),
              ],
            ),
          ],
        ),
      );
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({
    required this.icon,
    required this.label,
    this.color = AppConstants.primary,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: const Color(0xFFE5EBE8)),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}

class _TopicPill extends StatelessWidget {
  const _TopicPill({
    super.key,
    required this.label,
    required this.selected,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0xFF118F7D) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: selected
                    ? const Color(0xFF118F7D)
                    : const Color(0xFFE2E8E5),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: selected ? Colors.white : AppConstants.mutedText,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.white : AppConstants.mutedText,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

IconData _topicIcon(String topic) {
  final normalized = topic.toLowerCase();
  if (normalized.contains('speech')) return Icons.sell_outlined;
  if (normalized.contains('voice')) return Icons.sync_alt_rounded;
  if (normalized.contains('verb')) return Icons.bolt_outlined;
  if (normalized.contains('adverb')) return Icons.adjust_rounded;
  if (normalized.contains('preposition')) return Icons.place_outlined;
  if (normalized.contains('article')) return Icons.description_outlined;
  if (normalized.contains('tense')) return Icons.schedule_outlined;
  if (normalized.contains('degree')) return Icons.bar_chart_rounded;
  if (normalized.contains('phrase')) return Icons.chat_bubble_outline;
  return Icons.label_outline_rounded;
}

Color _topicColor(String topic) {
  final normalized = topic.toLowerCase();
  if (normalized.contains('speech')) return const Color(0xFF7152A3);
  if (normalized.contains('voice')) return const Color(0xFF3977A5);
  if (normalized.contains('verb')) return const Color(0xFF35865E);
  if (normalized.contains('adverb')) return const Color(0xFFB17620);
  if (normalized.contains('preposition')) return const Color(0xFF517A84);
  if (normalized.contains('article')) return const Color(0xFF3977A5);
  if (normalized.contains('tense')) return const Color(0xFF687477);
  if (normalized.contains('degree')) return const Color(0xFF287B70);
  if (normalized.contains('phrase')) return const Color(0xFFB17620);
  return AppConstants.primary;
}

class _EnglishEmptyState extends StatelessWidget {
  const _EnglishEmptyState();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 42,
              color: AppConstants.primary.withValues(alpha: .42),
            ),
            const SizedBox(height: 10),
            const Text(
              'কোনো অনুশীলন পাওয়া যায়নি',
              style: TextStyle(
                color: AppConstants.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'অন্য শব্দ বা topic দিয়ে খুঁজে দেখুন।',
              style: TextStyle(color: AppConstants.mutedText),
            ),
          ],
        ),
      );
}

class _EnglishEntry {
  const _EnglishEntry({
    required this.id,
    required this.topic,
    required this.title,
    required this.prompt,
    required this.answer,
    required this.explanation,
  });

  final String id;
  final String topic;
  final String title;
  final String prompt;
  final String answer;
  final String explanation;

  factory _EnglishEntry.fromContent(LearningContent item) => _EnglishEntry(
        id: item.id,
        topic: item.topic,
        title: item.title,
        prompt: item.content,
        answer: item.summary,
        explanation: item.metadata['explanation']?.toString() ?? '',
      );
}

class _EnglishEntryCard extends StatefulWidget {
  const _EnglishEntryCard({
    required this.number,
    required this.entry,
    required this.mode,
    required this.isExpanded,
    required this.isBookmarked,
    required this.checkedAnswer,
    required this.onToggleExpansion,
    required this.onToggleBookmark,
    required this.onAnswerChecked,
    super.key,
  });

  final int number;
  final _EnglishEntry entry;
  final _EnglishMode mode;
  final bool isExpanded;
  final bool isBookmarked;
  final bool? checkedAnswer;
  final VoidCallback onToggleExpansion;
  final VoidCallback onToggleBookmark;
  final ValueChanged<bool?> onAnswerChecked;

  @override
  State<_EnglishEntryCard> createState() => _EnglishEntryCardState();
}

class _EnglishEntryCardState extends State<_EnglishEntryCard> {
  final _answerController = TextEditingController();
  bool _showAnswer = false;

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  void _checkAnswer() {
    final correct = _answerController.text.trim().toLowerCase() ==
        widget.entry.answer.trim().toLowerCase();
    widget.onAnswerChecked(correct);
  }

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: widget.isExpanded
                ? const Color(0xFF118F7D)
                : const Color(0xFFE5EBE8),
            width: widget.isExpanded ? 1 : .7,
          ),
        ),
        child: Column(
          children: [
            InkWell(
              onTap: widget.onToggleExpansion,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                child: Row(
                  children: [
                    _ExerciseMark(
                      number: widget.number,
                      topic: widget.entry.topic,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 7,
                            runSpacing: 4,
                            children: [
                              Text(
                                widget.entry.title,
                                style: const TextStyle(
                                  color: AppConstants.primary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (widget.checkedAnswer != null)
                                _AnswerStatus(correct: widget.checkedAnswer!),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 7,
                            runSpacing: 3,
                            children: [
                              _TopicBadge(topic: widget.entry.topic),
                              Text(
                                widget.entry.prompt,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppConstants.mutedText,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      key: ValueKey('english-bookmark-${widget.entry.id}'),
                      tooltip: widget.isBookmarked
                          ? 'বুকমার্ক সরান'
                          : 'বুকমার্ক করুন',
                      visualDensity: VisualDensity.compact,
                      onPressed: widget.onToggleBookmark,
                      icon: Icon(
                        widget.isBookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: widget.isBookmarked
                            ? const Color(0xFF118F7D)
                            : AppConstants.mutedText,
                        size: 19,
                      ),
                    ),
                    Icon(
                      widget.isExpanded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: const Color(0xFF118F7D),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.isExpanded) ...[
              const Divider(height: 1, indent: 14, endIndent: 14),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PromptPanel(prompt: widget.entry.prompt),
                    const SizedBox(height: 9),
                    if (widget.mode == _EnglishMode.read)
                      _ReadAnswer(entry: widget.entry)
                    else ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextField(
                              key:
                                  ValueKey('english-answer-${widget.entry.id}'),
                              controller: _answerController,
                              onChanged: (_) => widget.onAnswerChecked(null),
                              onSubmitted: (_) => _checkAnswer(),
                              decoration: const InputDecoration(
                                hintText: 'এখানে উত্তর লিখুন...',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: _checkAnswer,
                            icon: const Icon(Icons.check_rounded, size: 17),
                            label: const Text('Check'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 13),
                              backgroundColor: const Color(0xFF118F7D),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      if (widget.checkedAnswer != null) ...[
                        const SizedBox(height: 9),
                        _AnswerStatus(
                          correct: widget.checkedAnswer!,
                          expanded: true,
                        ),
                      ],
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => setState(
                            () => _showAnswer = !_showAnswer,
                          ),
                          icon: Icon(
                            _showAnswer
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 16,
                          ),
                          label: Text(
                            _showAnswer ? 'উত্তর লুকান' : 'উত্তর দেখুন',
                          ),
                        ),
                      ),
                      if (_showAnswer) _ReadAnswer(entry: widget.entry),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      );
}

class _ExerciseMark extends StatelessWidget {
  const _ExerciseMark({required this.number, required this.topic});

  final int number;
  final String topic;

  @override
  Widget build(BuildContext context) {
    final color = _topicColor(topic);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(_topicIcon(topic), color: color, size: 20),
        ),
        Positioned(
          top: -4,
          left: -4,
          child: Container(
            width: 16,
            height: 16,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFF118F7D),
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 8,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TopicBadge extends StatelessWidget {
  const _TopicBadge({required this.topic});

  final String topic;

  @override
  Widget build(BuildContext context) {
    final color = _topicColor(topic);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        topic,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PromptPanel extends StatelessWidget {
  const _PromptPanel({required this.prompt});

  final String prompt;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F5F2),
          border: Border.all(color: const Color(0xFFE6ECE8)),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          prompt,
          style: const TextStyle(
            color: AppConstants.primary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}

class _ReadAnswer extends StatelessWidget {
  const _ReadAnswer({required this.entry});

  final _EnglishEntry entry;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE7F4EB),
              borderRadius: BorderRadius.circular(10),
              border: const Border(
                left: BorderSide(color: Color(0xFF35865E), width: 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.check_rounded,
                        size: 15, color: Color(0xFF35865E)),
                    SizedBox(width: 5),
                    Text(
                      'উত্তর · Answer',
                      style: TextStyle(
                        color: Color(0xFF35865E),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  entry.answer,
                  style: const TextStyle(
                    color: AppConstants.primary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (entry.explanation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F5F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lightbulb_outline,
                      size: 17, color: AppConstants.golden),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      entry.explanation,
                      style: const TextStyle(
                        color: AppConstants.mutedText,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
}

class _AnswerStatus extends StatelessWidget {
  const _AnswerStatus({required this.correct, this.expanded = false});

  final bool correct;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final color = correct ? const Color(0xFF35865E) : AppConstants.accent;
    if (!expanded) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          correct ? '✓ সঠিক' : '• আবার চেষ্টা',
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    return Row(
      children: [
        Icon(
          correct ? Icons.check_circle_outline : Icons.error_outline,
          size: 17,
          color: color,
        ),
        const SizedBox(width: 6),
        Text(
          correct ? 'সঠিক উত্তর' : 'আবার চেষ্টা করুন',
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
