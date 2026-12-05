import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import 'admin_exam_form.dart';
import 'admin_topics.dart';
import 'admin_written_questions_view.dart';

bool matchesAdminExamQuestionType(Map<String, dynamic> exam, String filter) {
  if (filter == 'all') return true;
  final questionType = exam['question_type']?.toString().trim().toLowerCase();
  return (questionType == 'written' ? 'written' : 'mcq') == filter;
}

class AdminExamCatalogScreen extends ConsumerStatefulWidget {
  const AdminExamCatalogScreen({super.key});

  @override
  ConsumerState<AdminExamCatalogScreen> createState() =>
      _AdminExamCatalogScreenState();
}

class _AdminExamCatalogScreenState
    extends ConsumerState<AdminExamCatalogScreen> {
  String _section = 'manage';
  int _catalogRevision = 0;

  @override
  Widget build(BuildContext context) {
    final topicState = ref.watch(topicsProvider);
    final rows = topicState.value ?? const <TopicNode>[];
    return Column(
      children: [
        if (topicState.isLoading) const LinearProgressIndicator(minHeight: 2),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: SizedBox(
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 640;
                return SegmentedButton<String>(
                  showSelectedIcon: false,
                  expandedInsets: EdgeInsets.zero,
                  segments: [
                    ButtonSegment(
                      value: 'manage',
                      icon: const Icon(Icons.list_alt_outlined),
                      label: Text(compact ? 'পরীক্ষা' : 'তৈরি পরীক্ষা'),
                    ),
                    ButtonSegment(
                      value: 'questions',
                      icon: const Icon(Icons.edit_note_outlined),
                      label: Text(compact ? 'Written' : 'Written প্রশ্ন'),
                    ),
                    ButtonSegment(
                      value: 'create',
                      icon: const Icon(Icons.add_circle_outline),
                      label: Text(compact ? 'নতুন' : 'নতুন পরীক্ষা'),
                    ),
                  ],
                  selected: {_section},
                  onSelectionChanged: (selection) =>
                      setState(() => _section = selection.first),
                );
              },
            ),
          ),
        ),
        Expanded(
          child: _section == 'create'
              ? topicState.when(
                  data: (topics) => AdminExamForm(
                    key: const ValueKey('new-exam-form'),
                    topics: topics,
                    onCreated: () => setState(() {
                      _section = 'manage';
                      _catalogRevision++;
                    }),
                  ),
                  loading: () => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  error: (error, _) =>
                      Center(child: Text('Topic load হয়নি: $error')),
                )
              : _section == 'questions'
                  ? AdminWrittenQuestionsView(topics: rows)
                  : _AdminExamList(
                      key: ValueKey(_catalogRevision),
                      topics: rows,
                    ),
        ),
      ],
    );
  }
}

class _AdminExamList extends StatefulWidget {
  const _AdminExamList({super.key, required this.topics});

  final List<TopicNode> topics;

  @override
  State<_AdminExamList> createState() => _AdminExamListState();
}

