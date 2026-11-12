import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';

class BookEditorScreen extends StatefulWidget {
  const BookEditorScreen({super.key, this.bookId});

  final String? bookId;

  @override
  State<BookEditorScreen> createState() => _BookEditorScreenState();
}

class _BookEditorScreenState extends State<BookEditorScreen> {
  final _title = TextEditingController();
  final _subtitle = TextEditingController();
  final _brandHeader = TextEditingController(text: 'CUSTOM');
  final _imagePicker = ImagePicker();
  List<TopicNode> _topics = const [];
  List<Map<String, dynamic>> _pages = [
    {'blocks': <Map<String, dynamic>>[]},
  ];
  String? _topicId;
  String _bookType = 'book';
  String? _logoDataUrl;
  bool _isPublished = false;
  bool _loading = true;
  bool _saving = false;
  int _pageIndex = 0;
  String? _error;

  List<Map<String, dynamic>> get _blocks =>
      _pages[_pageIndex]['blocks'] as List<Map<String, dynamic>>;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    _brandHeader.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _topics = await TopicService(apiClient).getTree();
      if (widget.bookId != null) {
        final book = await BookService(apiClient).getAdmin(widget.bookId!);
        _title.text = book.title;
        _subtitle.text = book.subtitle;
        _brandHeader.text = book.brandHeader;
        _topicId = book.topicId;
        _bookType = book.bookType;
        _logoDataUrl = book.logoDataUrl;
        _isPublished = book.isPublished;
        final pages = book.content['pages'];
        if (pages is List && pages.isNotEmpty) {
          _pages = pages.map((page) {
            final rawBlocks = (page as Map)['blocks'];
            return <String, dynamic>{
              'blocks': rawBlocks is List
                  ? rawBlocks
                      .map((block) => Map<String, dynamic>.from(block as Map))
                      .toList()
                  : <Map<String, dynamic>>[],
            };
          }).toList();
        }
      }
    } catch (error) {
      _error = error.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<TopicNode> _flattenTopics([List<TopicNode>? source]) => [
        for (final topic in source ?? _topics) ...[
          topic,
          ..._flattenTopics(topic.children),
        ],
      ];

  Future<void> _pickLogo() async {
    final file = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 65,
      maxWidth: 700,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 1024 * 1024) {
      _showMessage('Logo ১ MB-এর মধ্যে রাখুন।');
      return;
    }
    setState(() => _logoDataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}');
  }

  Future<void> _addImage() async {
    final file = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 65,
      maxWidth: 1200,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 1600 * 1024) {
      _showMessage('ছবিটি ১.৫ MB-এর মধ্যে রাখুন।');
      return;
    }
    setState(() => _blocks.add({
          'type': 'image',
          'data_url': 'data:image/jpeg;base64,${base64Encode(bytes)}',
          'caption': '',
        }));
  }

  void _addText() => setState(() => _blocks.add({
        'type': 'text',
        'style': 'body',
      'font_size': 14.0,
      'bold': false,
      'italic': false,
      'alignment': 'left',
        'text': '',
      }));

  Future<void> _addQuestions({int? blockIndex}) async {
    final block = blockIndex == null ? null : _blocks[blockIndex];
    final questionType = block?['type'] as String? ?? 'mcq';
    final current = ((block?['questions'] as List<dynamic>? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList());
    final result = await showDialog<_QuestionPickerResult>(
      context: context,
      builder: (context) => _QuestionPickerDialog(
        initialType: questionType,
        initialQuestions: current,
        topics: _topics,
        initialShowAnswers: block?['show_answers'] as bool? ?? false,
        initialShowExplanations:
            block?['show_explanations'] as bool? ?? false,
        initialStartNumber: (block?['start_number'] as num?)?.toInt(),
      ),
    );
    if (result == null || result.questions.isEmpty || !mounted) return;
    setState(() {
      if (blockIndex == null) {
        _blocks.add({
          'type': result.type,
          'questions': result.questions,
          'show_answers': result.showAnswers,
          'show_explanations': result.showExplanations,
          if (result.startNumber != null) 'start_number': result.startNumber,
        });
      } else {
        _blocks[blockIndex]
          ..['type'] = result.type
          ..['questions'] = result.questions
          ..['show_answers'] = result.showAnswers
          ..['show_explanations'] = result.showExplanations
          ..['start_number'] = result.startNumber;
      }
    });
  }

  Future<void> _save({required bool publish}) async {
    final title = _title.text.trim();
    if (title.isEmpty || _topicId == null) {
      _showMessage('শিরোনাম ও topic নির্বাচন করুন।');
      return;
    }
    if (publish && !_pages.any((page) => (page['blocks'] as List).isNotEmpty)) {
      _showMessage('প্রকাশের আগে অন্তত একটি content block যোগ করুন।');
      return;
    }

    final document = BookDocument(
      id: widget.bookId,
      title: title,
      subtitle: _subtitle.text.trim(),
      bookType: _bookType,
      topicId: _topicId!,
      brandHeader: _brandHeader.text.trim().isEmpty
          ? 'CUSTOM'
          : _brandHeader.text.trim(),
      logoDataUrl: _logoDataUrl,
      content: {'pages': _pages},
      isPublished: publish,
    );
    if (utf8.encode(jsonEncode(document.toJson())).length > 7 * 1024 * 1024) {
      _showMessage('ছবি কমিয়ে বইটি ৭ MB-এর মধ্যে রাখুন।');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (document.id == null) {
        await BookService(apiClient).create(document);
      } else {
        await BookService(apiClient).update(document);
      }
      if (!mounted) return;
      _showMessage(publish ? 'বই প্রকাশিত হয়েছে।' : 'Draft সংরক্ষিত হয়েছে।');
      context.pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.bookId == null ? 'নতুন বই তৈরি' : 'বই সম্পাদনা'),
        actions: [
          IconButton(
            tooltip: 'Draft সংরক্ষণ',
            onPressed: _saving ? null : () => _save(publish: false),
            icon: const Icon(Icons.save_outlined),
          ),
          IconButton(
            tooltip: _isPublished ? 'আপডেট প্রকাশ করুন' : 'প্রকাশ করুন',
            onPressed: _saving ? null : () => _save(publish: true),
            icon: const Icon(Icons.publish_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                    children: [
                      _buildDocumentDetails(),
                      const SizedBox(height: 14),
                      _buildPageControls(),
                      const SizedBox(height: 10),
                      _buildToolbar(),
                      const SizedBox(height: 12),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      if (_blocks.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 48),
                          child: Center(
                            child: Text('এই page-এ text, MCQ বা ছবি যোগ করুন'),
                          ),
                        ),
                      for (var index = 0; index < _blocks.length; index++)
                        _buildBlock(index),
                    ],
                  ),
                ),
                _buildSaveBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentDetails() => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'বই / নোট / স্লাইডের নাম',
                  prefixIcon: Icon(Icons.title),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _subtitle,
                decoration: const InputDecoration(
                  labelText: 'Subtitle (ঐচ্ছিক)',
                  prefixIcon: Icon(Icons.short_text),
                ),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth > 640;
                  final topic = DropdownButtonFormField<String>(
                    value: _topicId,
                    decoration: const InputDecoration(labelText: 'Books topic'),
                    items: [
                      for (final item in _flattenTopics())
                        DropdownMenuItem(
                          value: item.id,
                          child: Text(item.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (value) => setState(() => _topicId = value),
                  );
                  final type = DropdownButtonFormField<String>(
                    value: _bookType,
                    decoration: const InputDecoration(labelText: 'ধরন'),
                    items: const [
                      DropdownMenuItem(value: 'book', child: Text('Book')),
                      DropdownMenuItem(value: 'notes', child: Text('Notes')),
                      DropdownMenuItem(value: 'slides', child: Text('Slides')),
                    ],
                    onChanged: (value) =>
                        setState(() => _bookType = value ?? 'book'),
                  );
                  if (!wide) {
                    return Column(children: [topic, const SizedBox(height: 10), type]);
                  }
                  return Row(
                    children: [
                      Expanded(child: topic),
                      const SizedBox(width: 12),
                      SizedBox(width: 220, child: type),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _brandHeader,
                        decoration: const InputDecoration(
                          labelText: 'কাস্টম হেডার',
                          prefixIcon: Icon(Icons.branding_watermark_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filledTonal(
                      tooltip: 'Logo যোগ করুন',
                      onPressed: _pickLogo,
                      icon: const Icon(Icons.upload_file),
                    ),
                    if (_logoDataUrl != null)
                      IconButton(
                        tooltip: 'Logo সরান',
                        onPressed: () => setState(() => _logoDataUrl = null),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
              ),
              if (_logoDataUrl != null) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Image.memory(
                    base64Decode(_logoDataUrl!.split(',').last),
                    height: 48,
                    fit: BoxFit.contain,
                  ),
                ),
              ],
            ],
          ),
        ),
      );

  Widget _buildPageControls() => Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var index = 0; index < _pages.length; index++) ...[
                    if (index > 0) const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text('Page ${index + 1}'),
                      selected: index == _pageIndex,
                      onSelected: (_) => setState(() => _pageIndex = index),
                    ),
                  ],
                ],
              ),
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'নতুন page',
            onPressed: () => setState(() {
              _pages.add({'blocks': <Map<String, dynamic>>[]});
              _pageIndex = _pages.length - 1;
            }),
            icon: const Icon(Icons.add),
          ),
          if (_pages.length > 1)
            IconButton(
              tooltip: 'এই page মুছুন',
              onPressed: () => setState(() {
                _pages.removeAt(_pageIndex);
                _pageIndex = _pageIndex.clamp(0, _pages.length - 1);
              }),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      );

  Widget _buildToolbar() => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.tonalIcon(
            onPressed: _addText,
            icon: const Icon(Icons.text_fields),
            label: const Text('Text'),
          ),
          FilledButton.tonalIcon(
            onPressed: () => _addQuestions(),
            icon: const Icon(Icons.quiz_outlined),
            label: const Text('প্রশ্ন যোগ'),
          ),
          FilledButton.tonalIcon(
            onPressed: _addImage,
            icon: const Icon(Icons.image_outlined),
            label: const Text('ছবি যোগ'),
          ),
        ],
      );

  Widget _buildBlock(int index) {
    final block = _blocks[index];
    final type = block['type'] as String? ?? 'text';
    return Card(
      key: ValueKey('block-$index-${block['type']}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(switch (type) {
                  'image' => Icons.image_outlined,
                  'mcq' => Icons.quiz_outlined,
                  'written' => Icons.edit_note_outlined,
                  _ => Icons.text_fields,
                }),
                const SizedBox(width: 8),
                Expanded(child: Text(_blockLabel(type))),
                IconButton(
                  tooltip: 'উপরে নিন',
                  onPressed: index == 0
                      ? null
                      : () => setState(() {
                            final item = _blocks.removeAt(index);
                            _blocks.insert(index - 1, item);
                          }),
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  tooltip: 'নিচে নিন',
                  onPressed: index == _blocks.length - 1
                      ? null
                      : () => setState(() {
                            final item = _blocks.removeAt(index);
                            _blocks.insert(index + 1, item);
                          }),
                  icon: const Icon(Icons.arrow_downward),
                ),
                IconButton(
                  tooltip: 'Block মুছুন',
                  onPressed: () => setState(() => _blocks.removeAt(index)),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (type == 'text') _buildTextBlock(block),
            if (type == 'image') _buildImageBlock(block),
            if (type == 'mcq') _buildMcqBlock(index, block),
            if (type == 'written') _buildWrittenBlock(index, block),
          ],
        ),
      ),
    );
  }

  Widget _buildTextBlock(Map<String, dynamic> block) => Column(
        children: [
          DropdownButtonFormField<String>(
            value: block['style'] as String? ?? 'body',
            decoration: const InputDecoration(labelText: 'Text style'),
            items: const [
              DropdownMenuItem(value: 'heading', child: Text('Heading')),
              DropdownMenuItem(value: 'body', child: Text('Paragraph')),
              DropdownMenuItem(value: 'bullet', child: Text('Bullet list')),
              DropdownMenuItem(value: 'quote', child: Text('Quote')),
            ],
            onChanged: (value) => setState(() => block['style'] = value ?? 'body'),
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 4,
            children: [
              IconButton.filledTonal(
                tooltip: 'Bold',
                style: IconButton.styleFrom(
                  backgroundColor: block['bold'] == true
                      ? Theme.of(context).colorScheme.secondaryContainer
                      : null,
                ),
                onPressed: () => setState(
                  () => block['bold'] = block['bold'] != true,
                ),
                icon: const Icon(Icons.format_bold),
              ),
              IconButton.filledTonal(
                tooltip: 'Italic',
                style: IconButton.styleFrom(
                  backgroundColor: block['italic'] == true
                      ? Theme.of(context).colorScheme.secondaryContainer
                      : null,
                ),
                onPressed: () => setState(
                  () => block['italic'] = block['italic'] != true,
                ),
                icon: const Icon(Icons.format_italic),
              ),
              for (final alignment in ['left', 'center', 'right'])
                IconButton.filledTonal(
                  tooltip: switch (alignment) {
                    'center' => 'Center align',
                    'right' => 'Right align',
                    _ => 'Left align',
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: block['alignment'] == alignment
                        ? Theme.of(context).colorScheme.secondaryContainer
                        : null,
                  ),
                  onPressed: () => setState(() => block['alignment'] = alignment),
                  icon: Icon(switch (alignment) {
                    'center' => Icons.format_align_center,
                    'right' => Icons.format_align_right,
                    _ => Icons.format_align_left,
                  }),
                ),
              SizedBox(
                width: 120,
                child: DropdownButtonFormField<double>(
                  value: (block['font_size'] as num?)?.toDouble() ?? 14,
                  decoration: const InputDecoration(labelText: 'Size'),
                  items: const [12.0, 14.0, 16.0, 18.0, 22.0, 26.0]
                      .map((size) => DropdownMenuItem(
                            value: size,
                            child: Text('${size.toInt()} pt'),
                          ))
                      .toList(),
                  onChanged: (value) =>
                      setState(() => block['font_size'] = value ?? 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: block['text'] as String? ?? '',
            minLines: 3,
            maxLines: 12,
            decoration: const InputDecoration(
              hintText: 'এখানে লিখুন…',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
            onChanged: (value) => block['text'] = value,
          ),
        ],
      );

  Widget _buildImageBlock(Map<String, dynamic> block) {
    final dataUrl = block['data_url'] as String? ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dataUrl.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: Image.memory(
              base64Decode(dataUrl.split(',').last),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Text('ছবিটি দেখা যাচ্ছে না'),
            ),
          ),
        TextFormField(
          initialValue: block['caption'] as String? ?? '',
          decoration: const InputDecoration(labelText: 'ছবির caption'),
          onChanged: (value) => block['caption'] = value,
        ),
      ],
    );
  }

  Widget _buildMcqBlock(int index, Map<String, dynamic> block) {
    final questions = block['questions'] as List<dynamic>? ?? const [];
    final previousPageCount = _pages.take(_pageIndex).fold<int>(
        0,
        (pageCount, page) => pageCount +
          (page['blocks'] as List<Map<String, dynamic>>)
            .where((item) => item['type'] == 'mcq')
            .fold<int>(
            0,
            (count, item) => count +
              ((item['questions'] as List<dynamic>?)?.length ?? 0),
            ),
      );
    final previousCount = previousPageCount +
      _blocks.take(index).where((item) => item['type'] == 'mcq').fold<int>(
          0,
          (count, item) =>
            count + ((item['questions'] as List<dynamic>?)?.length ?? 0),
        );
    final startNumber = (block['start_number'] as num?)?.toInt() ??
      previousCount + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: ValueKey('mcq-start-number-$index'),
          initialValue: block['start_number']?.toString() ?? '',
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'নম্বর শুরু করুন',
            helperText: 'খালি রাখলে আগের MCQ-এর পর থেকে চলবে',
            border: OutlineInputBorder(),
          ),
          onChanged: (value) => block['start_number'] = int.tryParse(value),
        ),
        const SizedBox(height: 8),
        for (final question in questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
                '${startNumber + questions.indexOf(question)}. ${(question as Map)['question_text'] ?? ''}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => _addQuestions(blockIndex: index),
          icon: const Icon(Icons.add),
          label: Text(questions.isEmpty ? 'MCQ নির্বাচন করুন' : 'MCQ বদলান'),
        ),
      ],
    );
  }

  Widget _buildWrittenBlock(int index, Map<String, dynamic> block) {
    final questions = block['questions'] as List<dynamic>? ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var questionIndex = 0;
            questionIndex < questions.length;
            questionIndex++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${questionIndex + 1}. ${(questions[questionIndex] as Map)['question_text'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (((questions[questionIndex] as Map)['stimulus']
                            ?.toString() ??
                        '')
                    .isNotEmpty)
                  Text(
                    'উদ্দীপক: ${(questions[questionIndex] as Map)['stimulus']}',
                  ),
                Text(
                  '${(questions[questionIndex] as Map)['marks'] ?? 10} নম্বর${(questions[questionIndex] as Map)['set_title']?.toString().isNotEmpty == true ? ' • ${(questions[questionIndex] as Map)['set_title']}' : ''}',
                  style: const TextStyle(color: Colors.black54, fontSize: 12),
                ),
                if (((questions[questionIndex] as Map)['model_answer']
                            ?.toString() ??
                        '')
                    .isNotEmpty)
                  Text(
                    'নমুনা উত্তর: ${(questions[questionIndex] as Map)['model_answer']}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black54),
                  ),
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => _addQuestions(blockIndex: index),
          icon: const Icon(Icons.add),
          label: Text(
              questions.isEmpty ? 'Written প্রশ্ন নির্বাচন করুন' : 'প্রশ্ন বদলান'),
        ),
      ],
    );
  }

  Widget _buildSaveBar() => Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE1E9E7))),
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _saving ? null : () => _save(publish: false),
                icon: const Icon(Icons.save_outlined),
                label: const Text('Draft সংরক্ষণ'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _saving ? null : () => _save(publish: true),
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.publish_outlined),
                label: const Text('প্রকাশ করুন'),
              ),
            ),
          ],
        ),
      );

  static String _blockLabel(String type) => switch (type) {
        'image' => 'ছবি',
        'mcq' => 'Database MCQ',
        'written' => 'Database Written',
        _ => 'Text block',
      };
}

