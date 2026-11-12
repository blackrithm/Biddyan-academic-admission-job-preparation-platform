import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../services/bookmark_service.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/learning_content_widgets.dart';

class GrammarScreen extends StatefulWidget {
  const GrammarScreen({super.key, this.service});

  final LearningContentService? service;

  @override
  State<GrammarScreen> createState() => _GrammarScreenState();
}

class _GrammarScreenState extends State<GrammarScreen> {
  static const _topics = [
    'শব্দার্থ',
    'সমাস',
    'বিভক্তি',
    'সঠিক বানান',
    'বাগধারা',
    'কারক',
    'সন্ধি',
    'এক কথায় প্রকাশ',
    'উপসর্গ',
    'প্রত্যয়',
    'বাক্য শুদ্ধি',
  ];

  final TextEditingController _searchController = TextEditingController();
  final Set<String> _expandedIds = <String>{};
  final Set<String> _bookmarkedIds = <String>{};
  final Set<String> _pendingBookmarkIds = <String>{};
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
    _items = _service.list(kind: 'grammar');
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
              return Center(child: Text('ব্যাকরণ লোড হয়নি: ${snapshot.error}'));
            }

            final allItems = snapshot.data ?? const <LearningContent>[];
            final topics = <String>{
              ..._topics,
              ...allItems.map((item) => item.topic),
            }.toList();
            final query = _query.trim().toLowerCase();
            final visibleItems = allItems.where((item) {
              if (_selectedTopic != null && item.topic != _selectedTopic) {
                return false;
              }
              if (_bookmarksOnly && !_bookmarkedIds.contains(item.id)) {
                return false;
              }
              if (query.isEmpty) return true;
              return [item.title, item.topic, item.summary, item.content]
                  .any((value) => value.toLowerCase().contains(query));
            }).toList();
            final allExpanded = visibleItems.isNotEmpty &&
                visibleItems.asMap().entries.every(
                      (entry) => _isExpanded(entry.value, entry.key),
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
                          _GrammarHeader(
                            itemCount: allItems.length,
                            topicCount: topics.length,
                            bookmarkCount: _bookmarkedIds.length,
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const ValueKey('grammar-search'),
                            controller: _searchController,
                            onChanged: (value) =>
                                setState(() => _query = value),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'নিয়ম, শব্দ বা উদাহরণ দিয়ে খুঁজুন...',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'খোঁজা মুছুন',
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _query = '');
                                      },
                                      icon: const Icon(Icons.close),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 40,
                            child: ListView(
                              key: const ValueKey('grammar-topic-filters'),
                              scrollDirection: Axis.horizontal,
                              children: [
                                _GrammarFilterPill(
                                  key: const ValueKey('grammar-topic-all'),
                                  label: 'সব topic',
                                  selected:
                                      _selectedTopic == null && !_bookmarksOnly,
                                  icon: Icons.check,
                                  onTap: () => setState(() {
                                    _selectedTopic = null;
                                    _bookmarksOnly = false;
                                  }),
                                ),
                                const SizedBox(width: 7),
                                _GrammarFilterPill(
                                  key: const ValueKey(
                                      'grammar-bookmarks-filter'),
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
                                  _GrammarFilterPill(
                                    key: ValueKey('grammar-topic-$topic'),
                                    label: topic,
                                    selected: _selectedTopic == topic,
                                    icon: _grammarTopicIcon(topic),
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
                                  '${visibleItems.length}টি অনুশীলন দেখানো হচ্ছে',
                                  style: const TextStyle(
                                    color: AppConstants.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (visibleItems.isNotEmpty)
                                TextButton.icon(
                                  onPressed: () => _toggleAll(visibleItems),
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
                          const SizedBox(height: 2),
                          Expanded(
                            child: visibleItems.isEmpty
                                ? const _GrammarEmptyState()
                                : ListView.separated(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    itemCount: visibleItems.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: 8),
                                    itemBuilder: (context, index) {
                                      final item = visibleItems[index];
                                      return _GrammarEntry(
                                        key:
                                            ValueKey('grammar-item-${item.id}'),
                                        number: index + 1,
                                        item: item,
                                        isExpanded: _isExpanded(item, index),
                                        isBookmarked:
                                            _bookmarkedIds.contains(item.id),
                                        onToggleExpansion: () =>
                                            _toggleExpansion(item, index),
                                        onToggleBookmark: () =>
                                            _toggleBookmark(item.id),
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

  bool _isExpanded(LearningContent item, int index) =>
      _expandedIds.contains(item.id) || (!_hasChangedExpansion && index == 0);

  void _toggleExpansion(LearningContent item, int index) {
    final wasExpanded = _isExpanded(item, index);
    setState(() {
      _hasChangedExpansion = true;
      if (wasExpanded) {
        _expandedIds.remove(item.id);
      } else {
        _expandedIds.add(item.id);
      }
    });
  }

  void _toggleAll(List<LearningContent> items) {
    setState(() {
      final allExpanded = items.asMap().entries.every(
            (entry) => _isExpanded(entry.value, entry.key),
          );
      _hasChangedExpansion = true;
      if (allExpanded) {
        _expandedIds.removeAll(items.map((item) => item.id));
      } else {
        _expandedIds.addAll(items.map((item) => item.id));
      }
    });
  }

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

class _GrammarHeader extends StatelessWidget {
  const _GrammarHeader({
    required this.itemCount,
    required this.topicCount,
    required this.bookmarkCount,
  });

  final int itemCount;
  final int topicCount;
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
                    Icons.menu_book_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'বাংলা ব্যাকরণ',
                        style: TextStyle(
                          color: AppConstants.primary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'নিয়ম ও উদাহরণ topic অনুযায়ী পড়ুন',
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
              spacing: 7,
              runSpacing: 7,
              children: [
                _GrammarCountPill(
                  icon: Icons.format_list_bulleted,
                  label: '$itemCountটি অনুশীলন · $topicCountটি topic',
                ),
                _GrammarCountPill(
                  icon: Icons.bookmark_outline,
                  label: '$bookmarkCountটি বুকমার্ক',
                ),
              ],
            ),
          ],
        ),
      );
}

class _GrammarCountPill extends StatelessWidget {
  const _GrammarCountPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE5EBE8)),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: AppConstants.primary),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                color: AppConstants.primary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}

class _GrammarFilterPill extends StatelessWidget {
  const _GrammarFilterPill({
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

IconData _grammarTopicIcon(String topic) {
  if (topic.contains('সমাস')) return Icons.account_tree_outlined;
  if (topic.contains('বিভক্তি')) return Icons.schema_outlined;
  if (topic.contains('বানান')) return Icons.spellcheck_rounded;
  if (topic.contains('বাগধারা')) return Icons.chat_bubble_outline;
  if (topic.contains('সন্ধি')) return Icons.link_rounded;
  if (topic.contains('শব্দার্থ')) return Icons.translate_rounded;
  return Icons.label_outline_rounded;
}

class _GrammarEmptyState extends StatelessWidget {
  const _GrammarEmptyState();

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
              'কোনো ব্যাকরণ অনুশীলন পাওয়া যায়নি',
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

class _GrammarEntry extends StatelessWidget {
  const _GrammarEntry({
    super.key,
    required this.number,
    required this.item,
    required this.isExpanded,
    required this.onToggleExpansion,
    required this.isBookmarked,
    required this.onToggleBookmark,
  });

  final int number;
  final LearningContent item;
  final bool isExpanded;
  final VoidCallback onToggleExpansion;
  final bool isBookmarked;
  final VoidCallback onToggleBookmark;

  @override
  Widget build(BuildContext context) {
    final color = item.topic.contains('সমাস')
        ? const Color(0xFF7152A3)
        : const Color(0xFF118F7D);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isExpanded ? const Color(0xFF118F7D) : const Color(0xFFE5EBE8),
          width: isExpanded ? 1 : .7,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggleExpansion,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Stack(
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
                        child: Icon(
                          _grammarTopicIcon(item.topic),
                          color: color,
                          size: 20,
                        ),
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
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            color: AppConstants.primary,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 7,
                          runSpacing: 3,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: .13),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                item.topic,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (item.summary.isNotEmpty)
                              Text(
                                item.summary,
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
                    key: ValueKey('grammar-bookmark-${item.id}'),
                    tooltip: isBookmarked ? 'বুকমার্ক সরান' : 'বুকমার্ক করুন',
                    visualDensity: VisualDensity.compact,
                    onPressed: onToggleBookmark,
                    icon: Icon(
                      isBookmarked
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color: isBookmarked
                          ? const Color(0xFF118F7D)
                          : AppConstants.mutedText,
                      size: 19,
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: const Color(0xFF118F7D),
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1, indent: 14, endIndent: 14),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F5F2),
                      border: Border.all(color: const Color(0xFFE6ECE8)),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      item.content,
                      style: const TextStyle(
                        color: AppConstants.primary,
                        height: 1.6,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (item.imageUrl != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LearningContentImage(
                        imageUrl: item.imageUrl,
                        height: 190,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