class _AdminExamListState extends State<_AdminExamList> {
  late Future<List<Map<String, dynamic>>> _exams;
  String _questionType = 'all';
  String? _categoryId;
  String? _subcategoryId;
  String? _chapterId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _exams = ExamService(apiClient).adminList();
  }

  Future<void> _refresh() async {
    final request = ExamService(apiClient).adminList();
    setState(() => _exams = request);
    await request;
  }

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

  Set<String> _descendants(TopicNode topic) => {
        topic.id,
        for (final child in topic.children) ..._descendants(child),
      };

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

  List<Map<String, dynamic>> _filter(
    List<Map<String, dynamic>> exams,
  ) {
    final category = _findTopic(_categoryId);
    final subcategory = _findTopic(_subcategoryId);
    final chapter = _findTopic(_chapterId);
    final categoryIds = category == null ? null : _descendants(category);
    final subcategoryIds =
        subcategory == null ? null : _descendants(subcategory);
    final chapterIds = chapter == null ? null : _descendants(chapter);

    return exams.where((exam) {
      final topicId = exam['topic_id']?.toString();
      return matchesAdminExamQuestionType(exam, _questionType) &&
          (categoryIds == null || categoryIds.contains(topicId)) &&
          (subcategoryIds == null || subcategoryIds.contains(topicId)) &&
          (chapterIds == null || chapterIds.contains(topicId));
    }).toList();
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

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _exams,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('পরীক্ষার তালিকা লোড হয়নি: ${snapshot.error}'),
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

          final allExams = snapshot.data ?? const <Map<String, dynamic>>[];
          final categories = widget.topics;
          final subcategories = _findTopic(_categoryId)?.children ?? const [];
          final chapters =
              _findTopic(_subcategoryId)?.children ?? const <TopicNode>[];
          final filtered = _filter(allExams);
          final paths = _topicPaths();

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
              children: [
                Text(
                  '${filtered.length} / ${allExams.length}টি পরীক্ষা',
                  style: const TextStyle(
                    color: AppConstants.mutedText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('সব ধরন')),
                    ButtonSegment(value: 'mcq', label: Text('MCQ')),
                    ButtonSegment(value: 'written', label: Text('Written')),
                  ],
                  selected: {_questionType},
                  onSelectionChanged: (values) =>
                      setState(() => _questionType = values.first),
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
                const SizedBox(height: 12),
                if (filtered.isEmpty)
                  Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          _questionType == 'written'
                              ? 'আগের Written প্রশ্ন দিয়ে নতুন পরীক্ষা তৈরি করুন; তারপর এখানে দেখাবে'
                              : 'এই filter-এ কোনো পরীক্ষা নেই',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                else
                  for (final exam in filtered)
                    _examCard(exam, paths[exam['topic_id']?.toString()]),
              ],
            ),
          );
        },
      );

  Widget _examCard(Map<String, dynamic> exam, String? topicPath) {
    final isWritten = exam['question_type']?.toString() == 'written';
    final count = isWritten
        ? exam['written_question_count'] ?? 0
        : exam['mcq_question_count'] ?? 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(
          exam['title']?.toString() ?? 'Untitled exam',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${topicPath ?? exam['topic_name'] ?? 'কোনো topic নেই'} · '
          '${isWritten ? 'Written' : 'MCQ'} · $count প্রশ্ন · '
          '${exam['total_marks']} নম্বর · ${exam['duration_minutes']} মিনিট'
          '${exam['is_live'] == true ? ' · Live' : ''}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Wrap(
          spacing: 0,
          children: [
            IconButton(
              tooltip: 'পরীক্ষা সম্পাদনা করুন',
              onPressed: () => _editExam(exam),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'পরীক্ষা মুছুন',
              onPressed: () => _deleteExam(exam),
              icon: const Icon(Icons.delete_outline, color: Colors.red),
            ),
          ],
        ),
        isThreeLine: true,
        onTap: () => _editExam(exam),
      ),
    );
  }

  Future<void> _editExam(Map<String, dynamic> exam) async {
    final title = TextEditingController(text: exam['title']?.toString() ?? '');
    final marks = TextEditingController(text: exam['total_marks'].toString());
    final passMark = TextEditingController(text: exam['pass_mark'].toString());
    final negative = TextEditingController(
      text: exam['negative_marking_per_wrong'].toString(),
    );
    final duration =
        TextEditingController(text: exam['duration_minutes'].toString());
    var isLive = exam['is_live'] == true;
    var validationError = '';

    final body = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('পরীক্ষা সম্পাদনা'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: title,
                    decoration:
                        const InputDecoration(labelText: 'পরীক্ষার নাম'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _numberInput(marks, 'মোট নম্বর')),
                      const SizedBox(width: 10),
                      Expanded(child: _numberInput(passMark, 'পাস নম্বর')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _numberInput(negative, 'নেগেটিভ মার্ক')),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _numberInput(duration, 'সময় (মিনিট)',
                            integer: true),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Live exam'),
                    value: isLive,
                    onChanged: (value) => setDialogState(() => isLive = value),
                  ),
                  if (validationError.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        validationError,
                        style: const TextStyle(color: Colors.red),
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
            FilledButton(
              onPressed: () {
                final parsedMarks = double.tryParse(marks.text.trim());
                final parsedPassMark = double.tryParse(passMark.text.trim());
                final parsedNegative = double.tryParse(negative.text.trim());
                final parsedDuration = int.tryParse(duration.text.trim());
                if (title.text.trim().isEmpty ||
                    parsedMarks == null ||
                    parsedMarks <= 0 ||
                    parsedPassMark == null ||
                    parsedPassMark < 0 ||
                    parsedPassMark > parsedMarks ||
                    parsedNegative == null ||
                    parsedNegative < 0 ||
                    parsedDuration == null ||
                    parsedDuration <= 0) {
                  setDialogState(() => validationError = 'সঠিক মান লিখুন');
                  return;
                }
                Navigator.pop(dialogContext, {
                  'title': title.text.trim(),
                  'totalMarks': parsedMarks,
                  'passMark': parsedPassMark,
                  'negativeMarking': parsedNegative,
                  'duration': parsedDuration,
                  'isLive': isLive,
                  'startsAt': exam['starts_at'],
                  'endsAt': exam['ends_at'],
                });
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    marks.dispose();
    passMark.dispose();
    negative.dispose();
    duration.dispose();
    if (body == null) return;

    try {
      await ExamService(apiClient).updateAdminExam(
        examId: exam['id'].toString(),
        body: body,
      );
      if (mounted) {
        setState(_load);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('পরীক্ষার তথ্য আপডেট হয়েছে')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Update হয়নি: $error')));
      }
    }
  }

  Future<void> _deleteExam(Map<String, dynamic> exam) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('পরীক্ষা মুছবেন?'),
        content: Text(
          '“${exam['title']}” মুছে যাবে। attempt বা batch schedule থাকলে মুছতে দেওয়া হবে না।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('মুছুন'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ExamService(apiClient).deleteAdminExam(exam['id'].toString());
      if (mounted) {
        setState(_load);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('পরীক্ষা মুছে ফেলা হয়েছে')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('মুছতে পারিনি: $error')));
      }
    }
  }

  Widget _numberInput(
    TextEditingController controller,
    String label, {
    bool integer = false,
  }) =>
      TextField(
        controller: controller,
        keyboardType: TextInputType.numberWithOptions(decimal: !integer),
        decoration: InputDecoration(labelText: label),
      );
}
