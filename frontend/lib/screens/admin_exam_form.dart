import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';

class AdminExamForm extends StatefulWidget {
  const AdminExamForm({
    super.key,
    required this.topics,
    required this.onCreated,
  });

  final List<TopicNode> topics;
  final VoidCallback onCreated;

  @override
  State<AdminExamForm> createState() => _AdminExamFormState();
}

class _AdminExamFormState extends State<AdminExamForm> {
  final _title = TextEditingController();
  final _marks = TextEditingController(text: '50');
  final _passMark = TextEditingController(text: '20');
  final _negative = TextEditingController(text: '0.25');
  final _duration = TextEditingController(text: '60');
  final _bulkJson = TextEditingController();
  String _questionType = 'mcq';
  String? _topicId;
  String? _subtopicFilterId;
  String _searchQuery = '';
  DateTime? _startsAt;
  DateTime? _endsAt;
  bool _isLive = false;
  bool _loadingQuestions = false;
  bool _bulkUploading = false;
  bool _bulkQuestionsReady = false;
  bool _saving = false;
  String? _error;
  String? _success;
  List<Question> _questions = [];
  final _selected = <String>{};

  @override
  void dispose() {
    _title.dispose();
    _marks.dispose();
    _passMark.dispose();
    _negative.dispose();
    _duration.dispose();
    _bulkJson.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final flatTopics = <TopicNode>[];
    void flatten(List<TopicNode> nodes) {
      for (final node in nodes) {
        flatTopics.add(node);
        flatten(node.children);
      }
    }

    flatten(widget.topics);
    final uniqueTopics = <String, TopicNode>{
      for (final topic in flatTopics) topic.id: topic,
    }.values.toList();
    final selectedTopicId =
        uniqueTopics.any((topic) => topic.id == _topicId) ? _topicId : null;
    final selectedTopic = selectedTopicId == null
        ? null
        : uniqueTopics.firstWhere((topic) => topic.id == selectedTopicId);
    final selectedTopicIds = selectedTopicId == null
        ? <String>{}
        : _descendantTopicIds(widget.topics, selectedTopicId);
    final subtopics = selectedTopicId == null
        ? <TopicNode>[]
        : _collectSubtopics(widget.topics, selectedTopicId);
    final filteredQuestions = _questions.where((question) {
      final matchesTopic = selectedTopicIds.contains(question.topicId);
      final matchesSubtopic =
          _subtopicFilterId == null || question.topicId == _subtopicFilterId;
      final haystack = '${question.questionText} ${question.topicName ?? ''} '
              '${question.examType ?? ''} ${question.questionSet ?? ''}'
          .toLowerCase();
      final matchesSearch =
          _searchQuery.isEmpty || haystack.contains(_searchQuery);
      return matchesTopic && matchesSubtopic && matchesSearch;
    }).toList();
    final isWritten = _questionType == 'written';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('নতুন পরীক্ষা তৈরি করুন',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'পরীক্ষার নাম'),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                        value: 'mcq',
                        icon: Icon(Icons.radio_button_checked),
                        label: Text('MCQ')),
                    ButtonSegment(
                        value: 'written',
                        icon: Icon(Icons.edit_note),
                        label: Text('Written')),
                  ],
                  selected: {_questionType},
                  onSelectionChanged: (selection) => setState(() {
                    _questionType = selection.first;
                    _topicId = null;
                    _subtopicFilterId = null;
                    _questions = [];
                    _selected.clear();
                    _bulkQuestionsReady = false;
                    _error = null;
                    _success = null;
                  }),
                ),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _pickTopic,
                  child: InputDecorator(
                    isEmpty: selectedTopic == null,
                    decoration: const InputDecoration(
                      labelText: 'বিষয় / টপিক',
                      suffixIcon: Icon(Icons.unfold_more),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            selectedTopic?.name ?? 'বিষয় বেছে নিন',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: selectedTopic == null
                                  ? Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant
                                  : null,
                            ),
                          ),
                        ),
                        if (selectedTopic != null) ...[
                          const SizedBox(width: 8),
                          _TopicTypeBadge(
                              questionType: selectedTopic.questionType),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _numberField(_marks, 'মোট মার্ক')),
                    const SizedBox(width: 10),
                    Expanded(child: _numberField(_negative, 'নেগেটিভ মার্ক')),
                  ],
                ),
                const SizedBox(height: 10),
                _numberField(_passMark, 'পাস মার্ক'),
                const SizedBox(height: 10),
                _numberField(_duration, 'সময় (মিনিট)'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Live exam হিসেবে প্রকাশ করুন'),
                  subtitle: const Text('Live করলে Exam Calendar-এ দেখা যাবে'),
                  value: _isLive,
                  onChanged: (value) => setState(() => _isLive = value),
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _pickDate(start: true),
                      icon: const Icon(Icons.calendar_today),
                      label: Text(_dateLabel(_startsAt, 'Start date')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pickDate(start: false),
                      icon: const Icon(Icons.event_available),
                      label: Text(_dateLabel(_endsAt, 'End date')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Bulk ${isWritten ? 'Written' : 'MCQ'} প্রশ্ন Upload',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  selectedTopic == null
                      ? 'প্রথমে ${isWritten ? 'Written' : 'MCQ'} বিষয় / টপিক নির্বাচন করুন।'
                      : isWritten
                          ? 'আগের Written প্রশ্ন ব্যবহার করুন, অথবা JSON থেকে নতুন প্রশ্ন যোগ করুন.'
                          : 'JSON থেকে MCQ যোগ হবে এবং এই পরীক্ষার জন্য স্বয়ংক্রিয়ভাবে নির্বাচিত হবে।',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                if (selectedTopic != null) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _bulkJson,
                    minLines: 4,
                    maxLines: 8,
                    decoration: InputDecoration(
                      labelText: isWritten ? 'Written / CQ JSON' : 'MCQ JSON',
                      hintText: isWritten
                          ? '{"format":"cq","stimulus":"...","questions":[{"question_text":"...","model_answer":"...","marks":5}]}'
                          : '[{"question_text":"...","option_a":"...","option_b":"...","option_c":"...","option_d":"...","correct_option":"A"}]',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _bulkUploading ? null : _pickBulkJson,
                        icon: const Icon(Icons.file_open_outlined),
                        label: const Text('JSON ফাইল নির্বাচন'),
                      ),
                      FilledButton.icon(
                        onPressed: _bulkUploading ? null : _uploadBulk,
                        icon: _bulkUploading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.upload_file),
                        label: Text(
                          _bulkUploading
                              ? 'Upload হচ্ছে...'
                              : 'Bulk upload করুন',
                        ),
                      ),
                    ],
                  ),
                  if (selectedTopic.questionType == 'written') ...[
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                    ],
                    if (_success != null) ...[
                      const SizedBox(height: 8),
                      Text(_success!,
                          style: const TextStyle(color: Colors.green)),
                    ],
                  ],
                  if (_bulkQuestionsReady ||
                      selectedTopic.questionType == 'written') ...[
                    const SizedBox(height: 10),
                    if (selectedTopic.questionType == 'written') ...[
                      const Text(
                        'Written প্রশ্ন tab-এ থাকা প্রশ্নও এই পরীক্ষায় ব্যবহার হবে.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                    ],
                    FilledButton.icon(
                      onPressed: _saving ||
                              (selectedTopic.questionType != 'written' &&
                                  _selected.isEmpty)
                          ? null
                          : _save,
                      icon: const Icon(Icons.add_task),
                      label: Text(selectedTopic.questionType == 'written'
                          ? 'Written পরীক্ষা তৈরি করুন'
                          : 'সরাসরি পরীক্ষা তৈরি করুন'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        if (selectedTopic?.questionType != 'written') ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Database প্রশ্ন নির্বাচন',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                      Text('${_selected.length} selected'),
                    ],
                  ),
                  if (selectedTopicId != null && subtopics.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _subtopicFilterId ?? selectedTopicId,
                      decoration: const InputDecoration(
                        labelText: 'Subtopic filter',
                        prefixIcon: Icon(Icons.filter_list),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: selectedTopicId,
                          child: const Text('সব subtopic'),
                        ),
                        for (final subtopic in subtopics)
                          DropdownMenuItem(
                            value: subtopic.id,
                            child: Text(
                              subtopic.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _subtopicFilterId = value);
                        }
                      },
                    ),
                  ],
                  if (selectedTopicId != null) ...[
                    const SizedBox(height: 10),
                    Autocomplete<Question>(
                      key: ValueKey('question-explorer-$selectedTopicId'),
                      displayStringForOption: (question) =>
                          question.questionText,
                      optionsBuilder: (value) {
                        final query = value.text.trim().toLowerCase();
                        return _questions.where((question) {
                          if (!selectedTopicIds.contains(question.topicId) ||
                              (_subtopicFilterId != null &&
                                  question.topicId != _subtopicFilterId)) {
                            return false;
                          }
                          final searchableText = [
                            question.questionText,
                            question.topicName ?? '',
                            question.examType ?? '',
                            question.questionSet ?? '',
                            question.difficultyLevel,
                            ...question.previousYears,
                          ].join(' ').toLowerCase();
                          return query.isEmpty ||
                              searchableText.contains(query);
                        }).take(50);
                      },
                      onSelected: (question) => setState(() {
                        if (!_selected.add(question.id)) {
                          _selected.remove(question.id);
                        }
                      }),
                      fieldViewBuilder:
                          (context, controller, focusNode, onFieldSubmitted) =>
                              TextField(
                        controller: controller,
                        focusNode: focusNode,
                        onChanged: (value) => setState(
                            () => _searchQuery = value.trim().toLowerCase()),
                        decoration: const InputDecoration(
                          labelText: 'MCQ খুঁজুন ও dropdown থেকে নির্বাচন করুন',
                          hintText: 'প্রশ্ন, সেট, exam type বা বছর লিখুন',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                      optionsViewBuilder: (context, onSelected, options) =>
                          Align(
                        alignment: Alignment.topLeft,
                        child: Material(
                          elevation: 6,
                          borderRadius: BorderRadius.circular(12),
                          clipBehavior: Clip.antiAlias,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 320),
                            child: ListView.builder(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              itemCount: options.length,
                              itemBuilder: (context, index) {
                                final question = options.elementAt(index);
                                final isSelected =
                                    _selected.contains(question.id);
                                final metadata = [
                                  question.difficultyLevel,
                                  if (question.examType?.isNotEmpty ?? false)
                                    question.examType!,
                                  if (question.questionSet?.isNotEmpty ?? false)
                                    question.questionSet!,
                                  ...question.previousYears,
                                ].join(' • ');
                                return ListTile(
                                  dense: true,
                                  title: Text(
                                    question.questionText,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: metadata.isEmpty
                                      ? null
                                      : Text(
                                          metadata,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                  trailing: Icon(
                                    isSelected
                                        ? Icons.check_circle
                                        : Icons.add_circle_outline,
                                  ),
                                  onTap: () => onSelected(question),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (_loadingQuestions)
                    const Center(child: CircularProgressIndicator())
                  else if (_topicId == null)
                    const Text('প্রথমে একটি topic নির্বাচন করুন')
                  else if (filteredQuestions.isEmpty)
                    const Text('এই topic/subtopic-এ কোনো প্রশ্ন পাওয়া যায়নি')
                  else ...[
                    Text(
                      'প্রদর্শিত প্রশ্ন: ${filteredQuestions.length} / ${_questions.length}',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    for (final question in filteredQuestions)
                      CheckboxListTile(
                        value: _selected.contains(question.id),
                        onChanged: (value) => setState(() {
                          if (value == true) {
                            _selected.add(question.id);
                          } else {
                            _selected.remove(question.id);
                          }
                        }),
                        title: Text(question.questionText),
                        subtitle: Text(
                          '${question.difficultyLevel} • ${question.topicName ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                  ],
                  const SizedBox(height: 10),
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  if (_success != null)
                    Text(_success!,
                        style: const TextStyle(color: Colors.green)),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save),
                    label: Text(
                        _saving ? 'সংরক্ষণ হচ্ছে...' : 'পরীক্ষা তৈরি করুন'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _numberField(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
      );

  Future<void> _pickTopic() async {
    final topicId = await showDialog<String>(
      context: context,
      builder: (context) => _TopicPickerDialog(
        topics: widget.topics,
        selectedTopicId: _topicId,
        initialTypeFilter: _questionType,
      ),
    );
    if (topicId == null || !mounted) return;
    setState(() {
      _topicId = topicId;
      _questionType = _flatten(widget.topics)
                  .where((topic) => topic.id == topicId)
                  .firstOrNull
                  ?.questionType ==
              'written'
          ? 'written'
          : 'mcq';
      _subtopicFilterId = topicId;
      _bulkQuestionsReady = false;
      _searchQuery = '';
      _selected.clear();
      _questions = [];
    });
    _loadQuestions(topicId);
  }

  Future<void> _pickBulkJson() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final bytes = result.files.single.bytes;
      if (bytes == null) throw const FormatException('JSON ফাইলটি পড়া যায়নি');
      setState(() {
        _bulkJson.text = utf8.decode(bytes);
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'JSON ফাইল পড়া যায়নি: $error');
    }
  }

  Future<void> _uploadBulk() async {
    if (_bulkUploading) return;
    final topic = _flatten(widget.topics)
        .where((item) => item.id == _topicId)
        .firstOrNull;
    if (topic == null) {
      setState(() => _error = 'প্রথমে বিষয় / টপিক নির্বাচন করুন');
      return;
    }

    setState(() {
      _bulkUploading = true;
      _bulkQuestionsReady = false;
      _error = null;
      _success = null;
    });
    try {
      final decoded = jsonDecode(_bulkJson.text);
      if (topic.questionType == 'written') {
        final rawSets = _writtenSetsFromJson(decoded);
        var questionCount = 0;
        for (final set in rawSets) {
          final rawQuestions = set['questions'];
          if (rawQuestions is! List ||
              rawQuestions.isEmpty ||
              rawQuestions.length > 500) {
            throw const FormatException(
                'প্রতি Written set-এ ১ থেকে ৫০০টি প্রশ্ন দিন');
          }
          final questions = rawQuestions.map((item) {
            if (item is! Map) {
              throw const FormatException('প্রতিটি প্রশ্ন JSON object হতে হবে');
            }
            return Map<String, dynamic>.from(item);
          }).toList();
          final years = set['previous_years'] as List<dynamic>? ?? const [];
          await WrittenQuestionService(apiClient).createSet(
            topicId: topic.id,
            format: (set['format'] ?? 'written').toString(),
            title: (set['title'] ?? set['question_set'] ?? '').toString(),
            stimulus: (set['stimulus'] ?? '').toString(),
            examType: set['exam_type']?.toString(),
            questionSet: set['question_set']?.toString(),
            previousYears: years.map((year) => year.toString()).toList(),
            difficultyLevel: (set['difficulty_level'] ?? 'medium').toString(),
            source: (set['source'] ?? 'bulk').toString(),
            questions: questions,
          );
          questionCount += questions.length;
        }
        if (mounted) {
          setState(() {
            _bulkJson.clear();
            _bulkQuestionsReady = true;
            _success =
                '$questionCountটি Written প্রশ্ন upload হয়েছে; এখন পরীক্ষা তৈরি করুন';
          });
        }
      } else {
        final payload = decoded is Map
            ? Map<String, dynamic>.from(decoded)
            : <String, dynamic>{'questions': decoded};
        final rawQuestions = payload['questions'] ?? payload['items'];
        if (rawQuestions is! List ||
            rawQuestions.isEmpty ||
            rawQuestions.length > 1000) {
          throw const FormatException('১ থেকে ১০০০টি MCQ প্রশ্নের array দিন');
        }
        final questions = rawQuestions.map((item) {
          if (item is! Map) {
            throw const FormatException('প্রতিটি MCQ JSON object হতে হবে');
          }
          return Map<String, dynamic>.from(item);
        }).toList();
        final rawDefaults = payload['defaults'];
        final defaults = rawDefaults is Map
            ? Map<String, dynamic>.from(rawDefaults)
            : <String, dynamic>{};
        for (final key in [
          'exam_type',
          'question_set',
          'difficulty_level',
          'source',
          'previous_years',
        ]) {
          if (!defaults.containsKey(key) && payload.containsKey(key)) {
            defaults[key] = payload[key];
          }
        }
        defaults.putIfAbsent('source', () => 'bulk');
        final created =
            await QuestionService(apiClient).bulkCreateWithQuestions(
          topicId: topic.id,
          questions: questions,
          defaults: defaults,
        );
        if (mounted) {
          setState(() {
            _questions = [..._questions, ...created];
            _selected.addAll(created.map((question) => question.id));
            _bulkQuestionsReady = true;
            _bulkJson.clear();
            _success =
                '${created.length}টি MCQ upload ও পরীক্ষার জন্য select হয়েছে';
          });
        }
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Bulk upload ব্যর্থ: $error');
    } finally {
      if (mounted) setState(() => _bulkUploading = false);
    }
  }

  List<Map<String, dynamic>> _writtenSetsFromJson(dynamic decoded) {
    dynamic rawSets;
    if (decoded is Map && decoded['sets'] is List) {
      rawSets = decoded['sets'];
    } else if (decoded is List) {
      final isQuestionList = decoded.every(
        (item) => item is Map && item.containsKey('question_text'),
      );
      rawSets = isQuestionList
          ? [
              {'questions': decoded}
            ]
          : decoded;
    } else {
      rawSets = [decoded];
    }
    if (rawSets is! List || rawSets.isEmpty) {
      throw const FormatException('Written set-এর JSON object বা array দিন');
    }
    return rawSets.map((item) {
      if (item is! Map) {
        throw const FormatException('প্রতিটি Written set JSON object হতে হবে');
      }
      final set = Map<String, dynamic>.from(item);
      if (set['questions'] is! List && set.containsKey('question_text')) {
        set['questions'] = [set];
      }
      return set;
    }).toList();
  }

  Future<void> _loadQuestions(String? topicId) async {
    if (topicId == null) return;
    setState(() {
      _loadingQuestions = true;
      _error = null;
    });
    try {
      final questions = await QuestionService(apiClient).list(topicId: topicId);
      if (mounted) {
        setState(() {
          _questions = questions;
          _subtopicFilterId = topicId;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'প্রশ্ন লোড ব্যর্থ: $error');
    } finally {
      if (mounted) setState(() => _loadingQuestions = false);
    }
  }

  Set<String> _descendantTopicIds(List<TopicNode> roots, String rootId) {
    final ids = <String>{};

    void collectChildren(TopicNode node, Set<String> acc) {
      acc.add(node.id);
      for (final child in node.children) {
        collectChildren(child, acc);
      }
    }

    void visit(List<TopicNode> nodes) {
      for (final node in nodes) {
        if (node.id == rootId) {
          ids.add(node.id);
          for (final child in node.children) {
            collectChildren(child, ids);
          }
          return;
        }
        visit(node.children);
      }
    }

    visit(roots);
    return ids;
  }

  List<TopicNode> _collectSubtopics(List<TopicNode> roots, String rootId) {
    final matches = <TopicNode>[];
    void visit(List<TopicNode> nodes) {
      for (final node in nodes) {
        if (node.id == rootId) {
          matches.addAll(_flatten(node.children));
          return;
        }
        visit(node.children);
      }
    }

    visit(roots);
    return matches;
  }

  List<TopicNode> _flatten(List<TopicNode> nodes) {
    final flat = <TopicNode>[];
    for (final node in nodes) {
      flat.add(node);
      flat.addAll(_flatten(node.children));
    }
    return flat;
  }

  Future<void> _pickDate({required bool start}) async {
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
      initialDate: DateTime.now(),
    );
    if (date == null || !mounted) return;
    setState(() {
      if (start) {
        _startsAt = date;
      } else {
        _endsAt = date;
      }
    });
  }

  String _dateLabel(DateTime? date, String fallback) =>
      date == null ? fallback : '${date.year}-${date.month}-${date.day}';

  Future<void> _save() async {
    final totalMarks = double.tryParse(_marks.text.trim());
    final passMark = double.tryParse(_passMark.text.trim());
    final selectedTopic = _flatten(widget.topics)
        .where((topic) => topic.id == _topicId)
        .firstOrNull;
    final isWritten = selectedTopic?.questionType == 'written';
    if (_title.text.trim().isEmpty ||
        _topicId == null ||
        (!isWritten && _selected.isEmpty)) {
      setState(() => _error = isWritten
          ? 'নাম ও topic দিন'
          : 'নাম, topic এবং কমপক্ষে একটি প্রশ্ন নির্বাচন করুন');
      return;
    }
    if (totalMarks == null ||
        passMark == null ||
        passMark < 0 ||
        passMark > totalMarks) {
      setState(() => _error = 'পাস মার্ক ০ থেকে মোট মার্কের মধ্যে দিন');
      return;
    }
    final duration = int.tryParse(_duration.text.trim());
    if (duration == null || duration <= 0) {
      setState(() => _error = 'সময় ১ মিনিট বা তার বেশি দিন');
      return;
    }
    final startsAt = _startsAt ?? (_isLive ? DateTime.now() : null);
    final endsAt = _endsAt ??
        (_isLive && startsAt != null
            ? startsAt.add(Duration(minutes: duration))
            : null);
    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });
    try {
      if (isWritten) {
        final writtenQuestions = await WrittenQuestionService(apiClient).list(
          topicId: _topicId,
          includeChildren: true,
        );
        if (writtenQuestions.isEmpty) {
          if (mounted) {
            setState(() => _error =
                'এই topic-এ Written প্রশ্ন যোগ করে তারপর পরীক্ষা তৈরি করুন');
          }
          return;
        }
      }
      await ExamService(apiClient).create({
        'title': _title.text.trim(),
        'topicId': _topicId,
        'totalMarks': totalMarks,
        'passMark': passMark,
        'negativeMarking': double.parse(_negative.text.trim()),
        'duration': duration,
        'isLive': _isLive,
        'startsAt': startsAt?.toIso8601String(),
        'endsAt': endsAt?.toIso8601String(),
        'questionIds': _selected.toList(),
      });
      if (mounted) {
        widget.onCreated();
        setState(() => _success = 'পরীক্ষা সফলভাবে তৈরি হয়েছে');
        _selected.clear();
        _bulkQuestionsReady = false;
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'পরীক্ষা তৈরি ব্যর্থ: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _TopicPickerDialog extends StatefulWidget {
  const _TopicPickerDialog({
    required this.topics,
    required this.selectedTopicId,
    required this.initialTypeFilter,
  });

  final List<TopicNode> topics;
  final String? selectedTopicId;
  final String initialTypeFilter;

  @override
  State<_TopicPickerDialog> createState() => _TopicPickerDialogState();
}

class _TopicPickerDialogState extends State<_TopicPickerDialog> {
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
    final isWritten = topic.questionType == 'written';
    final matchesType = _typeFilter == 'all' ||
        (_typeFilter == 'written' && isWritten) ||
        (_typeFilter == 'mcq' && !isWritten);
    return matchesType && (query.isEmpty || path.toLowerCase().contains(query));
  }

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
        final autoExpanded = query.isNotEmpty && hasMatchingChildren;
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
                child: entries.isEmpty
                    ? Center(
                        child: Text(
                          'কোনো topic পাওয়া যায়নি',
                          style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant),
                        ),
                      )
                    : ListView.separated(
                        itemCount: entries.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 2),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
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
                                  ],
                                ],
                              ),
                              onTap: hasChildren
                                  ? () => _toggleExpanded(
                                      entry.topic.id, isExpanded)
                                  : () =>
                                      Navigator.pop(context, entry.topic.id),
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
    final isWritten = questionType == 'written';
    final color = isWritten
        ? Theme.of(context).colorScheme.tertiary
        : Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        isWritten ? 'Written' : 'MCQ',
        style:
            TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}
