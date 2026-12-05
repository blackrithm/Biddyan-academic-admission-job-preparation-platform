import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';

class QuestionBankManagementScreen extends StatefulWidget {
  const QuestionBankManagementScreen({super.key});

  @override
  State<QuestionBankManagementScreen> createState() =>
      _QuestionBankManagementScreenState();
}

class _QuestionBankManagementScreenState
    extends State<QuestionBankManagementScreen> {
  late Future<List<Map<String, dynamic>>> _sets;
  final _searchController = TextEditingController();
  String _typeFilter = 'all';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _load() {
    _sets = QuestionBankService(apiClient).listSets();
  }

  Future<void> _refresh() async {
    final request = QuestionBankService(apiClient).listSets();
    setState(() => _sets = request);
    await request;
  }

  List<Map<String, dynamic>> _filter(List<Map<String, dynamic>> sets) =>
      sets.where((set) {
        final type = set['set_type']?.toString() ?? 'mcq';
        final query = _search.trim().toLowerCase();
        final searchable = [
          set['title'],
          set['topic_name'],
          set['exam_type'],
        ].whereType<Object>().join(' ').toLowerCase();
        return (_typeFilter == 'all' || type == _typeFilter) &&
            (query.isEmpty || searchable.contains(query));
      }).toList();

  Future<void> _showQuestions(Map<String, dynamic> set) async {
    try {
      final isWritten = set['set_type'] == 'written';
      final questions = isWritten
          ? await WrittenQuestionService(apiClient)
              .list(setId: set['set_id'].toString())
          : await QuestionService(apiClient).list(
              topicId: set['topic_id']?.toString(),
              questionSet: set['question_set']?.toString(),
              examType: set['exam_type']?.toString(),
            );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(set['title']?.toString() ?? 'Question Bank Set'),
          content: SizedBox(
            width: 620,
            height: 440,
            child: questions.isEmpty
                ? const Center(child: Text('এই set-এ কোনো প্রশ্ন পাওয়া যায়নি'))
                : ListView.separated(
                    itemCount: questions.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final question = questions[index];
                      final text = question is Question
                          ? question.questionText
                          : (question as WrittenQuestion).questionText;
                      final detail = question is Question
                          ? 'সঠিক উত্তর: ${question.correctOption ?? '-'}'
                          : '${(question as WrittenQuestion).marks} নম্বর';
                      return ListTile(
                        leading: CircleAvatar(child: Text('${index + 1}')),
                        title: Text(text),
                        subtitle: Text(detail),
                        contentPadding: EdgeInsets.zero,
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('বন্ধ করুন'),
            ),
          ],
        ),
      );
    } catch (error) {
      _showMessage('প্রশ্ন লোড করা যায়নি: $error');
    }
  }

  Future<void> _rename(Map<String, dynamic> set) async {
    final controller = TextEditingController(
      text: set['title']?.toString() ?? '',
    );
    final title = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Set-এর নাম পরিবর্তন'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'নতুন নাম'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.isEmpty || title == set['title']) return;
    try {
      await QuestionBankService(apiClient).renameSet(
        type: set['set_type'].toString(),
        setId: set['set_id'].toString(),
        title: title,
      );
      if (mounted) await _refresh();
    } catch (error) {
      _showMessage('নাম পরিবর্তন করা যায়নি: $error');
    }
  }

  Future<void> _delete(Map<String, dynamic> set) async {
    final title = set['title']?.toString() ?? 'এই set';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Question Bank Set মুছবেন?'),
        content: Text(
          '“$title” এবং এর প্রশ্নগুলো মুছে যাবে। Exam-এ ব্যবহৃত বা উত্তর জমা থাকা set মুছতে দেওয়া হবে না।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('মুছুন'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await QuestionBankService(apiClient).deleteSet(
        type: set['set_type'].toString(),
        setId: set['set_id'].toString(),
      );
      if (mounted) await _refresh();
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _sets,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Question Bank Set লোড হয়নি: ${snapshot.error}'),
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

          final allSets = snapshot.data ?? const <Map<String, dynamic>>[];
          final sets = _filter(allSets);
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              children: [
                Text(
                  '${sets.length} / ${allSets.length}টি set',
                  style: const TextStyle(
                    color: AppConstants.mutedText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('সব')),
                    ButtonSegment(value: 'mcq', label: Text('MCQ')),
                    ButtonSegment(value: 'written', label: Text('Written')),
                  ],
                  selected: {_typeFilter},
                  onSelectionChanged: (value) =>
                      setState(() => _typeFilter = value.first),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _search = value),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    labelText: 'Set বা topic খুঁজুন',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                if (sets.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text('এই filter-এ কোনো Question Bank Set নেই'),
                      ),
                    ),
                  )
                else
                  for (final set in sets) _setCard(set),
              ],
            ),
          );
        },
      );

  Widget _setCard(Map<String, dynamic> set) {
    final isWritten = set['set_type'] == 'written';
    final count = (set['question_count'] as num?)?.toInt() ?? 0;
    final metadata = [
      set['topic_name']?.toString() ?? 'Topic নেই',
      isWritten ? 'Written' : 'MCQ',
      '$countটি প্রশ্ন',
      if ((set['exam_type']?.toString().isNotEmpty ?? false))
        set['exam_type'].toString(),
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          isWritten ? Icons.edit_note : Icons.quiz_outlined,
          color: AppConstants.primary,
        ),
        title: Text(
          set['title']?.toString() ?? 'Untitled set',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(metadata, maxLines: 2, overflow: TextOverflow.ellipsis),
        isThreeLine: true,
        trailing: Wrap(
          spacing: 0,
          children: [
            IconButton(
              tooltip: 'প্রশ্ন দেখুন',
              onPressed: () => _showQuestions(set),
              icon: const Icon(Icons.visibility_outlined),
            ),
            IconButton(
              tooltip: 'নাম পরিবর্তন',
              onPressed: () => _rename(set),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Set মুছুন',
              onPressed: () => _delete(set),
              icon: const Icon(Icons.delete_outline, color: Colors.red),
            ),
          ],
        ),
      ),
    );
  }
}
