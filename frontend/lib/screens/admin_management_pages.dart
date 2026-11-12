import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import 'admin_exam_form.dart';
import 'admin_question_bank.dart';
import 'admin_question_form.dart';
import 'admin_topics.dart';

class AdminSectionShell extends StatelessWidget {
  const AdminSectionShell(
      {required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: Text(title)),
      body: child,
    );
  }
}

class AdminExamManagementPage extends ConsumerWidget {
  const AdminExamManagementPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topics = ref.watch(topicsProvider);
    return AdminSectionShell(
      title: 'পরীক্ষা পরিচালনা',
      child: topics.when(
        data: (rows) => AdminExamForm(
          topics: rows,
          onCreated: () {},
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _AdminError(message: error.toString()),
      ),
    );
  }
}

class AdminQuestionBankPage extends ConsumerWidget {
  const AdminQuestionBankPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topics = ref.watch(topicsProvider);
    return AdminSectionShell(
      title: 'Question Bank পরিচালনা',
      child: topics.when(
        data: (rows) => AdminQuestionBank(topics: rows),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _AdminError(message: error.toString()),
      ),
    );
  }
}

class AdminResultsPage extends ConsumerStatefulWidget {
  const AdminResultsPage({super.key});

  @override
  ConsumerState<AdminResultsPage> createState() => _AdminResultsPageState();
}

class _AdminResultsPageState extends ConsumerState<AdminResultsPage> {
  String? _examId;
  late Future<List<Exam>> _exams;
  late Future<List<Map<String, dynamic>>> _results;

  @override
  void initState() {
    super.initState();
    _exams = ExamService(apiClient).list();
    _results = ExamService(apiClient).adminResults();
  }

  void _filter(String? value) {
    setState(() {
      _examId = value;
      _results = ExamService(apiClient).adminResults(examId: value);
    });
  }

  Future<void> _edit(Map<String, dynamic> row) async {
    final score = TextEditingController(text: row['score'].toString());
    final correct =
        TextEditingController(text: row['correct_count'].toString());
    final wrong = TextEditingController(text: row['wrong_count'].toString());
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Exam result edit'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: score,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Score')),
          TextField(
              controller: correct,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Correct count')),
          TextField(
              controller: wrong,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Wrong count')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    final parsedScore = double.tryParse(score.text.trim());
    final parsedCorrectCount = int.tryParse(correct.text.trim());
    final parsedWrongCount = int.tryParse(wrong.text.trim());
    if (parsedScore == null ||
        parsedScore < 0 ||
        parsedCorrectCount == null ||
        parsedCorrectCount < 0 ||
        parsedWrongCount == null ||
        parsedWrongCount < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Score ও answer count সঠিকভাবে দিন')),
      );
      return;
    }
    await ExamService(apiClient).updateAdminResult(
      attemptId: row['id'] as String,
      score: parsedScore,
      correctCount: parsedCorrectCount,
      wrongCount: parsedWrongCount,
    );
    setState(
        () => _results = ExamService(apiClient).adminResults(examId: _examId));
  }

  @override
  Widget build(BuildContext context) {
    return AdminSectionShell(
      title: 'Exam Result Manage & Edit',
      child: Column(children: [
        FutureBuilder<List<Exam>>(
          future: _exams,
          builder: (context, snapshot) => Padding(
            padding: const EdgeInsets.all(12),
            child: DropdownButtonFormField<String?>(
              value: _examId,
              decoration: const InputDecoration(labelText: 'Filter by exam'),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('All exams')),
                ...((snapshot.data ?? const <Exam>[]).map((exam) =>
                    DropdownMenuItem<String?>(
                        value: exam.id, child: Text(exam.title)))),
              ],
              onChanged: _filter,
            ),
          ),
        ),
        Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _results,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting)
              return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError)
              return _AdminError(message: snapshot.error.toString());
            final rows = snapshot.data ?? const [];
            if (rows.isEmpty)
              return const _EmptyAdminState(
                  text: 'কোনো exam result পাওয়া যায়নি।');
            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                return Card(
                    child: ListTile(
                  title: Text(
                      '${row['display_name'] ?? row['phone_number'] ?? 'Guest'} • ${row['exam_title']}'),
                  subtitle: Text(
                      'Score: ${row['score']}  |  Correct: ${row['correct_count']}  |  Wrong: ${row['wrong_count']}'),
                  trailing: IconButton(
                      tooltip: 'Edit result',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _edit(row)),
                ));
              },
            );
          },
        )),
      ]),
    );
  }
}

