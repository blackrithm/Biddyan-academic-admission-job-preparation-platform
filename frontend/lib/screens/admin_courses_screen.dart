import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/course_service.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/video_embed.dart';

class AdminCoursesScreen extends StatefulWidget {
  const AdminCoursesScreen({super.key});

  @override
  State<AdminCoursesScreen> createState() => _AdminCoursesScreenState();
}

class _AdminCoursesScreenState extends State<AdminCoursesScreen> {
  late Future<List<Map<String, dynamic>>> _courses;
  String _selectedCategory = 'সব বিষয়';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _courses = CourseService(apiClient).adminList();

  Future<void> _openEditor([String? courseId]) async {
    await context.push(
        courseId == null ? '/admin/courses/new' : '/admin/courses/$courseId');
    if (mounted) setState(_load);
  }

  Future<void> _delete(Map<String, dynamic> course) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('কোর্স মুছে ফেলবেন?'),
        content: Text('${course['title']} এবং এর সব মডিউল/লেসন মুছে যাবে।'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('মুছে ফেলুন')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await CourseService(apiClient).remove(course['id'].toString());
      if (mounted) setState(_load);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppConstants.background,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('ভিডিও কোর্স পরিচালনা'),
          actions: [
            IconButton(
                tooltip: 'পেমেন্ট যাচাই',
                onPressed: () => context.push('/admin/course-payments'),
                icon: const Icon(Icons.payments_outlined)),
            IconButton(
                tooltip: 'Refresh',
                onPressed: () => setState(_load),
                icon: const Icon(Icons.refresh)),
          ],
        ),
        body: SizedBox.expand(
          child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _courses,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text(snapshot.error.toString()));
                }
                final courses = snapshot.data ?? const [];
                final categories = <String>{
                  for (final course in courses)
                    if ((course['category']?.toString().trim() ?? '').isNotEmpty)
                      course['category'].toString().trim(),
                }.toList()
                  ..sort();
                final visibleCourses = courses.where((course) {
                  final category = course['category']?.toString().trim() ?? '';
                  final searchable =
                      '${course['title']} ${course['subtitle']} $category'
                          .toLowerCase();
                  return (_selectedCategory == 'সব বিষয়' ||
                          category == _selectedCategory) &&
                      searchable.contains(_searchQuery);
                }).toList();
                final publishedCount =
                    courses.where((course) => course['is_published'] == true).length;
                final lessonCount = courses.fold<int>(
                  0,
                  (count, course) =>
                      count + ((course['lesson_count'] as num?)?.toInt() ?? 0),
                );
                return ListView(padding: const EdgeInsets.all(16), children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('বিষয়ভিত্তিক ভিডিও কোর্স',
                          style: TextStyle(
                              fontSize: 23, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      const Text(
                          'বিষয়, মডিউল ও YouTube lesson এক জায়গা থেকে সাজান.'),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: () => _openEditor(),
                          icon: const Icon(Icons.add),
                          label: const Text('কোর্স তৈরি'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _CourseSummary(
                          label: 'মোট কোর্স', value: '${courses.length}'),
                      _CourseSummary(
                          label: 'প্রকাশিত', value: '$publishedCount'),
                      _CourseSummary(
                          label: 'ভিডিও লেসন', value: '$lessonCount'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    onChanged: (value) => setState(
                        () => _searchQuery = value.trim().toLowerCase()),
                    decoration: const InputDecoration(
                      hintText: 'কোর্স বা বিষয় খুঁজুন',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  if (categories.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final category in ['সব বিষয়', ...categories])
                          ChoiceChip(
                            label: Text(category),
                            selected: _selectedCategory == category,
                            onSelected: (_) => setState(
                                () => _selectedCategory = category),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (courses.isEmpty)
                    const Padding(
                        padding: EdgeInsets.symmetric(vertical: 50),
                        child:
                            Center(child: Text('এখনো কোনো কোর্স তৈরি হয়নি।')))
                  else if (visibleCourses.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 36),
                      child: Center(child: Text('এই বিষয়ে কোনো কোর্স নেই।')),
                    )
                  else
                    for (final course in visibleCourses)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                            color: AppConstants.surface,
                            borderRadius: BorderRadius.circular(8)),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          leading: const CircleAvatar(
                              backgroundColor: Color(0xFFE4F0EC),
                              child: Icon(Icons.ondemand_video_outlined,
                                  color: AppConstants.primary)),
                          title: Text(course['title']?.toString() ?? '',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(
                              '${course['category']?.toString().isNotEmpty == true ? course['category'] : 'বিষয় নির্ধারণ হয়নি'}  •  ${course['module_count'] ?? 0} মডিউল  •  ${course['lesson_count'] ?? 0} ভিডিও  •  ${course['enrolled_count'] ?? 0} জন enrolled'),
                          trailing: Wrap(spacing: 0, children: [
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(course['is_published'] == true
                                  ? 'প্রকাশিত'
                                  : 'Draft'),
                            ),
                            IconButton(
                                tooltip: 'Edit course',
                                onPressed: () =>
                                    _openEditor(course['id'].toString()),
                                icon: const Icon(Icons.edit_outlined)),
                            IconButton(
                                tooltip: 'Delete course',
                                onPressed: () => _delete(course),
                                icon: const Icon(Icons.delete_outline,
                                    color: AppConstants.accent)),
                          ]),
                          onTap: () => _openEditor(course['id'].toString()),
                        ),
                      ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                      onPressed: () => context.push('/admin/course-payments'),
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('Course payment requests')),
                ]);
              },
            ),
          ),
        bottomNavigationBar: BrandBottomNavigation(
            selectedIndex: 4,
            onSelected: (index) =>
                BrandBottomNavigation.navigate(context, index)),
      );
}

    class _CourseSummary extends StatelessWidget {
      const _CourseSummary({required this.label, required this.value});

      final String label;
      final String value;

      @override
      Widget build(BuildContext context) => Container(
            constraints: const BoxConstraints(minWidth: 140),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppConstants.surface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style:
                        const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                Text(label, style: const TextStyle(color: AppConstants.mutedText)),
              ],
            ),
          );
    }

