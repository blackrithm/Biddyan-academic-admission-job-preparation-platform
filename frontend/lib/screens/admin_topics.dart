import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/topic_tree_picker.dart';

final topicsProvider = FutureProvider<List<TopicNode>>((ref) async {
  return TopicService(apiClient).getTree();
});

final topicsNotifierProvider = StateNotifierProvider<TopicsNotifier,
  TopicsState>((ref) => TopicsNotifier());

class TopicsState {
  const TopicsState({this.errorMessage});

  final String? errorMessage;
}

class TopicsNotifier extends StateNotifier<TopicsState> {
  TopicsNotifier() : super(const TopicsState());

  Future<void> createTopic(String name, String? parentId, String questionType) async {
    await TopicService(apiClient).create({
      'name': name,
      if (parentId != null) 'parent_id': parentId,
      'question_type': questionType,
    });
  }

  Future<void> deleteTopic(String id) async {
    await TopicService(apiClient).delete(id);
  }

  Future<void> updateTopicType({
    required String id,
    required String name,
    required String? parentId,
    required String questionType,
    required bool applyToMcqDescendants,
  }) async {
    await TopicService(apiClient).update(id, {
      'name': name,
      'parent_id': parentId,
      'question_type': questionType,
      'apply_to_mcq_descendants': applyToMcqDescendants,
    });
  }

  Future<void> reorderTopics(String? parentId, List<String> topicIds) async {
    await TopicService(apiClient).reorder(
      parentId: parentId,
      topicIds: topicIds,
    );
  }

  Future<void> moveTopic(String id, String? parentId) async {
    await TopicService(apiClient).move(id, parentId);
  }

  Future<Map<String, dynamic>> copyTopic({
    required String sourceTopicId,
    required String? targetParentId,
    required bool copyContent,
  }) {
    return TopicService(apiClient).copyTopic(
      sourceTopicId: sourceTopicId,
      targetParentId: targetParentId,
      copyContent: copyContent,
    );
  }
}

class _TopicRow {
  const _TopicRow({required this.node, required this.depth});

  final TopicNode node;
  final int depth;
}

/// Hierarchical topic/sub-topic management panel.
class TopicsPanel extends ConsumerStatefulWidget {
  const TopicsPanel({super.key, required this.topics, required this.notifier});

  final List<TopicNode> topics;
  final TopicsNotifier notifier;

  @override
  ConsumerState<TopicsPanel> createState() => _TopicsPanelState();
}

class _TopicsPanelState extends ConsumerState<TopicsPanel> {
  final nameCtrl = TextEditingController();
  String? parentId;
  String questionType = 'mcq';
  String? error;