class _QuestionPickerResult {
  const _QuestionPickerResult({
    required this.type,
    required this.questions,
    this.showAnswers = false,
    this.showExplanations = false,
    this.startNumber,
  });

  final String type;
  final List<Map<String, dynamic>> questions;
  final bool showAnswers;
  final bool showExplanations;
  final int? startNumber;
}

class _QuestionPickerData {
  const _QuestionPickerData({required this.mcqs, required this.written});

  final List<Question> mcqs;
  final List<WrittenQuestion> written;
}

class _QuestionPickerRow {
  const _QuestionPickerRow({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.searchText,
    required this.question,
  });

  final String id;
  final String title;
  final String subtitle;
  final String searchText;
  final Map<String, dynamic> question;
}

class _QuestionPickerDialog extends StatefulWidget {
  const _QuestionPickerDialog({
    required this.initialType,
    required this.initialQuestions,
    required this.topics,
    required this.initialShowAnswers,
    required this.initialShowExplanations,
    required this.initialStartNumber,
  });

  final String initialType;
  final List<Map<String, dynamic>> initialQuestions;
  final List<TopicNode> topics;
  final bool initialShowAnswers;
  final bool initialShowExplanations;
  final int? initialStartNumber;

  @override
  State<_QuestionPickerDialog> createState() => _QuestionPickerDialogState();
}