class AdminCourseEditorScreen extends StatefulWidget {
  const AdminCourseEditorScreen({super.key, this.courseId});
  final String? courseId;
  @override
  State<AdminCourseEditorScreen> createState() =>
      _AdminCourseEditorScreenState();
}

class _AdminCourseEditorScreenState extends State<AdminCourseEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _subtitle = TextEditingController();
  final _description = TextEditingController();
  final _category = TextEditingController();
  final _level = TextEditingController(text: 'সবার জন্য');
  final _thumbnail = TextEditingController();
  final _price = TextEditingController(text: '0');
  Uint8List? _thumbnailBytes;
  String? _thumbnailFileName;
  final List<_ModuleDraft> _modules = [];
  List<String> _topicSuggestions = [];
  List<TopicNode> _topicRoots = [];
  List<TopicNode> _mcqTopics = [];
  bool _isPublished = false;
  bool _loading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadTopicSuggestions();
    final id = widget.courseId;
    if (id != null) _load(id);
  }

  Future<void> _loadTopicSuggestions() async {
    final roots = await TopicService(apiClient).getTree();
    final names = <String>{};
    final mcqTopics = <String, TopicNode>{};
    void collect(TopicNode node) {
      final name = node.name.trim();
      if (name.isNotEmpty) names.add(name);
      if (node.questionType == 'mcq') mcqTopics[node.id] = node;
      for (final child in node.children) {
        collect(child);
      }
    }

    for (final root in roots) {
      collect(root);
    }
    if (mounted) {
      setState(() {
        _topicSuggestions = names.toList()..sort();
        _topicRoots = roots;
        _mcqTopics = mcqTopics.values.toList()
          ..sort((first, second) => first.name.compareTo(second.name));
      });
    }
  }

  Future<void> _pickBulkMcqFile(_ModuleDraft module) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final bytes = result.files.single.bytes;
      if (bytes == null) throw const FormatException('JSON ফাইলটি পড়া যায়নি');
      setState(() => module.bulkQuestions.text = utf8.decode(bytes));
    } catch (error) {
      if (mounted) _showEditorMessage('JSON ফাইল পড়া যায়নি: $error');
    }
  }

  Future<void> _pickCoverImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png'],
      withData: true,
    );
    final files = result?.files;
    final file = files == null || files.isEmpty ? null : files.first;
    if (!mounted || file == null || file.bytes == null) return;
    if (file.size > 8 * 1024 * 1024) {
      _showEditorMessage('কভার ইমেজ ৮ MB-এর মধ্যে হতে হবে।');
      return;
    }
    setState(() {
      _thumbnailBytes = file.bytes;
      _thumbnailFileName = file.name;
    });
  }

  void _importBulkMcq(_ModuleDraft module) {
    try {
      final imported = _parseBulkMcq(module.bulkQuestions.text);
      setState(() {
        module.questions.addAll(imported);
        module.bulkQuestions.clear();
      });
      _showEditorMessage('${imported.length}টি MCQ মডিউলে যোগ হয়েছে');
    } catch (error) {
      _showEditorMessage('Bulk MCQ যোগ হয়নি: $error');
    }
  }

  List<_QuestionDraft> _parseBulkMcq(String value) {
    final decoded = jsonDecode(value);
    final dynamic rawQuestions = decoded is Map
        ? decoded['questions'] ?? decoded['items']
        : decoded;
    if (rawQuestions is! List || rawQuestions.isEmpty || rawQuestions.length > 500) {
      throw const FormatException('১ থেকে ৫০০টি MCQ-র JSON array দিন');
    }
    return rawQuestions.map((raw) {
      if (raw is! Map) {
        throw const FormatException('প্রতিটি MCQ JSON object হতে হবে');
      }
      final item = Map<String, dynamic>.from(raw);
      final prompt = (item['question_text'] ?? item['prompt'] ?? '').toString().trim();
      final rawOptions = item['options'];
      final options = rawOptions is List
          ? rawOptions.map((option) => option.toString().trim()).take(4).toList()
          : [
              for (final key in ['option_a', 'option_b', 'option_c', 'option_d'])
                (item[key] ?? '').toString().trim(),
            ];
      while (options.length < 4) {
        options.add('');
      }
      final answer = (item['correct_option'] ??
              item['correctOption'] ??
              item['correctIndex'] ??
              'A')
          .toString()
          .trim()
          .toUpperCase();
      final correctIndex = int.tryParse(answer) ??
          (answer.isNotEmpty ? answer.codeUnitAt(0) - 65 : 0);
      if (prompt.isEmpty || options.where((option) => option.isNotEmpty).length < 2) {
        throw const FormatException('প্রশ্ন ও কমপক্ষে ২টি option আবশ্যক');
      }
      if (correctIndex < 0 || correctIndex > 3) {
        throw const FormatException('Correct option A-D বা 0-3 দিন');
      }
      return _QuestionDraft.fromValues(
        prompt: prompt,
        options: options,
        correctIndex: correctIndex,
        explanation: (item['explanation'] ?? '').toString(),
      );
    }).toList();
  }

  Future<void> _selectDatabaseMcq(_ModuleDraft module) async {
    if (_mcqTopics.isEmpty) {
      _showEditorMessage('MCQ topic পাওয়া যায়নি');
      return;
    }
    final selected = await showDialog<List<Question>>(
      context: context,
      builder: (context) => _QuestionBankPickerDialog(
        topics: _mcqTopics,
        alreadyAddedIds: module.questions
            .map((question) => question.sourceQuestionId)
            .whereType<String>()
            .toSet(),
      ),
    );
    if (!mounted || selected == null || selected.isEmpty) return;
    setState(() {
      module.questions.addAll(selected.map(_QuestionDraft.fromQuestion));
    });
    _showEditorMessage('${selected.length}টি database MCQ মডিউলে যোগ হয়েছে');
  }

  void _showEditorMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _load(String id) async {
    setState(() => _loading = true);
    try {
      final course = await CourseService(apiClient).adminGet(id);
      _title.text = course['title']?.toString() ?? '';
      _subtitle.text = course['subtitle']?.toString() ?? '';
      _description.text = course['description']?.toString() ?? '';
      _category.text = course['category']?.toString() ?? '';
      _level.text = course['level']?.toString() ?? 'সবার জন্য';
      _thumbnail.text = course['thumbnailUrl']?.toString() ?? '';
      _price.text = course['price']?.toString() ?? '0';
      _isPublished = course['isPublished'] == true;
      for (final module in (course['modules'] as List? ?? const [])
          .cast<Map<String, dynamic>>()) {
        _modules.add(_ModuleDraft.fromJson(module));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    _description.dispose();
    _category.dispose();
    _level.dispose();
    _thumbnail.dispose();
    _price.dispose();
    for (final module in _modules) {
      module.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await CourseService(apiClient).save({
        'title': _title.text.trim(),
        'subtitle': _subtitle.text.trim(),
        'description': _description.text.trim(),
        'category': _category.text.trim(),
        'level': _level.text.trim(),
        'thumbnailUrl':
            _thumbnail.text.trim().isEmpty ? null : _thumbnail.text.trim(),
        'price': double.parse(_price.text.trim()),
        'isPublished': _isPublished,
        'modules': _modules.map((module) => module.toJson()).toList(),
        },
          courseId: widget.courseId,
          coverImageName: _thumbnailFileName,
          coverImageBytes: _thumbnailBytes);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('কোর্স সংরক্ষণ হয়েছে')));
        context.pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppConstants.background,
        appBar: AppBar(
          leading: const AppBackButton(),
          title:
              Text(widget.courseId == null ? 'নতুন কোর্স' : 'কোর্স সম্পাদনা'),
          actions: [
            TextButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save_outlined),
                label: const Text('Save')),
            const SizedBox(width: 8),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(
                builder: (context, constraints) => Center(
                  child: SizedBox(
                    width: constraints.maxWidth.clamp(0.0, 920.0),
                    child: Form(
                      key: _formKey,
                      child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            const _EditorHeading(
                                icon: Icons.tune,
                                title: 'কোর্স তথ্য',
                                subtitle:
                                    'শিক্ষার্থীরা catalogue-এ এই তথ্য দেখবে.'),
                            const SizedBox(height: 12),
                            _field(_title, 'কোর্সের নাম', required: true),
                            _field(_subtitle, 'সংক্ষিপ্ত বর্ণনা'),
                            _field(_description, 'কোর্স সম্পর্কে', maxLines: 4),
                            Row(children: [
                              Expanded(
                                child: _suggestedField(
                                  _category, 'কোর্সের বিষয় / ক্যাটাগরি')),
                              const SizedBox(width: 10),
                              Expanded(child: _field(_level, 'লেভেল'))
                            ]),
                            Row(children: [
                              Expanded(child: _coverImagePicker()),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: _field(_price, 'কোর্স ফি (৳)',
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                              decimal: true),
                                      required: true,
                                      isPrice: true))
                            ]),
                            SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('কোর্স প্রকাশ করুন'),
                                subtitle: Text(_isPublished
                                    ? 'শিক্ষার্থীরা কোর্সটি দেখতে ও এনরোল করতে পারবে'
                                    : 'Draft হিসেবে রাখা হবে'),
                                value: _isPublished,
                                onChanged: (value) =>
                                    setState(() => _isPublished = value)),
                            const SizedBox(height: 18),
                            Row(children: [
                              const Expanded(
                                  child: _EditorHeading(
                                    icon: Icons.account_tree_outlined,
                                    title: 'বিষয়ভিত্তিক কোর্স সিলেবাস',
                                    subtitle:
                                      'বিষয়/অধ্যায় অনুযায়ী module, YouTube video ও নোট সাজান.')),
                              IconButton.filledTonal(
                                  tooltip: 'মডিউল যোগ করুন',
                                  onPressed: () => setState(
                                      () => _modules.add(_ModuleDraft())),
                                  icon: const Icon(Icons.add))
                            ]),
                            const SizedBox(height: 8),
                            if (_modules.isEmpty)
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 20),
                                  child: Center(
                                      child: Text(
                                          'শুরু করতে প্রথম মডিউল যোগ করুন।'))),
                            for (var index = 0;
                                index < _modules.length;
                                index++)
                              _buildModule(index),
                            const SizedBox(height: 24),
                            FilledButton.icon(
                                onPressed: _saving ? null : _save,
                                icon: const Icon(Icons.save_outlined),
                                label: const Text('কোর্স সংরক্ষণ করুন'),
                                style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14))),
                            const SizedBox(height: 20),
                          ]),
                    ),
                  ),
                ),
              ),
        bottomNavigationBar: BrandBottomNavigation(
            selectedIndex: 4,
            onSelected: (index) =>
                BrandBottomNavigation.navigate(context, index)),
      );

  Widget _coverImagePicker() {
    final imageUrl = resolveCourseThumbnailUrl(_thumbnail.text);
    final image = _thumbnailBytes != null
        ? Image.memory(_thumbnailBytes!, fit: BoxFit.cover)
        : imageUrl == null
            ? null
            : Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: AppConstants.mutedText,
                ),
              );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: _saving ? null : _pickCoverImage,
          icon: const Icon(Icons.image_outlined),
          label: Text(
            _thumbnailFileName ??
                (imageUrl == null
                    ? 'কভার ইমেজ আপলোড করুন'
                    : 'কভার ইমেজ পরিবর্তন করুন'),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (image != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 96,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ColoredBox(
                color: AppConstants.background,
                child: image,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildModule(int index) {
    final module = _modules[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
          color: AppConstants.surface, borderRadius: BorderRadius.circular(8)),
      child: ExpansionTile(
        key: ValueKey(module),
        initiallyExpanded: index == 0,
        leading: CircleAvatar(
            radius: 16,
            backgroundColor: const Color(0xFFE4F0EC),
            child: Text('${index + 1}',
                style: const TextStyle(
                    color: AppConstants.primary, fontWeight: FontWeight.w800))),
        title: Text(
            module.title.text.isEmpty ? 'নতুন মডিউল' : module.title.text,
            style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(
            '${module.lessons.length} lesson  •  ${module.questions.length} exam question'),
        trailing: Wrap(spacing: 0, children: [
          IconButton(
              tooltip: 'Move module up',
              onPressed: index == 0
                  ? null
                  : () => setState(() {
                        final item = _modules.removeAt(index);
                        _modules.insert(index - 1, item);
                      }),
              icon: const Icon(Icons.keyboard_arrow_up)),
          IconButton(
              tooltip: 'Move module down',
              onPressed: index == _modules.length - 1
                  ? null
                  : () => setState(() {
                        final item = _modules.removeAt(index);
                        _modules.insert(index + 1, item);
                      }),
              icon: const Icon(Icons.keyboard_arrow_down)),
          IconButton(
              tooltip: 'Remove module',
              onPressed: () =>
                  setState(() => _modules.removeAt(index).dispose()),
              icon:
                  const Icon(Icons.delete_outline, color: AppConstants.accent)),
        ]),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        children: [
          _moduleTopicSelectors(module),
          _field(module.title, 'মডিউলের নাম', required: true),
          _field(module.description, 'এই মডিউলের বর্ণনা', maxLines: 2),
          const Divider(height: 24),
          Row(children: [
            const Expanded(
              child: Text('বিষয়ভিত্তিক ভিডিও',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppConstants.primary,
                        fontSize: 11))),
            TextButton.icon(
                onPressed: () =>
                    setState(() => module.lessons.add(_LessonDraft())),
                icon: const Icon(Icons.add, size: 18),
              label: const Text('ভিডিও যোগ করুন'))
          ]),
          for (var lessonIndex = 0;
              lessonIndex < module.lessons.length;
              lessonIndex++)
            _buildLesson(module, lessonIndex),
          const Divider(height: 24),
          const Text('MODULE EXAM',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppConstants.primary,
                  fontSize: 11)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton.icon(
                onPressed: () => _selectDatabaseMcq(module),
                icon: const Icon(Icons.library_add_outlined, size: 18),
                label: const Text('Database থেকে MCQ'),
              ),
              TextButton.icon(
                onPressed: () =>
                    setState(() => module.questions.add(_QuestionDraft())),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('প্রশ্ন লিখুন'),
              ),
            ],
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            leading: const Icon(Icons.upload_file_outlined),
            title: const Text('Bulk MCQ upload'),
            subtitle: const Text('JSON paste করুন বা file বেছে নিন'),
            children: [
              TextField(
                controller: module.bulkQuestions,
                minLines: 3,
                maxLines: 7,
                decoration: const InputDecoration(
                  labelText: 'MCQ JSON',
                  hintText:
                      '[{"question_text":"...","option_a":"...","option_b":"...","option_c":"...","option_d":"...","correct_option":"A"}]',
                  alignLabelWithHint: true,
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _pickBulkMcqFile(module),
                    icon: const Icon(Icons.file_open_outlined),
                    label: const Text('JSON file'),
                  ),
                  FilledButton.icon(
                    onPressed: () => _importBulkMcq(module),
                    icon: const Icon(Icons.playlist_add),
                    label: const Text('MCQ যোগ করুন'),
                  ),
                ],
              ),
            ],
          ),
          _field(module.quizTitle, 'Exam title'),
          _field(module.passMark, 'পাস মার্ক (%)',
              keyboardType: TextInputType.number),
          for (var questionIndex = 0;
              questionIndex < module.questions.length;
              questionIndex++)
            _buildQuestion(module, questionIndex),
        ],
      ),
    );
  }

  Widget _moduleTopicSelectors(_ModuleDraft module) {
    const labels = ['ক্যাটাগরি', 'সাব-ক্যাটাগরি', 'টপিক', 'চ্যাপ্টার'];
    final fields = <Widget>[];
    var options = _topicRoots;

    for (var depth = 0; depth < labels.length && options.isNotEmpty; depth++) {
      final level = depth;
      final selectedId = module.topicPath[level];
      final hasSelection = options.any((topic) => topic.id == selectedId);
      final selectedTopic = hasSelection
          ? options.firstWhere((topic) => topic.id == selectedId)
          : null;
      fields.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: DropdownButtonFormField<String>(
            value: hasSelection ? selectedId : null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: labels[level],
              prefixIcon: const Icon(Icons.account_tree_outlined),
            ),
            items: [
              for (final topic in options)
                DropdownMenuItem(value: topic.id, child: Text(topic.name)),
            ],
            onChanged: (value) {
              setState(() {
                module.topicPath[level] = value;
                for (var childLevel = level + 1;
                    childLevel < module.topicPath.length;
                    childLevel++) {
                  module.topicPath[childLevel] = null;
                }
                final selected = options
                    .where((topic) => topic.id == value)
                    .firstOrNull;
                if (selected != null) module.title.text = selected.name;
              });
            },
          ),
        ),
      );
      if (selectedTopic == null) break;
      options = selectedTopic.children;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: fields,
    );
  }

  Widget _buildLesson(_ModuleDraft module, int index) {
    final lesson = module.lessons[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFF4F7F6),
          borderRadius: BorderRadius.circular(7)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: Text('LESSON ${index + 1}',
                  style: const TextStyle(
                      color: AppConstants.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800))),
          IconButton(
              tooltip: 'Move lesson up',
              visualDensity: VisualDensity.compact,
              onPressed: index == 0
                  ? null
                  : () => setState(() {
                        final item = module.lessons.removeAt(index);
                        module.lessons.insert(index - 1, item);
                      }),
              icon: const Icon(Icons.keyboard_arrow_up, size: 18)),
          IconButton(
              tooltip: 'Move lesson down',
              visualDensity: VisualDensity.compact,
              onPressed: index == module.lessons.length - 1
                  ? null
                  : () => setState(() {
                        final item = module.lessons.removeAt(index);
                        module.lessons.insert(index + 1, item);
                      }),
              icon: const Icon(Icons.keyboard_arrow_down, size: 18)),
          IconButton(
              tooltip: 'Remove lesson',
              visualDensity: VisualDensity.compact,
              onPressed: () =>
                  setState(() => module.lessons.removeAt(index).dispose()),
              icon: const Icon(Icons.delete_outline,
                  size: 18, color: AppConstants.accent)),
        ]),
        _field(lesson.title, 'Lesson title', required: true),
        Row(children: [
            Expanded(
              child: _suggestedField(
                lesson.topic, 'বিষয় / অধ্যায় / টপিক')),
          const SizedBox(width: 10),
          SizedBox(
              width: 110,
              child: _field(lesson.duration, 'মিনিট',
                  keyboardType: TextInputType.number))
        ]),
        _field(lesson.videoUrl, 'YouTube video link',
            required: true,
            hint: 'https://youtu.be/...',
            keyboardType: TextInputType.url,
            prefix: const Icon(Icons.play_circle_outline)),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: lesson.videoUrl,
          builder: (context, value, _) {
            final url = value.text.trim();
            if (url.isEmpty) return const SizedBox.shrink();
            if (!_isYouTubeUrl(url)) {
              return const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('একটি বৈধ YouTube link দিলে preview দেখা যাবে।',
                    style: TextStyle(color: AppConstants.mutedText)),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: VideoEmbed(videoUrl: url),
            );
          },
        ),
        _field(lesson.notes, 'Class notes / transcript', maxLines: 4),
        const Padding(
            padding: EdgeInsets.only(top: 6, bottom: 4),
            child: Text('ঐচ্ছিক resource link',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
        Row(children: [
          Expanded(child: _field(lesson.resourceTitle, 'Resource name')),
          const SizedBox(width: 10),
          Expanded(child: _field(lesson.resourceUrl, 'URL'))
        ]),
      ]),
    );
  }

  Widget _buildQuestion(_ModuleDraft module, int index) {
    final question = module.questions[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFF4F7F6),
          borderRadius: BorderRadius.circular(7)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: Text('QUESTION ${index + 1}',
                  style: const TextStyle(
                      color: AppConstants.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800))),
          IconButton(
              tooltip: 'Remove question',
              visualDensity: VisualDensity.compact,
              onPressed: () =>
                  setState(() => module.questions.removeAt(index).dispose()),
              icon:
                  const Icon(Icons.delete_outline, color: AppConstants.accent))
        ]),
        _field(question.prompt, 'প্রশ্ন লিখুন', required: true, maxLines: 2),
        for (var optionIndex = 0;
            optionIndex < question.options.length;
            optionIndex++)
          Row(children: [
            Radio<int>(
                value: optionIndex,
                groupValue: question.correctIndex,
                onChanged: (value) =>
                    setState(() => question.correctIndex = value!)),
            Expanded(
                child: _field(
                    question.options[optionIndex], 'Option ${optionIndex + 1}',
                    required: true)),
          ]),
        const Padding(
            padding: EdgeInsets.only(left: 12),
            child: Text('সঠিক উত্তরের পাশের radio নির্বাচন করুন',
                style: TextStyle(fontSize: 11, color: AppConstants.mutedText))),
        _field(question.explanation, 'ব্যাখ্যা (ঐচ্ছিক)', maxLines: 2),
      ]),
    );
  }

  Widget _field(TextEditingController controller, String label,
          {bool required = false,
          int maxLines = 1,
          TextInputType? keyboardType,
          bool isPrice = false,
      String? hint,
          Widget? prefix}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(
              labelText: label,
              hintText: hint,
              prefixIcon: prefix,
              alignLabelWithHint: maxLines > 1),
          validator: (value) {
            final text = (value ?? '').trim();
            if (required && text.isEmpty) return '$label লিখুন';
            if (isPrice &&
                text.isNotEmpty &&
                (double.tryParse(text) == null || double.parse(text) < 0)) {
              return 'শূন্য বা তার বেশি সংখ্যা দিন';
            }
            return null;
          },
        ),
      );

  Widget _suggestedField(TextEditingController valueController, String label,
          {bool required = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Autocomplete<String>(
          initialValue: TextEditingValue(text: valueController.text),
          optionsBuilder: (value) {
            final query = value.text.trim().toLowerCase();
            return _topicSuggestions
                .where((topic) => topic.toLowerCase().contains(query))
                .take(20);
          },
          onSelected: (value) => valueController.text = value,
          fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
              TextFormField(
            controller: controller,
            focusNode: focusNode,
            decoration: InputDecoration(
              labelText: label,
              prefixIcon: const Icon(Icons.category_outlined),
              suffixIcon: const Icon(Icons.arrow_drop_down),
            ),
            onChanged: (value) => valueController.text = value,
            validator: required
                ? (value) => (value ?? '').trim().isEmpty
                    ? '$label লিখুন'
                    : null
                : null,
          ),
        ),
      );

  bool _isYouTubeUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https') return false;
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    if (host == 'youtu.be') return uri.pathSegments.isNotEmpty;
    if (host != 'youtube.com' && !host.endsWith('.youtube.com')) return false;
    return (uri.queryParameters['v']?.isNotEmpty ?? false) ||
        RegExp(r'^/(embed|shorts|live)/[^/]+').hasMatch(uri.path);
  }
}

