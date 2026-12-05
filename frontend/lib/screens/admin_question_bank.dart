import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import 'question_bank_management_screen.dart';
import '../widgets/topic_tree_picker.dart';

class AdminQuestionBank extends StatefulWidget {
  const AdminQuestionBank({super.key, required this.topics});

  final List<TopicNode> topics;

  @override
  State<AdminQuestionBank> createState() => _AdminQuestionBankState();
}

class _AdminQuestionBankState extends State<AdminQuestionBank> {
  final _setController = TextEditingController();
  final _examTypeController = TextEditingController();
  final _yearController = TextEditingController();
  final _totalMarksController = TextEditingController(text: '50');
  final _passMarksController = TextEditingController(text: '20');
  final _negativeMarksController = TextEditingController(text: '0.25');
  final _durationController = TextEditingController(text: '60');
  final _jsonController = TextEditingController();
  String? _topicId;
  String _uploadType = 'mcq';
  String _difficulty = 'medium';
  String _section = 'upload';
  int _managementRevision = 0;
  bool _saving = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _setController.dispose();
    _examTypeController.dispose();
    _yearController.dispose();
    _totalMarksController.dispose();
    _passMarksController.dispose();
    _negativeMarksController.dispose();
    _durationController.dispose();
    _jsonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final flatTopics = <({TopicNode node, int depth})>[];
    void walk(List<TopicNode> nodes, int depth) {
      for (final node in nodes) {
        flatTopics.add((node: node, depth: depth));
        walk(node.children, depth + 1);
      }
    }
    walk(widget.topics, 0);
    final selectedTopic = flatTopics
      .where((row) => row.node.id == _topicId)
      .firstOrNull
      ?.node;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              expandedInsets: EdgeInsets.zero,
              segments: const [
                ButtonSegment(
                  value: 'upload',
                  icon: Icon(Icons.upload_file),
                  label: Text('Set Upload'),
                ),
                ButtonSegment(
                  value: 'manage',
                  icon: Icon(Icons.manage_search),
                  label: Text('Manage Sets'),
                ),
              ],
              selected: {_section},
              onSelectionChanged: (value) =>
                  setState(() => _section = value.first),
            ),
          ),
        ),
        Expanded(
          child: _section == 'manage'
              ? QuestionBankManagementScreen(
                  key: ValueKey(_managementRevision),
                )
              : Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Question Bank Set Upload', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    const Text('একটি category নির্বাচন করে একটি সম্পূর্ণ question set upload করুন। এই set-টি Home page-এর Question Bank section-এ দেখা যাবে।', style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 14),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () async {
                        final topicId = await showTopicTreePickerDialog(
                          context: context,
                          topics: widget.topics,
                          selectedTopicId: _topicId,
                          initialTypeFilter: _uploadType,
                        );
                        if (topicId == null || !mounted) return;
                        setState(() {
                          _topicId = topicId;
                          _uploadType = flatTopics
                                  .where((row) => row.node.id == topicId)
                                  .firstOrNull
                                  ?.node
                                  .questionType ??
                              'mcq';
                        });
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Main category / বিভাগ',
                          suffixIcon: Icon(Icons.search),
                        ),
                        child: Text(
                          selectedTopic?.name ?? 'বিভাগ নির্বাচন করুন',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: _uploadType,
                      decoration: const InputDecoration(labelText: 'Question type'),
                      items: const [
                        DropdownMenuItem(value: 'mcq', child: Text('MCQ')),
                        DropdownMenuItem(value: 'written', child: Text('Written / CQ')),
                      ],
                      onChanged: (value) => setState(() => _uploadType = value ?? 'mcq'),
                    ),
                    const SizedBox(height: 10),
                    TextField(controller: _setController, decoration: const InputDecoration(labelText: 'Question set name', hintText: 'যেমন: SSC Model Test 1')),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _yearController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Year',
                        hintText: 'যেমন: 2024 (ঐচ্ছিক)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: _examTypeController, decoration: const InputDecoration(labelText: 'Exam type'))),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _difficulty,
                            decoration: const InputDecoration(labelText: 'কঠিনতা'),
                            items: const [
                              DropdownMenuItem(value: 'easy', child: Text('সহজ')),
                              DropdownMenuItem(value: 'medium', child: Text('মাঝারি')),
                              DropdownMenuItem(value: 'hard', child: Text('কঠিন')),
                            ],
                            onChanged: (value) => setState(() => _difficulty = value ?? 'medium'),
                          ),
                        ),
                      ],
                    ),
                    if (_uploadType == 'mcq') ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _passMarksController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'পাস মার্ক'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _totalMarksController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'মোট মার্ক'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _negativeMarksController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'নেগেটিভ মার্ক'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _durationController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'সময় (মিনিট)'),
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextField(
                      controller: _jsonController,
                      minLines: 8,
                      maxLines: 14,
                      decoration: InputDecoration(
                        labelText: _uploadType == 'written' ? 'Written / CQ JSON' : 'Question set JSON',
                        hintText: _uploadType == 'written'
                            ? '{"format":"cq","stimulus":"...","questions":[{"question_text":"...","model_answer":"...","marks":5}]}'
                            : '[{"question_text":"...","option_a":"...","option_b":"...","option_c":"...","option_d":"...","correct_option":"A"}]',
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
                    if (_success != null) Text(_success!, style: const TextStyle(color: Colors.green)),
                    const SizedBox(height: 8),
                    FilledButton.icon(onPressed: _saving ? null : _upload, icon: const Icon(Icons.upload_file), label: Text(_saving ? 'Upload হচ্ছে...' : 'Question set upload করুন')),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
        ),
      ],
    );
  }

  Future<void> _upload() async {
    if (_topicId == null) {
      setState(() => _error = 'প্রথমে একটি category নির্বাচন করুন');
      return;
    }
    if (_setController.text.trim().isEmpty) {
      setState(() => _error = 'Question set-এর নাম দিন');
      return;
    }
    final totalMarks = double.tryParse(_totalMarksController.text.trim());
    final passMark = double.tryParse(_passMarksController.text.trim());
    if (_uploadType == 'mcq' &&
      (totalMarks == null || passMark == null ||
        double.tryParse(_negativeMarksController.text.trim()) == null ||
        int.tryParse(_durationController.text.trim()) == null)) {
      setState(() => _error = 'মোট মার্ক, পাস মার্ক, নেগেটিভ মার্ক এবং সময় সঠিকভাবে দিন');
      return;
    }
    if (_uploadType == 'mcq' && (passMark! < 0 || passMark > totalMarks!)) {
      setState(() => _error = 'পাস মার্ক ০ থেকে মোট মার্কের মধ্যে দিন');
      return;
    }
    final yearText = _yearController.text.trim();
    final year = yearText.isEmpty ? null : int.tryParse(yearText);
    if (yearText.isNotEmpty && (year == null || year < 1900 || year > 2100)) {
      setState(() => _error = 'Year ১৯০০ থেকে ২১০০-এর মধ্যে দিন');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });
    try {
      final decoded = jsonDecode(_jsonController.text);
      final yearText = _yearController.text.trim();
      final year = yearText.isEmpty ? null : int.tryParse(yearText);
      if (yearText.isNotEmpty && (year == null || year < 1900 || year > 2100)) {
        throw const FormatException('Year ১৯০০ থেকে ২১০০-এর মধ্যে দিন');
      }
      if (_uploadType == 'written') {
        final List<dynamic> rawSets;
        if (decoded is Map && decoded['sets'] is List) {
          rawSets = decoded['sets'] as List<dynamic>;
        } else if (decoded is Map) {
          rawSets = [decoded];
        } else if (decoded is List) {
          rawSets = [
            {'format': 'written', 'questions': decoded},
          ];
        } else {
          throw const FormatException('Written set object বা sets array দিন');
        }
        var totalQuestionCount = 0;
        for (final rawSet in rawSets) {
          if (rawSet is! Map) throw const FormatException('প্রতিটি Written set JSON object হতে হবে');
          final set = Map<String, dynamic>.from(rawSet);
          final rawQuestions = set['questions'];
          if (rawQuestions is! List || rawQuestions.isEmpty) {
            throw const FormatException('প্রতিটি set-এ questions array দিন');
          }
          final questions = rawQuestions
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
          final years = (set['previous_years'] as List<dynamic>? ?? const [])
              .map((value) => value.toString())
              .toList();
          if (year != null && !years.contains(year.toString())) years.add(year.toString());
          await WrittenQuestionService(apiClient).createSet(
            topicId: _topicId!,
            format: (set['format'] ?? 'written').toString(),
            title: (set['title'] ?? _setController.text.trim()).toString(),
            stimulus: (set['stimulus'] ?? '').toString(),
            examType: (set['exam_type'] ?? _examTypeController.text).toString(),
            questionSet: (set['question_set'] ?? _setController.text).toString(),
            previousYears: years,
            difficultyLevel: (set['difficulty_level'] ?? _difficulty).toString(),
            source: 'question-bank',
            questions: questions,
          );
          totalQuestionCount += questions.length;
        }
        if (mounted) {
          setState(() {
            _jsonController.clear();
            _success = '$totalQuestionCountটি Written প্রশ্ন upload হয়েছে';
            _section = 'manage';
            _managementRevision++;
          });
        }
        return;
      }
      final rawQuestions = decoded is Map ? decoded['questions'] : decoded;
      if (rawQuestions is! List || rawQuestions.isEmpty) throw const FormatException('questions array দিন');
      final questions = rawQuestions.map((item) => Map<String, dynamic>.from(item as Map)).toList();
      for (final question in questions) {
        final years = (question['previous_years'] as List<dynamic>? ?? const [])
            .map((value) => value.toString())
            .toList();
        if (year != null && !years.contains(year.toString())) {
          years.add(year.toString());
        }
        question['previous_years'] = years;
      }
      final insertedQuestions = await QuestionService(apiClient).bulkCreateWithQuestions(
        topicId: _topicId!,
        questions: questions,
        defaults: {
          'question_set': _setController.text.trim(),
          'exam_type': _examTypeController.text.trim(),
          'difficulty_level': _difficulty,
          'source': 'question-bank',
        },
      );
      await ExamService(apiClient).createFromQuestionSet(
        title: _setController.text.trim(),
        topicId: _topicId,
        questionIds: insertedQuestions.map((question) => question.id).toList(),
        totalMarks: totalMarks!,
        passMark: passMark!,
        negativeMarking: double.parse(_negativeMarksController.text.trim()),
        duration: int.parse(_durationController.text.trim()),
      );
      if (mounted) {
        setState(() {
          _jsonController.clear();
          _success = '${insertedQuestions.length}টি প্রশ্নসহ ${_setController.text.trim()} upload হয়েছে';
          _section = 'manage';
          _managementRevision++;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Upload ব্যর্থ: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
