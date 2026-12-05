import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';

class AdminWrittenQuestionsView extends StatefulWidget {
  const AdminWrittenQuestionsView({super.key, required this.topics});

  final List<TopicNode> topics;

  @override
  State<AdminWrittenQuestionsView> createState() =>
      _AdminWrittenQuestionsViewState();
}

class _AdminWrittenQuestionsViewState extends State<AdminWrittenQuestionsView> {
  final _search = TextEditingController();
  late Future<List<WrittenQuestion>> _questions;
  String? _categoryId;
  String? _subcategoryId;
  String? _chapterId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() {
    _questions = WrittenQuestionService(apiClient).list();
  }

  Future<void> _refresh() async {
    final request = WrittenQuestionService(apiClient).list();
    setState(() => _questions = request);
    await request;
  }

  Set<String> _descendants(TopicNode topic) => {
        topic.id,
        for (final child in topic.children) ..._descendants(child),
      };

  TopicNode? _findTopic(String? id) {
    if (id == null) return null;
    for (final topic in _flatten(widget.topics)) {
      if (topic.id == id) return topic;
    }
    return null;
  }

  List<TopicNode> _flatten(List<TopicNode> topics) => [
        for (final topic in topics) topic,
        for (final topic in topics) ..._flatten(topic.children),
      ];

  List<TopicNode> _topicsWithQuestions(
    List<TopicNode> topics,
    List<WrittenQuestion> questions,
  ) =>
      topics.where((topic) {
        final ids = _descendants(topic);
        return questions.any((question) => ids.contains(question.topicId));
      }).toList();

  Map<String, String> _topicPaths() {
    final result = <String, String>{};
    void visit(List<TopicNode> topics, String parent) {
      for (final topic in topics) {
        final path = parent.isEmpty ? topic.name : '$parent / ${topic.name}';
        result[topic.id] = path;
        visit(topic.children, path);
      }
    }

    visit(widget.topics, '');
    return result;
  }

  Widget _topicFilter(
    String label,
    String? value,
    List<TopicNode> options,
    ValueChanged<String?> onChanged, {
    bool enabled = true,
  }) =>
      SizedBox(
        width: 220,
        child: DropdownButtonFormField<String>(
          value: value ?? '',
          isExpanded: true,
          decoration: InputDecoration(labelText: label, isDense: true),
          items: [
            DropdownMenuItem<String>(
              value: '',
              child: Text('সব $label'),
            ),
            for (final option in options)
              DropdownMenuItem<String>(
                value: option.id,
                child: Text(option.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: enabled
              ? (selected) => onChanged(
                  selected == null || selected.isEmpty ? null : selected)
              : null,
        ),
      );

  String _formatMarks(double marks) => marks == marks.roundToDouble()
      ? marks.toInt().toString()
      : marks.toString();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<WrittenQuestion>>(
        future: _questions,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Written প্রশ্ন load হয়নি: ${snapshot.error}'),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => setState(_load),
                    icon: const Icon(Icons.refresh),
                    label: const Text('আবার চেষ্টা করুন'),
                  ),
                ],
              ),
            );
          }

          final allQuestions = snapshot.data ?? const <WrittenQuestion>[];
          final categories = _topicsWithQuestions(widget.topics, allQuestions);
          final subcategories = _topicsWithQuestions(
            _findTopic(_categoryId)?.children ?? const [],
            allQuestions,
          );
          final chapters = _topicsWithQuestions(
            _findTopic(_subcategoryId)?.children ?? const [],
            allQuestions,
          );
          final categoryIds = _categoryId == null
              ? null
              : _descendants(_findTopic(_categoryId)!);
          final subcategoryIds = _subcategoryId == null
              ? null
              : _descendants(_findTopic(_subcategoryId)!);
          final chapterIds =
              _chapterId == null ? null : _descendants(_findTopic(_chapterId)!);
          final query = _search.text.trim().toLowerCase();
          final filtered = allQuestions.where((question) {
            final searchable =
                '${question.questionText} ${question.setTitle} ${question.topicName ?? ''}'
                    .toLowerCase();
            return (categoryIds == null ||
                    categoryIds.contains(question.topicId)) &&
                (subcategoryIds == null ||
                    subcategoryIds.contains(question.topicId)) &&
                (chapterIds == null || chapterIds.contains(question.topicId)) &&
                (query.isEmpty || searchable.contains(query));
          }).toList();
          final paths = _topicPaths();
          final groupedQuestions = <String, List<WrittenQuestion>>{};
          for (final question in filtered) {
            final key = question.setId == null
                ? 'question:${question.id}'
                : 'set:${question.setId}';
            groupedQuestions.putIfAbsent(key, () => []).add(question);
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
              children: [
                Text(
                  '${filtered.length} / ${allQuestions.length}টি Written প্রশ্ন',
                  style: const TextStyle(
                    color: AppConstants.mutedText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _topicFilter('Category', _categoryId, categories, (value) {
                      setState(() {
                        _categoryId = value;
                        _subcategoryId = null;
                        _chapterId = null;
                      });
                    }),
                    _topicFilter(
                      'Subcategory',
                      _subcategoryId,
                      subcategories,
                      (value) => setState(() {
                        _subcategoryId = value;
                        _chapterId = null;
                      }),
                      enabled: _categoryId != null,
                    ),
                    _topicFilter(
                      'Chapter',
                      _chapterId,
                      chapters,
                      (value) => setState(() => _chapterId = value),
                      enabled: _subcategoryId != null,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    labelText: 'প্রশ্ন খুঁজুন',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                if (filtered.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text('কোনো Written প্রশ্ন পাওয়া যায়নি'),
                      ),
                    ),
                  )
                else
                  for (final group in groupedQuestions.values)
                    Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ExpansionTile(
                        leading: CircleAvatar(
                          radius: 17,
                          child: Text('${group.first.itemOrder}'),
                        ),
                        title: Text(
                          group.first.setTitle.isEmpty
                              ? 'প্রশ্ন ${group.first.itemOrder}'
                              : group.first.setTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${paths[group.first.topicId] ?? group.first.topicName ?? ''} · '
                          '${group.first.format == 'cq' ? 'CQ' : 'Written'} · '
                          '${group.length}টি প্রশ্ন · '
                          '${_formatMarks(group.fold<double>(0, (total, question) => total + question.marks))} নম্বর',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        children: [
                          if (group.first.stimulus.isNotEmpty)
                            _questionSection('উদ্দীপক', group.first.stimulus),
                          for (final question in group) ...[
                            _questionSection(
                              'প্রশ্ন ${question.itemOrder}',
                              question.questionText,
                            ),
                            if (question.modelAnswer.isNotEmpty)
                              _questionSection(
                                'নমুনা উত্তর',
                                question.modelAnswer,
                              ),
                          ],
                        ],
                      ),
                    ),
              ],
            ),
          );
        },
      );

  Widget _questionSection(String title, String value) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(value, style: const TextStyle(height: 1.45)),
            ],
          ),
        ),
      );
}