class AdminMediaPage extends StatefulWidget {
  const AdminMediaPage({super.key});

  @override
  State<AdminMediaPage> createState() => _AdminMediaPageState();
}

class _AdminMediaPageState extends State<AdminMediaPage> {
  final _titleController = TextEditingController();
  final _imageController = TextEditingController();
  final _captionController = TextEditingController();
  final _items = <String>[];

  @override
  void dispose() {
    _titleController.dispose();
    _imageController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  void _share() {
    if (_titleController.text.trim().isEmpty ||
        _imageController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('শিরোনাম ও ছবির লিংক দিন')),
      );
      return;
    }
    setState(() {
      _items.insert(0,
          '${_titleController.text.trim()}|${_imageController.text.trim()}|${_captionController.text.trim()}');
      _titleController.clear();
      _imageController.clear();
      _captionController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminSectionShell(
      title: 'Photo & Share',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _AdminIntro(
              icon: Icons.photo_library,
              text: 'ছবি, banner এবং announcement media share করুন।'),
          TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'শিরোনাম')),
          const SizedBox(height: 12),
          TextField(
              controller: _imageController,
              decoration: const InputDecoration(labelText: 'ছবির URL')),
          const SizedBox(height: 12),
          TextField(
              controller: _captionController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Caption')),
          const SizedBox(height: 16),
          FilledButton.icon(
              onPressed: _share,
              icon: const Icon(Icons.share),
              label: const Text('Share করুন')),
          const SizedBox(height: 24),
          _AdminListTitle(title: 'Shared items', count: _items.length),
          if (_items.isEmpty)
            const _EmptyAdminState(text: 'এখনো কোনো media share করা হয়নি।'),
          for (final item in _items)
            Card(
              child: ListTile(
                leading: const Icon(Icons.image_outlined),
                title: Text(item.split('|')[0]),
                subtitle: Text(item.split('|').length > 2
                    ? item.split('|')[2]
                    : item.split('|')[1]),
                trailing: IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() => _items.remove(item)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class AdminMcqPage extends ConsumerWidget {
  const AdminMcqPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topics = ref.watch(topicsProvider);
    return AdminSectionShell(
      title: 'সব MCQ পরিচালনা',
      child: topics.when(
        data: (rows) => DefaultTabController(
          length: 3,
          child: Column(
            children: [
              const TabBar(tabs: [
                Tab(icon: Icon(Icons.list_alt), text: 'MCQ তালিকা'),
                Tab(icon: Icon(Icons.add_circle_outline), text: 'নতুন MCQ'),
                Tab(icon: Icon(Icons.account_tree), text: 'বিষয়সমূহ'),
              ]),
              Expanded(
                child: TabBarView(children: [
                  _McqListPanel(topics: rows),
                  AdminQuestionForm(topics: rows),
                  TopicsPanel(
                      topics: rows,
                      notifier: ref.read(topicsNotifierProvider.notifier)),
                ]),
              ),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _AdminError(message: error.toString()),
      ),
    );
  }
}

class _McqListPanel extends ConsumerStatefulWidget {
  const _McqListPanel({required this.topics});

  final List<TopicNode> topics;

  @override
  ConsumerState<_McqListPanel> createState() => _McqListPanelState();
}

class _McqListPanelState extends ConsumerState<_McqListPanel> {
  String? _selectedTopicId;

  List<({TopicNode topic, int depth})> _flattenTopics() {
    final result = <({TopicNode topic, int depth})>[];

    void walk(List<TopicNode> topics, int depth) {
      for (final topic in topics) {
        result.add((topic: topic, depth: depth));
        walk(topic.children, depth + 1);
      }
    }

    walk(widget.topics, 0);
    return result;
  }

  Set<String> _topicIdsIncludingChildren(TopicNode topic) {
    final ids = <String>{topic.id};
    for (final child in topic.children) {
      ids.addAll(_topicIdsIncludingChildren(child));
    }
    return ids;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: QuestionService(apiClient).list(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _AdminError(message: snapshot.error.toString());
        }
        final allRows = snapshot.data ?? const [];
        final topicRows = _flattenTopics();
        final selectedTopic = _selectedTopicId == null
            ? null
            : topicRows
                .where((row) => row.topic.id == _selectedTopicId)
                .firstOrNull
                ?.topic;
        final selectedIds = selectedTopic == null
            ? null
            : _topicIdsIncludingChildren(selectedTopic);
        final rows = selectedIds == null
            ? allRows
            : allRows
                .where((question) => selectedIds.contains(question.topicId))
                .toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: DropdownButtonFormField<String?>(
                value: _selectedTopicId,
                decoration: const InputDecoration(
                  labelText: 'বিষয় অনুযায়ী MCQ filter করুন',
                  prefixIcon: Icon(Icons.filter_list),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                      value: null, child: Text('সব বিষয়')),
                  for (final row in topicRows)
                    DropdownMenuItem<String?>(
                      value: row.topic.id,
                      child: Text('${'  ' * row.depth}${row.topic.name}'),
                    ),
                ],
                onChanged: (value) => setState(() => _selectedTopicId = value),
              ),
            ),
            Expanded(
              child: rows.isEmpty
                  ? const Center(child: Text('এই বিষয়ে কোনো MCQ পাওয়া যায়নি।'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: rows.length,
                      itemBuilder: (context, index) => Card(
                        child: ListTile(
                          leading: CircleAvatar(child: Text('${index + 1}')),
                          title: Text(rows[index].questionText,
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                              'সঠিক উত্তর: ${rows[index].correctOption ?? '-'}'),
                          trailing: const Icon(Icons.edit_outlined),
                        ),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class AdminNotificationsPage extends StatefulWidget {
  const AdminNotificationsPage({super.key});

  @override
  State<AdminNotificationsPage> createState() => _AdminNotificationsPageState();
}

class _AdminNotificationsPageState extends State<AdminNotificationsPage> {
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();
  final _items = <AppNotification>[];
  bool _isLoading = true;
  bool _isPublishing = false;
  String? _errorMessage;

  NotificationService get _notificationService =>
      NotificationService(apiClient);

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    try {
      final items = await _notificationService.list();
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(items);
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = error.toString();
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (_isPublishing ||
        _titleController.text.trim().isEmpty ||
        _messageController.text.trim().isEmpty) return;
    final title = _titleController.text.trim();
    final message = _messageController.text.trim();
    setState(() => _isPublishing = true);
    try {
      final item =
          await _notificationService.create(title: title, message: message);
      if (!mounted) return;
      setState(() {
        _items.insert(0, item);
        _titleController.clear();
        _messageController.clear();
        _errorMessage = null;
      });
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isPublishing = false);
    }
  }

  Future<void> _removeItem(AppNotification item) async {
    try {
      await _notificationService.remove(item.id);
      if (mounted) setState(() => _items.remove(item));
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminSectionShell(
      title: 'Notification পরিচালনা',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _AdminIntro(
              icon: Icons.notifications_active,
              text: 'শিক্ষার্থীদের জন্য notice ও notification publish করুন।'),
          if (_errorMessage != null) ...[
            Text(_errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 12),
          ],
          TextField(
              controller: _titleController,
              decoration:
                  const InputDecoration(labelText: 'Notification title')),
          const SizedBox(height: 12),
          TextField(
              controller: _messageController,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Message')),
          const SizedBox(height: 16),
          FilledButton.icon(
              onPressed: _isPublishing ? null : _publish,
              icon: const Icon(Icons.send),
              label: const Text('Publish notification')),
          const SizedBox(height: 24),
          _AdminListTitle(
              title: 'Published notifications', count: _items.length),
          if (_isLoading) const Center(child: CircularProgressIndicator()),
          if (!_isLoading && _items.isEmpty)
            const _EmptyAdminState(
                text: 'এখনো কোনো notification publish করা হয়নি।'),
          for (final item in _items)
            Card(
              child: ListTile(
                leading: const Icon(Icons.notifications_none),
                title: Text(item.title),
                subtitle: Text(item.message),
                trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _removeItem(item)),
              ),
            ),
        ],
      ),
    );
  }
}

class AdminMaterialsPage extends StatefulWidget {
  const AdminMaterialsPage({super.key});

  @override
  State<AdminMaterialsPage> createState() => _AdminMaterialsPageState();
}

class _AdminMaterialsPageState extends State<AdminMaterialsPage> {
  final _titleController = TextEditingController();
  final _urlController = TextEditingController();
  String _type = 'Book';
  final _items = <String>[];

  @override
  void dispose() {
    _titleController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _addMaterial() {
    if (_titleController.text.trim().isEmpty ||
        _urlController.text.trim().isEmpty) return;
    setState(() {
      _items.insert(0,
          '$_type|${_titleController.text.trim()}|${_urlController.text.trim()}');
      _titleController.clear();
      _urlController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminSectionShell(
      title: 'Books, PDF & Materials',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _AdminIntro(
              icon: Icons.menu_book,
              text: 'Book, PDF এবং study material-এর link manage করুন।'),
          DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(labelText: 'Material type'),
              items: const ['Book', 'PDF', 'Video', 'Note']
                  .map((type) =>
                      DropdownMenuItem(value: type, child: Text(type)))
                  .toList(),
              onChanged: (value) => setState(() => _type = value ?? _type)),
          const SizedBox(height: 12),
          TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Material title')),
          const SizedBox(height: 12),
          TextField(
              controller: _urlController,
              decoration: const InputDecoration(labelText: 'File or link URL')),
          const SizedBox(height: 16),
          FilledButton.icon(
              onPressed: _addMaterial,
              icon: const Icon(Icons.add_link),
              label: const Text('Add material')),
          const SizedBox(height: 24),
          _AdminListTitle(title: 'Materials', count: _items.length),
          if (_items.isEmpty)
            const _EmptyAdminState(text: 'এখনো কোনো material যোগ করা হয়নি।'),
          for (final item in _items)
            Card(
              child: ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(item.split('|')[1]),
                subtitle: Text('${item.split('|')[0]} • ${item.split('|')[2]}'),
                trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => setState(() => _items.remove(item))),
              ),
            ),
        ],
      ),
    );
  }
}

class AdminPublicationPage extends StatefulWidget {
  const AdminPublicationPage({super.key});

  @override
  State<AdminPublicationPage> createState() => _AdminPublicationPageState();
}

class _AdminPublicationPageState extends State<AdminPublicationPage> {
  final _titleController = TextEditingController();
  final _summaryController = TextEditingController();
  final _contentController = TextEditingController();
  final _websiteController = TextEditingController();
  final _applyController = TextEditingController();
  String _type = 'job';
  DateTime _publishedAt = DateTime.now();
  Uint8List? _pdfBytes;
  String? _pdfName;
  Uint8List? _featureImageBytes;
  String? _featureImageName;
  final _imageBytes = <Uint8List>[];
  final _imageNames = <String>[];
  bool _isSaving = false;
  String? _errorMessage;
  final _items = <PublicationItem>[];

  @override
  void initState() {
    super.initState();
    PublicationService(apiClient).list().then((value) {
      if (mounted) setState(() => _items.addAll(value));
    }).catchError((Object error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _summaryController.dispose();
    _contentController.dispose();
    _websiteController.dispose();
    _applyController.dispose();
    super.dispose();
  }

  Future<void> _pickPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
    );
    final files = result?.files;
    final file = files == null || files.isEmpty ? null : files.first;
    if (file == null || file.bytes == null) return;
    setState(() {
      _pdfBytes = file.bytes;
      _pdfName = file.name;
    });
  }

  Future<void> _pickImages() async {
    final remaining = 10 - _imageBytes.length -
        (_featureImageBytes == null ? 0 : 1);
    if (remaining <= 0) {
      setState(() => _errorMessage = 'সর্বোচ্চ ১০টি ছবি যোগ করা যাবে।');
      return;
    }
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png'],
      allowMultiple: true,
      withData: true,
    );
    if (!mounted || result == null) return;
    final selected = result.files.take(remaining).toList();
    final oversized = selected.any((file) => file.size > 8 * 1024 * 1024);
    if (oversized) {
      setState(() => _errorMessage = 'প্রতিটি ছবি ৮ MB-এর মধ্যে হতে হবে।');
      return;
    }
    setState(() {
      _errorMessage = null;
      for (final file in selected) {
        if (file.bytes == null) continue;
        _imageNames.add(file.name);
        _imageBytes.add(file.bytes!);
      }
    });
  }

  Future<void> _pickFeatureImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png'],
      withData: true,
    );
    final files = result?.files;
    final file = files == null || files.isEmpty ? null : files.first;
    if (!mounted || file == null || file.bytes == null) return;
    if (file.size > 8 * 1024 * 1024) {
      setState(() => _errorMessage = 'Feature image ৮ MB-এর মধ্যে হতে হবে।');
      return;
    }
    if (_featureImageBytes == null && _imageBytes.length >= 10) {
      setState(() => _errorMessage = 'সর্বোচ্চ ১০টি ছবি যোগ করা যাবে।');
      return;
    }
    setState(() {
      _errorMessage = null;
      _featureImageBytes = file.bytes;
      _featureImageName = file.name;
    });
  }

  bool _isValidOptionalUrl(String value) {
    if (value.trim().isEmpty) return true;
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
        uri.hasAuthority &&
        (uri.scheme == 'https' || uri.scheme == 'http');
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final summary = _summaryController.text.trim();
    final content = _contentController.text.trim();
    final pdfBytes = _pdfBytes;
    final pdfName = _pdfName;
    if (title.isEmpty || summary.isEmpty || content.isEmpty) {
      setState(() => _errorMessage =
        'শিরোনাম, সংক্ষিপ্ত বর্ণনা ও বিস্তারিত লেখা আবশ্যক।');
      return;
    }
    if (!_isValidOptionalUrl(_websiteController.text) ||
        !_isValidOptionalUrl(_applyController.text)) {
      setState(() => _errorMessage = 'Website ও Apply link সঠিক URL হতে হবে।');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final item = await PublicationService(apiClient).create(
        type: _type,
        title: title,
        summary: summary,
        content: content,
        websiteUrl: _websiteController.text.trim(),
        applyUrl: _applyController.text.trim(),
        publishedAt: _publishedAt,
        pdfName: pdfName,
        pdfBytes: pdfBytes,
        featureImageName: _featureImageName,
        featureImageBytes: _featureImageBytes,
        imageNames: _imageNames,
        imageBytes: _imageBytes,
      );
      if (!mounted) return;
      setState(() {
        _items.insert(0, item);
        _titleController.clear();
        _summaryController.clear();
        _contentController.clear();
        _websiteController.clear();
        _applyController.clear();
        _pdfBytes = null;
        _pdfName = null;
        _featureImageBytes = null;
        _featureImageName = null;
        _imageBytes.clear();
        _imageNames.clear();
        _publishedAt = DateTime.now();
      });
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _remove(PublicationItem item) async {
    try {
      await PublicationService(apiClient).remove(item.id);
      if (mounted)
        setState(() => _items.removeWhere((entry) => entry.id == item.id));
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminSectionShell(
      title: 'চাকরি / রুটিন / ফলাফল',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _AdminIntro(
            icon: Icons.description_outlined,
            text:
              'বিস্তারিত লেখা ও feature image দিয়ে চাকরির বিজ্ঞপ্তি, রুটিন বা ফলাফল প্রকাশ করুন। PDF, অতিরিক্ত ছবি, Apply link ও website ঐচ্ছিক।',
          ),
          if (_errorMessage != null) ...[
            Text(_errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 12),
          ],
          DropdownButtonFormField<String>(
            value: _type,
            decoration: const InputDecoration(labelText: 'প্রকাশনার ধরন'),
            items: const [
              DropdownMenuItem(value: 'job', child: Text('চাকরির বিজ্ঞপ্তি')),
              DropdownMenuItem(value: 'routine', child: Text('পরীক্ষার রুটিন')),
              DropdownMenuItem(value: 'result', child: Text('ফলাফল')),
            ],
            onChanged: (value) => setState(() => _type = value ?? _type),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(labelText: 'শিরোনাম'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _summaryController,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'সংক্ষিপ্ত বর্ণনা'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _contentController,
            minLines: 5,
            maxLines: 12,
            decoration: const InputDecoration(
              labelText: 'বিস্তারিত লেখা',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _websiteController,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'প্রতিষ্ঠানের Website (ঐচ্ছিক)',
              hintText: 'https://example.com',
              prefixIcon: Icon(Icons.language),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _applyController,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Apply link (ঐচ্ছিক)',
              hintText: 'https://example.com/apply',
              prefixIcon: Icon(Icons.open_in_new),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _isSaving ? null : _pickFeatureImage,
            icon: const Icon(Icons.image_outlined),
            label: Text(_featureImageName ?? 'Feature image নির্বাচন করুন (ঐচ্ছিক)'),
          ),
          if (_featureImageName != null)
            Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: const Icon(Icons.star_outline, size: 18),
                label: Text(_featureImageName!),
                onDeleted: _isSaving
                    ? null
                    : () => setState(() {
                          _featureImageBytes = null;
                          _featureImageName = null;
                        }),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _isSaving ? null : _pickImages,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(
              'অতিরিক্ত ছবি যোগ করুন (${_imageBytes.length}/${10 - (_featureImageBytes == null ? 0 : 1)})',
            ),
          ),
          if (_imageNames.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (var index = 0; index < _imageNames.length; index++)
                  InputChip(
                    avatar: const Icon(Icons.image_outlined, size: 18),
                    label: Text(_imageNames[index]),
                    onDeleted: _isSaving
                        ? null
                        : () => setState(() {
                              _imageNames.removeAt(index);
                              _imageBytes.removeAt(index);
                            }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _isSaving ? null : _pickPdf,
            icon: const Icon(Icons.attach_file),
            label: Text(_pdfName ?? 'PDF নির্বাচন করুন (ঐচ্ছিক, সর্বোচ্চ ২০ MB)'),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _publishedAt,
                firstDate: DateTime(2023),
                lastDate: DateTime(2035),
              );
              if (picked != null) setState(() => _publishedAt = picked);
            },
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'প্রকাশের তারিখ',
                suffixIcon: Icon(Icons.calendar_today_outlined),
              ),
              child: Text(
                  '${_publishedAt.day}/${_publishedAt.month}/${_publishedAt.year}'),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _isSaving ? null : _save,
            icon: const Icon(Icons.upload_file_outlined),
            label: Text(_isSaving ? 'আপলোড হচ্ছে...' : 'প্রকাশ করুন'),
          ),
          const SizedBox(height: 24),
          _AdminListTitle(title: 'Published items', count: _items.length),
          if (_items.isEmpty)
            const _EmptyAdminState(text: 'এখনো কোনো প্রকাশনা নেই।')
          else
            for (final item in _items)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: Text(item.title),
                  subtitle: Text('${item.typeLabel} • ${item.summary}'),
                  trailing: Wrap(
                    spacing: 0,
                    children: [
                      IconButton(
                        tooltip: 'প্রিভিউ দেখুন',
                        icon: const Icon(Icons.open_in_new),
                        onPressed: () =>
                            context.push('/publications/${item.id}'),
                      ),
                      IconButton(
                        tooltip: 'মুছে ফেলুন',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _remove(item),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _AdminIntro extends StatelessWidget {
  const _AdminIntro({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text))
        ]),
      );
}

class _AdminListTitle extends StatelessWidget {
  const _AdminListTitle({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        Text('$count')
      ]);
}

class _EmptyAdminState extends StatelessWidget {
  const _EmptyAdminState({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(child: Text(text)));
}

class _AdminError extends StatelessWidget {
  const _AdminError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
      child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text('লোড করা যায়নি: $message')));
}
