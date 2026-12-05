import 'package:flutter/material.dart';

import '../models/models.dart';

Future<String?> showTopicTreePickerDialog({
  required BuildContext context,
  required List<TopicNode> topics,
  String? selectedTopicId,
  String initialTypeFilter = 'all',
  bool includeRoot = false,
  Set<String>? selectableQuestionTypes,
}) =>
    showDialog<String>(
      context: context,
      builder: (context) => TopicTreePickerDialog(
        topics: topics,
        selectedTopicId: selectedTopicId,
        initialTypeFilter: initialTypeFilter,
        includeRoot: includeRoot,
        selectableQuestionTypes: selectableQuestionTypes,
      ),
    );

class TopicTreePickerDialog extends StatefulWidget {
  const TopicTreePickerDialog({
    super.key,
    required this.topics,
    required this.selectedTopicId,
    required this.initialTypeFilter,
    this.includeRoot = false,
    this.selectableQuestionTypes,
  });

  static const rootTopicValue = '__root_topic__';

  final List<TopicNode> topics;
  final String? selectedTopicId;
  final String initialTypeFilter;
  final bool includeRoot;
  final Set<String>? selectableQuestionTypes;

  @override
  State<TopicTreePickerDialog> createState() => _TopicTreePickerDialogState();
}

class _TopicTreePickerDialogState extends State<TopicTreePickerDialog> {
  final _search = TextEditingController();
  final _expandedTopicIds = <String>{};
  final _collapsedTopicIds = <String>{};
  late String _typeFilter;