class _EditorHeading extends StatelessWidget {
  const _EditorHeading(
      {required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) =>
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppConstants.primary),
        const SizedBox(width: 10),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          Text(subtitle,
              style:
                  const TextStyle(color: AppConstants.mutedText, fontSize: 12))
        ])),
      ]);
}

class _ModuleDraft {
  _ModuleDraft({this.id});
  final String? id;
  final topicPath = List<String?>.filled(4, null);
  final title = TextEditingController();
  final description = TextEditingController();
  final quizTitle = TextEditingController(text: 'Module exam');
  final passMark = TextEditingController(text: '60');
  final bulkQuestions = TextEditingController();
  final lessons = <_LessonDraft>[];
  final questions = <_QuestionDraft>[];

  factory _ModuleDraft.fromJson(Map<String, dynamic> json) {
    final module = _ModuleDraft(id: json['id']?.toString());
    final topicPath = json['topicPath'];
    if (topicPath is List) {
      for (var index = 0;
          index < topicPath.length && index < module.topicPath.length;
          index++) {
        module.topicPath[index] = topicPath[index]?.toString();
      }
    }
    module.title.text = json['title']?.toString() ?? '';
    module.description.text = json['description']?.toString() ?? '';
    module.quizTitle.text = json['quizTitle']?.toString() ?? 'Module exam';
    module.passMark.text = json['quizPassMark']?.toString() ?? '60';
    module.lessons.addAll((json['lessons'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(_LessonDraft.fromJson));
    module.questions.addAll((json['questions'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(_QuestionDraft.fromJson));
    return module;
  }

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'topicPath': topicPath.whereType<String>().toList(),
        'title': title.text.trim(),
        'description': description.text.trim(),
        'quizTitle': quizTitle.text.trim(),
        'quizPassMark': int.tryParse(passMark.text) ?? 60,
        'lessons': lessons.map((lesson) => lesson.toJson()).toList(),
        'questions': questions
            .where((question) => question.hasContent)
            .map((question) => question.toJson())
            .toList(),
      };

  void dispose() {
    title.dispose();
    description.dispose();
    quizTitle.dispose();
    passMark.dispose();
    bulkQuestions.dispose();
    for (final lesson in lessons) {
      lesson.dispose();
    }
    for (final question in questions) {
      question.dispose();
    }
  }
}

class _LessonDraft {
  _LessonDraft({this.id});
  final String? id;
  final title = TextEditingController();
  final topic = TextEditingController();
  final videoUrl = TextEditingController();
  final duration = TextEditingController(text: '0');
  final notes = TextEditingController();
  final resourceTitle = TextEditingController();
  final resourceUrl = TextEditingController();

  factory _LessonDraft.fromJson(Map<String, dynamic> json) {
    final lesson = _LessonDraft(id: json['id']?.toString());
    lesson.title.text = json['title']?.toString() ?? '';
    lesson.topic.text = json['topic']?.toString() ?? '';
    lesson.videoUrl.text = json['videoUrl']?.toString() ?? '';
    lesson.duration.text = json['durationMinutes']?.toString() ?? '0';
    lesson.notes.text = json['notes']?.toString() ?? '';
    final resources =
        (json['resources'] as List? ?? const []).cast<Map<String, dynamic>>();
    if (resources.isNotEmpty) {
      lesson.resourceTitle.text = resources.first['title']?.toString() ?? '';
      lesson.resourceUrl.text = resources.first['url']?.toString() ?? '';
    }
    return lesson;
  }

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'title': title.text.trim(),
        'topic': topic.text.trim(),
        'videoUrl': videoUrl.text.trim(),
        'durationMinutes': int.tryParse(duration.text) ?? 0,
        'notes': notes.text.trim(),
        'resources': resourceUrl.text.trim().isEmpty
            ? []
            : [
                {
                  'title': resourceTitle.text.trim(),
                  'url': resourceUrl.text.trim()
                }
              ],
      };

  void dispose() {
    title.dispose();
    topic.dispose();
    videoUrl.dispose();
    duration.dispose();
    notes.dispose();
    resourceTitle.dispose();
    resourceUrl.dispose();
  }
}

class _QuestionDraft {
  _QuestionDraft() : options = List.generate(4, (_) => TextEditingController());
  final prompt = TextEditingController();
  final List<TextEditingController> options;
  final explanation = TextEditingController();
  String? sourceQuestionId;
  int correctIndex = 0;

  factory _QuestionDraft.fromValues({
    required String prompt,
    required List<String> options,
    required int correctIndex,
    required String explanation,
    String? sourceQuestionId,
  }) {
    final question = _QuestionDraft();
    question.prompt.text = prompt;
    question.explanation.text = explanation;
    question.correctIndex = correctIndex;
    question.sourceQuestionId = sourceQuestionId;
    for (var index = 0;
        index < question.options.length && index < options.length;
        index++) {
      question.options[index].text = options[index];
    }
    return question;
  }

  factory _QuestionDraft.fromQuestion(Question source) {
    final answer = source.correctOption?.trim().toUpperCase() ?? 'A';
    final correctIndex = int.tryParse(answer) ??
        (answer.isNotEmpty ? answer.codeUnitAt(0) - 65 : 0);
    return _QuestionDraft.fromValues(
      prompt: source.questionText,
      options: source.options,
      correctIndex: correctIndex.clamp(0, 3),
      explanation: source.explanation ?? '',
      sourceQuestionId: source.id,
    );
  }

  bool get hasContent =>
      prompt.text.trim().isNotEmpty ||
      explanation.text.trim().isNotEmpty ||
      options.any((option) => option.text.trim().isNotEmpty);

  factory _QuestionDraft.fromJson(Map<String, dynamic> json) {
    final question = _QuestionDraft();
    question.prompt.text = json['prompt']?.toString() ?? '';
    question.explanation.text = json['explanation']?.toString() ?? '';
    final options = (json['options'] as List? ?? const [])
        .map((value) => value.toString())
        .toList();
    for (var index = 0;
        index < question.options.length && index < options.length;
        index++) {
      question.options[index].text = options[index];
    }
    question.correctIndex =
        int.tryParse(json['correctIndex']?.toString() ?? '') ?? 0;
    return question;
  }

  Map<String, dynamic> toJson() => {
        'prompt': prompt.text.trim(),
        'options': options.map((option) => option.text.trim()).toList(),
        'correctIndex': correctIndex,
        'explanation': explanation.text.trim(),
      };

  void dispose() {
    prompt.dispose();
    explanation.dispose();
    for (final option in options) {
      option.dispose();
    }
  }
}

class _QuestionBankPickerDialog extends StatefulWidget {
  const _QuestionBankPickerDialog({
    required this.topics,
    required this.alreadyAddedIds,
  });

  final List<TopicNode> topics;
  final Set<String> alreadyAddedIds;

  @override
  State<_QuestionBankPickerDialog> createState() =>
      _QuestionBankPickerDialogState();
}

class _QuestionBankPickerDialogState extends State<_QuestionBankPickerDialog> {
  String? _topicId;
  String _query = '';
  bool _loading = true;
  List<Question> _questions = [];
  final _selectedIds = <String>{};

  @override
  void initState() {
    super.initState();
    _topicId = widget.topics.first.id;
    _loadQuestions(_topicId!);
  }

  Future<void> _loadQuestions(String topicId) async {
    setState(() {
      _topicId = topicId;
      _loading = true;
      _questions = [];
      _selectedIds.clear();
    });
    final questions = await QuestionService(apiClient).list(topicId: topicId);
    if (mounted && _topicId == topicId) {
      setState(() {
        _questions = questions;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final filteredQuestions = _questions.where((question) {
      final searchable = [
        question.questionText,
        question.topicName ?? '',
        question.examType ?? '',
        question.questionSet ?? '',
        ...question.previousYears,
      ].join(' ').toLowerCase();
      return searchable.contains(query);
    }).toList();

    return AlertDialog(
      title: const Text('Question Bank থেকে MCQ নিন'),
      content: SizedBox(
        width: 680,
        height: 520,
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              value: _topicId,
              decoration: const InputDecoration(
                labelText: 'বিষয় / টপিক',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: [
                for (final topic in widget.topics)
                  DropdownMenuItem(value: topic.id, child: Text(topic.name)),
              ],
              onChanged: (value) {
                if (value != null && value != _topicId) {
                  _loadQuestions(value);
                }
              },
            ),
            const SizedBox(height: 10),
            TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: 'প্রশ্ন, সেট, exam type বা বছর খুঁজুন',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : filteredQuestions.isEmpty
                      ? const Center(child: Text('কোনো MCQ পাওয়া যায়নি।'))
                      : ListView.builder(
                          itemCount: filteredQuestions.length,
                          itemBuilder: (context, index) {
                            final question = filteredQuestions[index];
                            final alreadyAdded = widget.alreadyAddedIds
                                .contains(question.id);
                            final selected = _selectedIds.contains(question.id);
                            final metadata = [
                              question.difficultyLevel,
                              if (question.examType?.isNotEmpty ?? false)
                                question.examType!,
                              if (question.questionSet?.isNotEmpty ?? false)
                                question.questionSet!,
                              ...question.previousYears,
                            ].join(' • ');
                            return CheckboxListTile(
                              value: alreadyAdded || selected,
                              onChanged: alreadyAdded
                                  ? null
                                  : (value) => setState(() {
                                        if (value == true) {
                                          _selectedIds.add(question.id);
                                        } else {
                                          _selectedIds.remove(question.id);
                                        }
                                      }),
                              title: Text(question.questionText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis),
                              subtitle: Text(alreadyAdded
                                  ? 'আগেই এই module-এ যোগ করা হয়েছে'
                                  : metadata),
                              controlAffinity: ListTileControlAffinity.leading,
                              dense: true,
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল')),
        FilledButton.icon(
          onPressed: _selectedIds.isEmpty
              ? null
              : () => Navigator.pop(
                    context,
                    _questions
                        .where((question) => _selectedIds.contains(question.id))
                        .toList(),
                  ),
          icon: const Icon(Icons.playlist_add),
          label: Text('${_selectedIds.length}টি যোগ করুন'),
        ),
      ],
    );
  }
}