  @override
  void dispose() {
    nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final flatTopics = <_TopicRow>[];
    void walk(List<TopicNode> nodes, int depth) {
      for (final node in nodes) {
        flatTopics.add(_TopicRow(node: node, depth: depth));
        walk(node.children, depth + 1);
      }
    }

    walk(widget.topics, 0);
    final selectedParent =
        flatTopics.where((row) => row.node.id == parentId).firstOrNull;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'নতুন বিষয়/সাব-টপিক তৈরি করুন',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'বিষয়ের নাম',
                        hintText: 'যেমন: বাংলা সাহিত্য',
                      ),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () async {
                        final selected = await showTopicTreePickerDialog(
                          context: context,
                          topics: widget.topics,
                          selectedTopicId:
                              parentId ?? TopicTreePickerDialog.rootTopicValue,
                          initialTypeFilter: 'all',
                          includeRoot: true,
                        );
                        if (selected == null || !mounted) return;
                        final selectedId =
                            selected == TopicTreePickerDialog.rootTopicValue
                                ? null
                                : selected;
                        setState(() {
                          parentId = selectedId;
                          final selectedParent = flatTopics
                              .where((row) => row.node.id == selectedId)
                              .firstOrNull;
                          questionType =
                              selectedParent?.node.questionType ?? 'mcq';
                        });
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'প্যারেন্ট (ঐচ্ছিক — সাব-টপিকের জন্য)',
                          suffixIcon: Icon(Icons.search),
                        ),
                        child: Text(
                          selectedParent?.node.name ?? '— মূল বিষয় (Root) —',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      key: const ValueKey('topic-question-type'),
                      value: questionType,
                      decoration:
                          const InputDecoration(labelText: 'প্রশ্নের ধরন'),
                      items: const [
                        DropdownMenuItem(value: 'mcq', child: Text('MCQ')),
                        DropdownMenuItem(
                            value: 'written', child: Text('Written')),
                        DropdownMenuItem(value: 'video', child: Text('Video')),
                      ],
                      onChanged: (value) =>
                          setState(() => questionType = value ?? 'mcq'),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        error!,
                        style: const TextStyle(color: Color(0xFFB91C1C)),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _create,
                      icon: const Icon(Icons.add),
                      label: const Text('সংরক্ষণ করুন'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _ExistingTopics(
              flatTopics: flatTopics,
              onDelete: _delete,
              onUpdateTopicType: _updateTopicType,
              onReorder: _reorder,
              onMove: _move,
              onCopy: _copy,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _create() async {
    final name = nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => error = 'বিষয়ের নাম লিখুন');
      return;
    }
    try {
      await widget.notifier.createTopic(name, parentId, questionType);
      nameCtrl.clear();
      setState(() => error = null);
      ref.invalidate(topicsProvider);
    } catch (e) {
      setState(() => error = e.toString());
    }
  }

  Future<void> _delete(String id) async {
    try {
      await widget.notifier.deleteTopic(id);
      ref.invalidate(topicsProvider);
    } catch (e) {
      setState(() => error = e.toString());
    }
  }

  Future<void> _updateTopicType({
    required String id,
    required String name,
    required String? parentId,
    required String questionType,
    required bool applyToMcqDescendants,
  }) async {
    try {
      await widget.notifier.updateTopicType(
        id: id,
        name: name,
        parentId: parentId,
        questionType: questionType,
        applyToMcqDescendants: applyToMcqDescendants,
      );
      ref.invalidate(topicsProvider);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> _reorder(String? parentId, List<String> topicIds) async {
    try {
      await widget.notifier.reorderTopics(parentId, topicIds);
      ref.invalidate(topicsProvider);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> _move(String id, String? parentId) async {
    try {
      await widget.notifier.moveTopic(id, parentId);
      ref.invalidate(topicsProvider);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<Map<String, dynamic>> _copy({
    required String sourceTopicId,
    required String? targetParentId,
    required bool copyContent,
  }) async {
    try {
      final result = await widget.notifier.copyTopic(
        sourceTopicId: sourceTopicId,
        targetParentId: targetParentId,
        copyContent: copyContent,
      );
      ref.invalidate(topicsProvider);
      return result;
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
      rethrow;
    }
  }
}

class _ExistingTopics extends StatefulWidget {
  const _ExistingTopics({
    required this.flatTopics,
    required this.onDelete,
    required this.onUpdateTopicType,
    required this.onReorder,
    required this.onMove,
    required this.onCopy,
  });

  final List<_TopicRow> flatTopics;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function({
    required String id,
    required String name,
    required String? parentId,
    required String questionType,
    required bool applyToMcqDescendants,
  }) onUpdateTopicType;
  final Future<void> Function(String? parentId, List<String> topicIds)
      onReorder;
  final Future<void> Function(String id, String? parentId) onMove;
  final Future<Map<String, dynamic>> Function({
    required String sourceTopicId,
    required String? targetParentId,
    required bool copyContent,
  }) onCopy;

  @override
  State<_ExistingTopics> createState() => _ExistingTopicsState();
}

class _ExistingTopicsState extends State<_ExistingTopics> {
  final _expandedIds = <String>{};

  @override
  Widget build(BuildContext context) {
    final visibleTopics = <_TopicRow>[];

    void addVisible(TopicNode node, int depth) {
      visibleTopics.add(_TopicRow(node: node, depth: depth));
      if (_expandedIds.contains(node.id)) {
        for (final child in node.children) {
          addVisible(child, depth + 1);
        }
      }
    }

    for (final row in widget.flatTopics.where((row) => row.depth == 0)) {
      addVisible(row.node, 0);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'বিদ্যমান বিষয়সমূহ',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            _rootDropZone(),
            if (widget.flatTopics.isEmpty)
              Padding(
                padding: const EdgeInsets.all(8),
                child: const Text(
                  'এখনো কোনো বিষয় যোগ করা হয়নি',
                  style: TextStyle(color: AppConstants.mutedText),
                ),
              )
            else
              for (final row in visibleTopics)
                _buildTopicRow(row),
          ],
        ),
      ),
    );
  }

  Widget _buildTopicRow(_TopicRow row) => DragTarget<_TopicRow>(
        onWillAcceptWithDetails: (details) =>
            details.data.node.id != row.node.id &&
            !_containsTopic(details.data.node, row.node.id),
        onAcceptWithDetails: (details) {
          if (details.data.node.parentId == row.node.parentId) {
            _reorderSiblings(details.data, row);
          } else {
            setState(() => _expandedIds.add(row.node.id));
            widget.onMove(details.data.node.id, row.node.id);
          }
        },
        builder: (context, candidateData, rejectedData) {
          final tile = ListTile(
            contentPadding: EdgeInsets.only(left: row.depth * 24.0, right: 0),
            leading: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.drag_indicator, color: AppConstants.mutedText, size: 20),
                const SizedBox(width: 4),
                Icon(
                    row.depth == 0 ? Icons.folder : Icons.subdirectory_arrow_right,
                  color: AppConstants.primary,
                ),
              ],
            ),
            title: Text(row.node.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(switch (row.node.questionType) {
              'written' => 'Written',
              'video' => 'Video',
              _ => 'MCQ',
            }),
            onTap: row.node.children.isEmpty
                ? null
                : () => setState(() {
                      if (!_expandedIds.add(row.node.id)) {
                        _expandedIds.remove(row.node.id);
                      }
                    }),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (row.node.children.isNotEmpty)
                  Icon(
                    _expandedIds.contains(row.node.id)
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: AppConstants.primary,
                  ),
                IconButton(
                  tooltip: 'টপিক ও সাবটপিক ডুপ্লিকেট করুন',
                  icon: const Icon(Icons.copy_all_outlined, color: AppConstants.primary),
                  onPressed: () => _copyTopic(row),
                ),
                IconButton(
                  tooltip: 'নাম পরিবর্তন করুন',
                    icon: const Icon(Icons.edit_outlined, color: AppConstants.primary),
                  onPressed: () => _editTopic(row),
                ),
                IconButton(
                  tooltip: 'মুছে ফেলুন',
                    icon: const Icon(Icons.delete_outline, color: Color(0xFFC62828)),
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('নিশ্চিত করুন'),
                        content: Text(
                          '"${row.node.name}", এর সব সাব-টপিক এবং যুক্ত MCQ মুছে ফেলা হবে।',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, false),
                            child: const Text('বাতিল'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: const Text('মুছে ফেলুন'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) await widget.onDelete(row.node.id);
                  },
                ),
              ],
            ),
          );

          return Draggable<_TopicRow>(
            data: row,
            affinity: Axis.vertical,
            axis: Axis.vertical,
            feedback: Material(
              color: Colors.transparent,
              child: SizedBox(
                width: 320,
                child: Card(
                  child: ListTile(
                    leading: const Icon(Icons.drag_indicator),
                    title: Text(row.node.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.35, child: tile),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: candidateData.isNotEmpty ? AppConstants.background : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: tile,
            ),
          );
        },
      );

  Widget _rootDropZone() => DragTarget<_TopicRow>(
        onWillAcceptWithDetails: (details) => details.data.node.parentId != null,
        onAcceptWithDetails: (details) => widget.onMove(details.data.node.id, null),
        builder: (context, candidateData, rejectedData) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: candidateData.isNotEmpty ? AppConstants.background : Colors.transparent,
            border: Border.all(color: AppConstants.primary.withValues(alpha: .18)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Row(
            children: [
              Icon(Icons.north, size: 18, color: AppConstants.primary),
              SizedBox(width: 8),
              Text('এখানে drop করলে মূল বিষয় হবে'),
            ],
          ),
        ),
      );

  bool _containsTopic(TopicNode root, String targetId) {
    if (root.id == targetId) return true;
    return root.children.any((child) => _containsTopic(child, targetId));
  }

  Future<void> _copyTopic(_TopicRow source) async {
    final excludedIds = <String>{};
    void collectIds(TopicNode node) {
      excludedIds.add(node.id);
      for (final child in node.children) {
        collectIds(child);
      }
    }

    collectIds(source.node);
    final destinations = widget.flatTopics
        .where((row) => !excludedIds.contains(row.node.id))
        .toList();
    var targetValue = source.node.parentId ?? '__root__';
    var includeContent = true;
    final selection = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('"${source.node.name}" ডুপ্লিকেট করুন'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('এই topic এবং এর সব nested subtopic কপি হবে।'),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: targetValue,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'কোথায় রাখবেন?'),
                    items: [
                      const DropdownMenuItem(
                        value: '__root__',
                        child: Text('মূল বিষয় (Root)'),
                      ),
                      for (final destination in destinations)
                        DropdownMenuItem(
                          value: destination.node.id,
                          child: Text(
                            '${'  ' * destination.depth}${destination.node.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setDialogState(
                      () => targetValue = value ?? '__root__',
                    ),
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: includeContent,
                    title: const Text('প্রশ্ন ও কনটেন্ট-সহ ডুপ্লিকেট করুন'),
                    subtitle: const Text('MCQ, Written, Video এবং বই/নোট কপি হবে'),
                    onChanged: (value) => setDialogState(
                      () => includeContent = value ?? false,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('বাতিল'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, {
                'targetParentId': targetValue == '__root__' ? null : targetValue,
                'copyContent': includeContent,
              }),
              icon: const Icon(Icons.copy_all_outlined),
              label: const Text('ডুপ্লিকেট করুন'),
            ),
          ],
        ),
      ),
    );
    if (selection == null) return;
    try {
      final result = await widget.onCopy(
        sourceTopicId: source.node.id,
        targetParentId: selection['targetParentId'] as String?,
        copyContent: selection['copyContent'] as bool,
      );
      if (!mounted) return;
      final copiedQuestions = result['copiedQuestions'] as int? ?? 0;
      final copiedWritten = result['copiedWrittenQuestions'] as int? ?? 0;
      final copiedVideos = result['copiedVideos'] as int? ?? 0;
      final copiedDocuments = result['copiedDocuments'] as int? ?? 0;
      final copiedContentCount =
          copiedQuestions + copiedWritten + copiedVideos + copiedDocuments;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${result['copiedTopics']}টি topic/subtopic ডুপ্লিকেট হয়েছে'
            '${includeContent ? ' এবং $copiedContentCountটি content কপি হয়েছে' : ''}',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Subtopic copy করা যায়নি: $error')),
        );
      }
    }
  }

  Future<void> _editTopic(_TopicRow row) async {
    var name = row.node.name;
    var questionType = row.node.questionType;
    var applyToMcqDescendants = false;
    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('বিষয় সম্পাদনা'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'বিষয়ের নাম'),
                onChanged: (value) => name = value,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: questionType,
                decoration: const InputDecoration(labelText: 'প্রশ্নের ধরন'),
                items: const [
                  DropdownMenuItem(value: 'mcq', child: Text('MCQ')),
                  DropdownMenuItem(value: 'written', child: Text('Written')),
                  DropdownMenuItem(value: 'video', child: Text('Video')),
                ],
                onChanged: (value) => setDialogState(
                  () => questionType = value ?? questionType,
                ),
              ),
              if (row.node.children.isNotEmpty)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: applyToMcqDescendants,
                  title: const Text('Nested topic-এর MCQ-তেও প্রয়োগ করুন'),
                  onChanged: (value) => setDialogState(
                    () => applyToMcqDescendants = value ?? false,
                  ),
                ),
              const SizedBox(height: 8),
              const Text(
                'এতে topic-এর ধরন বদলাবে; সংরক্ষিত MCQ প্রশ্ন নিজে থেকে Written বা Video content-এ রূপান্তর হবে না।',
                style: TextStyle(fontSize: 12, color: AppConstants.mutedText),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('বাতিল'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, {
                'name': name.trim(),
                'questionType': questionType,
                'applyToMcqDescendants': applyToMcqDescendants,
              }),
              child: const Text('সংরক্ষণ'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    final updatedName = result['name'] as String;
    final updatedQuestionType = result['questionType'] as String;
    final applyToDescendants = result['applyToMcqDescendants'] as bool;
    if (updatedName.isEmpty) return;
    if (updatedName == row.node.name &&
        updatedQuestionType == row.node.questionType &&
        !applyToDescendants) {
      return;
    }
    await widget.onUpdateTopicType(
      id: row.node.id,
      name: updatedName,
      parentId: row.node.parentId,
      questionType: updatedQuestionType,
      applyToMcqDescendants: applyToDescendants,
    );
  }

  Future<void> _reorderSiblings(_TopicRow source, _TopicRow target) async {
    if (source.node.parentId != target.node.parentId) return;
    final topicIds = widget.flatTopics
        .where((row) => row.node.parentId == source.node.parentId)
        .map((row) => row.node.id)
        .toList();
    final sourceIndex = topicIds.indexOf(source.node.id);
    final targetIndex = topicIds.indexOf(target.node.id);
    if (sourceIndex < 0 || targetIndex < 0) return;
    final sourceId = topicIds[sourceIndex];
    topicIds[sourceIndex] = topicIds[targetIndex];
    topicIds[targetIndex] = sourceId;
    await widget.onReorder(source.node.parentId, topicIds);
  }
}