  @override
  void initState() {
    super.initState();
    _typeFilter = widget.initialTypeFilter;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<({TopicNode topic, int depth, String path})> _allTopicEntries() {
    final entries = <({TopicNode topic, int depth, String path})>[];
    final seen = <String>{};

    void visit(List<TopicNode> topics, int depth, String parentPath) {
      for (final topic in topics) {
        if (!seen.add(topic.id)) continue;
        final path =
            parentPath.isEmpty ? topic.name : '$parentPath / ${topic.name}';
        entries.add((topic: topic, depth: depth, path: path));
        visit(topic.children, depth + 1, path);
      }
    }

    visit(widget.topics, 0, '');
    return entries;
  }

  bool _matchesFilter(TopicNode topic, String path, String query) {
    final matchesType =
        _typeFilter == 'all' || topic.questionType == _typeFilter;
    return matchesType && (query.isEmpty || path.toLowerCase().contains(query));
  }

  bool _isSelectable(TopicNode topic) =>
      widget.selectableQuestionTypes == null ||
      widget.selectableQuestionTypes!.contains(topic.questionType);

  bool _hasMatchingDescendant(
      TopicNode topic, String parentPath, String query) {
    for (final child in topic.children) {
      final childPath = '$parentPath / ${child.name}';
      if (_matchesFilter(child, childPath, query) ||
          _hasMatchingDescendant(child, childPath, query)) {
        return true;
      }
    }
    return false;
  }

  List<({TopicNode topic, int depth, String path})> _visibleTopicEntries(
    String query,
  ) {
    final entries = <({TopicNode topic, int depth, String path})>[];
    final seen = <String>{};
    final filtersActive = query.isNotEmpty || _typeFilter != 'all';

    void visit(List<TopicNode> topics, int depth, String parentPath) {
      for (final topic in topics) {
        if (!seen.add(topic.id)) continue;
        final path =
            parentPath.isEmpty ? topic.name : '$parentPath / ${topic.name}';
        final matches = _matchesFilter(topic, path, query);
        final hasMatchingChildren = _hasMatchingDescendant(topic, path, query);
        if (filtersActive && !matches && !hasMatchingChildren) continue;

        entries.add((topic: topic, depth: depth, path: path));
        final autoExpanded =
            (query.isNotEmpty || _typeFilter == 'video') && hasMatchingChildren;
        final expanded = _expandedTopicIds.contains(topic.id) ||
            (autoExpanded && !_collapsedTopicIds.contains(topic.id));
        if (expanded) visit(topic.children, depth + 1, path);
      }
    }

    visit(widget.topics, 0, '');
    return entries;
  }

  void _toggleExpanded(String topicId, bool expanded) {
    setState(() {
      if (expanded) {
        _expandedTopicIds.remove(topicId);
        _collapsedTopicIds.add(topicId);
      } else {
        _expandedTopicIds.add(topicId);
        _collapsedTopicIds.remove(topicId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final matchingCount = _allTopicEntries()
        .where((entry) => _matchesFilter(entry.topic, entry.path, query))
        .length;
    final entries = _visibleTopicEntries(query);
    final dialogHeight =
        (MediaQuery.sizeOf(context).height - 48).clamp(260.0, 600.0);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SizedBox(
        width: 560,
        height: dialogHeight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'বিষয় / টপিক নির্বাচন',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'বন্ধ করুন',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() => _collapsedTopicIds.clear()),
                decoration: const InputDecoration(
                  hintText: 'বিষয় বা টপিক খুঁজুন',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'all', label: Text('সব')),
                  ButtonSegment(value: 'mcq', label: Text('MCQ')),
                  ButtonSegment(value: 'written', label: Text('Written')),
                  ButtonSegment(value: 'video', label: Text('Video')),
                ],
                selected: {_typeFilter},
                onSelectionChanged: (selection) => setState(() {
                  _typeFilter = selection.first;
                  _collapsedTopicIds.clear();
                }),
              ),
              const SizedBox(height: 10),
              Text(
                '$matchingCountটি topic',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: entries.isEmpty && !widget.includeRoot
                    ? Center(
                        child: Text(
                          'কোনো topic পাওয়া যায়নি',
                          style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant),
                        ),
                      )
                    : ListView.separated(
                        itemCount:
                            entries.length + (widget.includeRoot ? 1 : 0),
                        separatorBuilder: (_, __) => const SizedBox(height: 2),
                        itemBuilder: (context, index) {
                          if (widget.includeRoot && index == 0) {
                            final selected = widget.selectedTopicId ==
                                TopicTreePickerDialog.rootTopicValue;
                            return Material(
                              color: selected
                                  ? theme.colorScheme.secondaryContainer
                                  : theme.colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(8),
                              child: ListTile(
                                dense: true,
                                minTileHeight: 52,
                                leading: Icon(Icons.account_tree_outlined,
                                    color: theme.colorScheme.primary),
                                title: const Text('মূল বিষয় (Root)'),
                                subtitle:
                                    const Text('কোনো parent topic থাকবে না'),
                                trailing: selected
                                    ? Icon(Icons.check_circle,
                                        color: theme.colorScheme.primary)
                                    : null,
                                onTap: () => Navigator.pop(
                                  context,
                                  TopicTreePickerDialog.rootTopicValue,
                                ),
                              ),
                            );
                          }

                          final entry =
                              entries[index - (widget.includeRoot ? 1 : 0)];
                          final selected =
                              entry.topic.id == widget.selectedTopicId;
                          final hasChildren = entry.topic.children.isNotEmpty;
                          final isRoot = entry.depth == 0;
                          final isExpanded = _expandedTopicIds
                                  .contains(entry.topic.id) ||
                              (query.isNotEmpty &&
                                  _hasMatchingDescendant(
                                      entry.topic, entry.path, query) &&
                                  !_collapsedTopicIds.contains(entry.topic.id));
                          return Material(
                            key: ValueKey('topic-picker-${entry.topic.id}'),
                            color: selected
                                ? theme.colorScheme.secondaryContainer
                                : isRoot
                                    ? theme.colorScheme.surfaceContainerLow
                                    : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            child: ListTile(
                              dense: true,
                              minTileHeight: 52,
                              contentPadding: EdgeInsets.only(
                                left: 12 + entry.depth.clamp(0, 4) * 18,
                                right: 12,
                              ),
                              leading: Icon(
                                hasChildren
                                    ? (isExpanded
                                        ? Icons.folder_open_outlined
                                        : Icons.folder_outlined)
                                    : Icons.topic_outlined,
                                size: 20,
                                color: theme.colorScheme.primary,
                              ),
                              title: Text(
                                entry.topic.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: hasChildren
                                  ? Text(
                                      '${entry.topic.children.length}টি সাব-টপিক')
                                  : query.isNotEmpty && entry.depth > 0
                                      ? Text(
                                          entry.path,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        )
                                      : null,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _TopicTypeBadge(
                                    questionType: entry.topic.questionType,
                                  ),
                                  if (hasChildren) ...[
                                    const SizedBox(width: 8),
                                    if (_isSelectable(entry.topic))
                                      IconButton(
                                        tooltip: 'এই topic নির্বাচন করুন',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => Navigator.pop(
                                            context, entry.topic.id),
                                        icon: Icon(
                                          selected
                                              ? Icons.check_circle
                                              : Icons.radio_button_unchecked,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    IconButton(
                                      tooltip: isExpanded
                                          ? 'সাব-টপিক লুকান'
                                          : 'সাব-টপিক দেখান',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => _toggleExpanded(
                                          entry.topic.id, isExpanded),
                                      icon: Icon(isExpanded
                                          ? Icons.expand_less
                                          : Icons.chevron_right),
                                    ),
                                  ] else if (selected) ...[
                                    const SizedBox(width: 8),
                                    Icon(Icons.check_circle,
                                        color: theme.colorScheme.primary),
                                  ] else if (!_isSelectable(entry.topic)) ...[
                                    const SizedBox(width: 8),
                                    const Icon(Icons.lock_outline, size: 18),
                                  ],
                                ],
                              ),
                              onTap: hasChildren
                                  ? () => _toggleExpanded(
                                      entry.topic.id, isExpanded)
                                  : _isSelectable(entry.topic)
                                      ? () =>
                                          Navigator.pop(context, entry.topic.id)
                                      : null,
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicTypeBadge extends StatelessWidget {
  const _TopicTypeBadge({required this.questionType});

  final String questionType;

  @override
  Widget build(BuildContext context) {
    final color = switch (questionType) {
      'written' => Theme.of(context).colorScheme.tertiary,
      'video' => Theme.of(context).colorScheme.secondary,
      _ => Theme.of(context).colorScheme.primary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        switch (questionType) {
          'written' => 'Written',
          'video' => 'Video',
          _ => 'MCQ',
        },
        style:
            TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}