class _QuestionPickerDialogState extends State<_QuestionPickerDialog> {
  static const _allValue = '__all__';

  final _selected = <String, Map<String, dynamic>>{};
  final _manualRows = <_QuestionPickerRow>[];
  late final Future<_QuestionPickerData> _data;
  late String _questionType;
  late bool _showAnswers;
  late bool _showExplanations;
  int? _startNumber;
  String? _categoryId;
  String? _subcategoryId;
  String? _topicId;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _questionType = widget.initialType;
    _showAnswers = widget.initialShowAnswers;
    _showExplanations = widget.initialShowExplanations;
    _startNumber = widget.initialStartNumber;
    for (final question in widget.initialQuestions) {
      final id = question['id']?.toString() ?? '';
      if (id.isNotEmpty) _selected[id] = question;
    }
    _data = _loadData();
  }

  Future<_QuestionPickerData> _loadData() async {
    final mcqs = await QuestionService(apiClient).list();
    final written = await WrittenQuestionService(apiClient).list(
      includeChildren: true,
    );
    return _QuestionPickerData(mcqs: mcqs, written: written);
  }

  Map<String, dynamic> _mcqJson(Question question) => {
        'id': question.id,
      'topic_id': question.topicId,
        'topic_name': question.topicName ?? '',
        'question_text': question.questionText,
        'option_a': question.optionA,
        'option_b': question.optionB,
        'option_c': question.optionC,
        'option_d': question.optionD,
        'correct_option': question.correctOption ?? '',
        'explanation': question.explanation ?? '',
      };

  Map<String, dynamic> _writtenJson(WrittenQuestion question) => {
        'id': question.id,
      'topic_id': question.topicId,
        'topic_name': question.topicName ?? '',
        'question_text': question.questionText,
        'model_answer': question.modelAnswer,
        'marks': question.marks,
        'format': question.format,
        'stimulus': question.stimulus,
        'set_id': question.setId,
        'set_title': question.setTitle,
      };

  Future<void> _addManualMcq() async {
    var questionText = '';
    var optionA = '';
    var optionB = '';
    var optionC = '';
    var optionD = '';
    var correctOption = 'A';
    var explanation = '';
    final topicId = _topicId ?? _subcategoryId ?? _categoryId ?? '';
    final topicName = _findNode(topicId)?.name ?? '';
    final question = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('ম্যানুয়াল MCQ যোগ করুন'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    autofocus: true,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'প্রশ্ন',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) => setDialogState(() => questionText = value),
                  ),
                  for (final option in ['A', 'B', 'C', 'D']) ...[
                    const SizedBox(height: 8),
                    TextField(
                      decoration: InputDecoration(
                        labelText: 'Option $option',
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (value) => setDialogState(() {
                        if (option == 'A') optionA = value;
                        if (option == 'B') optionB = value;
                        if (option == 'C') optionC = value;
                        if (option == 'D') optionD = value;
                      }),
                    ),
                  ],
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: correctOption,
                    decoration: const InputDecoration(
                      labelText: 'সঠিক উত্তর',
                      border: OutlineInputBorder(),
                    ),
                    items: const ['A', 'B', 'C', 'D']
                        .map((option) => DropdownMenuItem(
                              value: option,
                              child: Text('Option $option'),
                            ))
                        .toList(),
                    onChanged: (value) => setDialogState(
                        () => correctOption = value ?? correctOption),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'ব্যাখ্যা (ঐচ্ছিক)',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) =>
                      setDialogState(() => explanation = value),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('বাতিল'),
            ),
            FilledButton(
              onPressed: questionText.trim().isEmpty ||
                      [optionA, optionB, optionC, optionD]
                          .any((option) => option.trim().isEmpty)
                  ? null
                  : () => Navigator.pop(context, {
                        'id': 'manual-${DateTime.now().microsecondsSinceEpoch}',
                        'topic_id': topicId,
                        'topic_name': topicName,
                        'question_text': questionText.trim(),
                        'option_a': optionA.trim(),
                        'option_b': optionB.trim(),
                        'option_c': optionC.trim(),
                        'option_d': optionD.trim(),
                        'correct_option': correctOption,
                        'explanation': explanation.trim(),
                        'manual': true,
                      }),
              child: const Text('MCQ যোগ করুন'),
            ),
          ],
        ),
      ),
    );
    if (question == null) return;
    final id = question['id'].toString();
    final row = _QuestionPickerRow(
      id: id,
      title: question['question_text'] as String,
      subtitle: 'ম্যানুয়াল${topicName.isEmpty ? '' : ' • $topicName'}',
      searchText: question.values.join(' '),
      question: question,
    );
    setState(() {
      _manualRows.add(row);
      _selected[id] = question;
    });
  }

  Set<String> _idsUnder(TopicNode node) => {
        node.id,
        for (final child in node.children) ..._idsUnder(child),
      };

  void _flattenAvailable(
    TopicNode node,
    Set<String> availableIds,
    List<TopicNode> result,
  ) {
    if (availableIds.contains(node.id)) result.add(node);
    for (final child in node.children) {
      _flattenAvailable(child, availableIds, result);
    }
  }

  TopicNode? _findNode(String? id, [List<TopicNode>? source]) {
    if (id == null) return null;
    for (final node in source ?? widget.topics) {
      if (node.id == id) return node;
      final match = _findNode(id, node.children);
      if (match != null) return match;
    }
    return null;
  }

  List<_QuestionPickerRow> _rows(_QuestionPickerData data) {
    final rows = (_questionType == 'mcq'
        ? data.mcqs.map((question) => _QuestionPickerRow(
              id: question.id,
              title: question.questionText,
              subtitle: question.topicName ?? '',
              searchText:
                  '${question.questionText} ${question.topicName ?? ''} ${question.examType ?? ''} ${question.questionSet ?? ''}',
              question: _mcqJson(question),
            ))
        : data.written.map((question) => _QuestionPickerRow(
              id: question.id,
              title: question.questionText,
              subtitle:
                  '${question.topicName ?? ''}${question.setTitle.isEmpty ? '' : ' • ${question.setTitle}'} • ${question.marks} নম্বর',
              searchText:
                  '${question.questionText} ${question.topicName ?? ''} ${question.setTitle} ${question.examType ?? ''} ${question.questionSet ?? ''}',
              question: _writtenJson(question),
            ))).toList();
    if (_questionType == 'mcq') rows.addAll(_manualRows);
    final availableIds = rows.map((row) => row.question['topic_id']?.toString() ?? '').toSet();
    final category = _findNode(_categoryId);
    final subcategory = _findNode(_subcategoryId);
    final query = _search.trim().toLowerCase();
    return rows.where((row) {
      final topicId = row.question['topic_id']?.toString() ?? '';
      if (category != null && !_idsUnder(category).contains(topicId)) return false;
      if (subcategory != null && !_idsUnder(subcategory).contains(topicId)) {
        return false;
      }
      if (_topicId != null && topicId != _topicId) return false;
      if (!availableIds.contains(topicId)) return false;
      return query.isEmpty || row.searchText.toLowerCase().contains(query);
    }).toList();
  }

  Widget _topicFilter({
    required String keyName,
    required String label,
    required String? selectedId,
    required List<TopicNode> options,
    required ValueChanged<String?> onChanged,
    bool enabled = true,
  }) => DropdownButtonFormField<String>(
        key: ValueKey(keyName),
        value: selectedId ?? _allValue,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
        items: [
          DropdownMenuItem(value: _allValue, child: Text('সব $label')),
          for (final node in options)
            DropdownMenuItem(
              value: node.id,
              child: Text(node.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: enabled
            ? (value) => onChanged(value == _allValue ? null : value)
            : null,
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(_questionType == 'mcq'
            ? 'Question Bank থেকে MCQ নিন'
            : 'Question Bank থেকে Written নিন'),
        content: SizedBox(
          width: 620,
          height: (MediaQuery.sizeOf(context).height * 0.62)
              .clamp(340.0, 560.0)
              .toDouble(),
          child: FutureBuilder<_QuestionPickerData>(
            future: _data,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return Center(
                  child: Text('প্রশ্ন লোড করা যায়নি: ${snapshot.error}'),
                );
              }
              final data = snapshot.data!;
              final rows = _rows(data);
              final availableIds = _questionType == 'mcq'
                  ? data.mcqs.map((question) => question.topicId).toSet()
                  : data.written.map((question) => question.topicId).toSet();
              final categories = widget.topics
                  .where((node) => _idsUnder(node).any(availableIds.contains))
                  .toList();
              final selectedCategory = _findNode(_categoryId);
              final subcategories = selectedCategory?.children
                      .where((node) =>
                          _idsUnder(node).any(availableIds.contains))
                      .toList() ??
                  const <TopicNode>[];
              final selectedSubcategory = _findNode(_subcategoryId);
              final topicOptions = <TopicNode>[];
              if (selectedSubcategory != null) {
                _flattenAvailable(
                  selectedSubcategory,
                  availableIds,
                  topicOptions,
                );
              }
              final currentTopicIds = topicOptions.map((node) => node.id).toSet();

              return Column(
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'mcq',
                        icon: Icon(Icons.quiz_outlined),
                        label: Text('MCQ'),
                      ),
                      ButtonSegment(
                        value: 'written',
                        icon: Icon(Icons.edit_note_outlined),
                        label: Text('Written'),
                      ),
                    ],
                    selected: {_questionType},
                    onSelectionChanged: (selection) => setState(() {
                      _questionType = selection.first;
                      _categoryId = null;
                      _subcategoryId = null;
                      _topicId = null;
                      _selected.clear();
                      _manualRows.clear();
                      _showAnswers = false;
                      _showExplanations = false;
                      _startNumber = null;
                    }),
                  ),
                  if (_questionType == 'mcq') ...[
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('সঠিক উত্তর দেখান'),
                      value: _showAnswers,
                      onChanged: (value) =>
                          setState(() => _showAnswers = value ?? false),
                    ),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('ব্যাখ্যা দেখান'),
                      value: _showExplanations,
                      onChanged: (value) => setState(
                          () => _showExplanations = value ?? false),
                    ),
                    TextFormField(
                      initialValue: _startNumber?.toString() ?? '',
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'নম্বর শুরু করুন (ঐচ্ছিক)',
                        hintText: 'খালি রাখলে আগের MCQ-এর পর থেকে চলবে',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) => setState(() {
                        final parsed = int.tryParse(value);
                        _startNumber = parsed != null && parsed > 0 ? parsed : null;
                      }),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _addManualMcq,
                        icon: const Icon(Icons.edit_note_outlined),
                        label: const Text('ম্যানুয়াল MCQ যোগ'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'প্রশ্ন খুঁজুন',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) => setState(() => _search = value),
                  ),
                  const SizedBox(height: 8),
                  _topicFilter(
                    keyName: 'book-picker-category',
                    label: 'Category',
                    selectedId: categories.any((node) => node.id == _categoryId)
                        ? _categoryId
                        : null,
                    options: categories,
                    onChanged: (value) => setState(() {
                      _categoryId = value;
                      _subcategoryId = null;
                      _topicId = null;
                    }),
                  ),
                  const SizedBox(height: 8),
                  _topicFilter(
                    keyName: 'book-picker-subcategory',
                    label: 'Subcategory',
                    selectedId:
                        subcategories.any((node) => node.id == _subcategoryId)
                            ? _subcategoryId
                            : null,
                    options: subcategories,
                    enabled: selectedCategory != null,
                    onChanged: (value) => setState(() {
                      _subcategoryId = value;
                      _topicId = null;
                    }),
                  ),
                  const SizedBox(height: 8),
                  _topicFilter(
                    keyName: 'book-picker-topic',
                    label: 'Topic',
                    selectedId: currentTopicIds.contains(_topicId) ? _topicId : null,
                    options: topicOptions,
                    enabled: selectedSubcategory != null,
                    onChanged: (value) => setState(() => _topicId = value),
                  ),
                  if (_questionType == 'mcq') ...[
                    CheckboxListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('সঠিক উত্তর দেখান'),
                      value: _showAnswers,
                      onChanged: (value) =>
                          setState(() => _showAnswers = value ?? false),
                    ),
                    CheckboxListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('ব্যাখ্যা দেখান'),
                      value: _showExplanations,
                      onChanged: (value) => setState(
                          () => _showExplanations = value ?? false),
                    ),
                    TextFormField(
                      initialValue: _startNumber?.toString() ?? '',
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'নম্বর শুরু করুন (ঐচ্ছিক)',
                        hintText: 'খালি রাখলে আগের MCQ-এর পর থেকে চলবে',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) => setState(() {
                        final parsed = int.tryParse(value);
                        _startNumber =
                            parsed != null && parsed > 0 ? parsed : null;
                      }),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _addManualMcq,
                        icon: const Icon(Icons.edit_note_outlined),
                        label: const Text('ম্যানুয়াল MCQ যোগ'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Expanded(
                    child: rows.isEmpty
                        ? const Center(
                            child: Text('এই filter-এ কোনো প্রশ্ন পাওয়া যায়নি।'),
                          )
                        : ListView.builder(
                            itemCount: rows.length,
                            itemBuilder: (context, index) {
                              final row = rows[index];
                              final selected = _selected.containsKey(row.id);
                              return CheckboxListTile(
                                value: selected,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                title: Text(
                                  row.title,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  row.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onChanged: (checked) => setState(() {
                                  if (checked == true) {
                                    _selected[row.id] = row.question;
                                  } else {
                                    _selected.remove(row.id);
                                  }
                                }),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.pop(
                      context,
                      _QuestionPickerResult(
                        type: _questionType,
                        questions: _selected.values.toList(),
                        showAnswers: _questionType == 'mcq' && _showAnswers,
                        showExplanations:
                          _questionType == 'mcq' && _showExplanations,
                        startNumber:
                          _questionType == 'mcq' ? _startNumber : null,
                      ),
                    ),
            child: Text('যোগ করুন (${_selected.length})'),
          ),
        ],
      );
}