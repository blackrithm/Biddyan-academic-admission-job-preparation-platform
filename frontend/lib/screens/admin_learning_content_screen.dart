import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/learning_content_widgets.dart';

class AdminLearningContentScreen extends StatefulWidget {
  const AdminLearningContentScreen({super.key, this.service});

  final LearningContentService? service;

  @override
  State<AdminLearningContentScreen> createState() =>
      _AdminLearningContentScreenState();
}

class _AdminLearningContentScreenState
    extends State<AdminLearningContentScreen> {
  static const _createTopicValue = '__create_topic__';

  static const _kinds = <({String value, String label})>[
    (value: 'current_affair', label: 'Current Affairs news'),
    (value: 'grammar', label: 'ব্যাকরণ'),
    (value: 'photo_card', label: 'Photo Card'),
    (value: 'math_trick', label: 'বেসিক ম্যাথ'),
    (value: 'vocabulary', label: 'Vocabulary'),
    (value: 'english_booster', label: 'English Booster'),
    (value: 'translation', label: 'Translation'),
  ];

  final _topicController = TextEditingController();
  final _subtopicController = TextEditingController();
  final _titleController = TextEditingController();
  final _summaryController = TextEditingController();
  final _contentController = TextEditingController();
  final _synonymsController = TextEditingController();
  final _antonymsController = TextEditingController();
  final _explanationController = TextEditingController();
  final _bulkJsonController = TextEditingController();
  String _kind = 'current_affair';
  String? _editingId;
  List<PlatformFile> _imageFiles = [];
  List<String> _existingImageUrls = [];
  DateTime _publishedAt = DateTime.now();
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isBulkUploading = false;
  String? _errorMessage;
  PlatformFile? _bulkJsonFile;
  List<PlatformFile> _bulkPhotoFiles = [];
  List<String> _topics = const [];
  List<LearningContent> _items = const [];

  LearningContentService get _service =>
      widget.service ?? LearningContentService(apiClient);

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _topicController.dispose();
    _subtopicController.dispose();
    _titleController.dispose();
    _summaryController.dispose();
    _contentController.dispose();
    _synonymsController.dispose();
    _antonymsController.dispose();
    _explanationController.dispose();
    _bulkJsonController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final items = await _service.listAdmin(kind: _kind);
      final topics = await _service.listTopics(kind: _kind);
      if (mounted) {
        setState(() {
          _items = items;
          _topics = topics;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png'],
      allowMultiple: _kind == 'photo_card',
      withData: true,
    );
    final files = result?.files.where((file) => file.bytes != null).toList() ?? [];
    if (files.isEmpty) return;
    final selectedFiles = _kind == 'photo_card' ? files : [files.first];
    final totalFiles = _imageFiles.length + selectedFiles.length;
    final totalBytes = [..._imageFiles, ...selectedFiles]
      .fold<int>(0, (total, file) => total + file.size);
    if (totalFiles > 20 || totalBytes > 32 * 1024 * 1024) {
      setState(() => _errorMessage = 'সর্বোচ্চ ২০টি ছবি এবং মোট ৩২ MB নির্বাচন করুন।');
      return;
    }
    setState(() {
      _imageFiles = [..._imageFiles, ...selectedFiles];
      _errorMessage = null;
    });
  }

  Future<void> _createTopic() async {
    var topicName = '';
    final name = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('নতুন topic তৈরি'),
          content: TextField(
            autofocus: true,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Topic name',
              border: OutlineInputBorder(),
            ),
            onChanged: (value) => setDialogState(() => topicName = value),
            onSubmitted: (value) => Navigator.of(context).pop(value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('বাতিল'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(topicName),
              child: const Text('তৈরি করুন'),
            ),
          ],
        ),
      ),
    );
    final trimmedName = name?.trim() ?? '';
    if (trimmedName.isEmpty) return;

    try {
      final savedName = await _service.createTopic(
        kind: _kind,
        name: trimmedName,
      );
      if (!mounted) return;
      setState(() {
        _topics = {..._topics, savedName}.toList()..sort();
        _topicController.text = savedName;
        _errorMessage = null;
      });
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    }
  }

  Future<void> _pickBulkFile() async {
    if (_kind == 'photo_card') {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png'],
        allowMultiple: true,
        withData: true,
      );
      final files =
          result?.files.where((file) => file.bytes != null).toList() ?? [];
      if (files.isEmpty) return;
      final totalBytes = files.fold<int>(0, (total, file) => total + file.size);
      if (files.length > 20 || totalBytes > 32 * 1024 * 1024) {
        setState(() => _errorMessage = 'সর্বোচ্চ ২০টি ছবি এবং মোট ৩২ MB নির্বাচন করুন।');
        return;
      }
      setState(() {
        _bulkPhotoFiles = files;
        _bulkJsonFile = null;
        _bulkJsonController.clear();
        _errorMessage = null;
      });
      return;
    }
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );
    final file = result?.files.isNotEmpty == true ? result!.files.first : null;
    if (file?.bytes == null) return;
    setState(() {
      _bulkJsonFile = file;
      _bulkJsonController.text = utf8.decode(file!.bytes!);
      _bulkPhotoFiles = [];
      _errorMessage = null;
    });
  }

  void _showBulkFormat() {
    final sample = switch (_kind) {
      'vocabulary' => {
        'title': 'Abandon',
        'summary': 'ত্যাগ করা',
        'content': 'They had to abandon the old plan.',
        'metadata': {'synonyms': 'leave, forsake', 'antonyms': 'keep'},
      },
      'english_booster' => {
        'title': 'Choose the correct verb',
        'summary': 'goes',
        'content': 'She ___ to class every morning.',
        'metadata': {'explanation': 'Use the simple present for habits.'},
      },
      'translation' => {
        'title': 'পরিশ্রম সৌভাগ্যের প্রসূতি।',
        'summary': '',
        'content': 'Hard work is the key to success.',
      },
      'photo_card' => {
        'title': 'রবীন্দ্রনাথ ঠাকুর',
        'summary': 'কবি পরিচিতি',
        'content': 'জন্ম ও সাহিত্যকর্মের সংক্ষিপ্ত পরিচিতি।',
        'imageUrl': 'https://example.com/image.jpg',
      },
      _ => {
        'title': 'Content title',
        'summary': 'Optional summary',
        'content': 'Full content goes here.',
        'subtopic': '',
      },
    };
    final formattedSample = const JsonEncoder.withIndent('  ').convert([sample]);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_kind == 'photo_card'
            ? 'Photo Card bulk upload'
            : 'JSON bulk format'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_kind == 'photo_card')
                  const Text(
                    'একাধিক ছবি নির্বাচন করলে প্রতিটি ছবি নির্বাচিত topic ও subtopic-এ আলাদা Photo Card হবে। একই subtopic দিলে সেগুলো একই person gallery-তে থাকবে। একটি card-এর মধ্যে একাধিক ছবি দিতে নিচের image picker ব্যবহার করুন।',
                  )
                else ...[
                  const Text('একটি JSON array বা {"items": [...]} দিন। সব row নির্বাচিত topic-এ যোগ হবে।'),
                  const SizedBox(height: 10),
                  SelectableText(
                    formattedSample,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('বন্ধ করুন'),
          ),
        ],
      ),
    );
  }

  Future<void> _uploadBulk() async {
    final topic = _topicController.text.trim();
    final jsonBytes = _bulkJsonFile?.bytes;
    final jsonText = _bulkJsonController.text.trim();
    final photoFiles = _bulkPhotoFiles;
    if (topic.isEmpty) {
      setState(() => _errorMessage = 'Bulk upload-এর আগে একটি topic নির্বাচন বা তৈরি করুন।');
      return;
    }
    if (_kind == 'photo_card' && photoFiles.isEmpty) {
      setState(() => _errorMessage = 'এক বা একাধিক JPG/PNG image নির্বাচন করুন।');
      return;
    }
    if (_kind != 'photo_card' && jsonText.isEmpty && jsonBytes == null) {
      setState(() => _errorMessage = 'JSON code paste করুন বা file নির্বাচন করুন।');
      return;
    }

    setState(() {
      _isBulkUploading = true;
      _errorMessage = null;
    });
    try {
      final List<Map<String, dynamic>> items;
      if (_kind == 'photo_card') {
        items = photoFiles.map((file) {
          final title = _fileTitle(file.name);
          return <String, dynamic>{
            'title': title,
            'summary': _summaryController.text.trim(),
            'content': _contentController.text.trim().isEmpty
                ? title
                : _contentController.text.trim(),
            'subtopic': _subtopicController.text.trim(),
            'publishedAt': _dateOnly(_publishedAt),
          };
        }).toList();
      } else {
        final decoded = jsonDecode(
          jsonText.isNotEmpty ? jsonText : utf8.decode(jsonBytes!),
        );
        final rawItems = decoded is List
            ? decoded
            : decoded is Map<String, dynamic>
                ? decoded['items']
                : null;
        if (rawItems is! List || rawItems.isEmpty) {
          throw const FormatException('JSON array বা {"items": [...]} দিন।');
        }
        items = <Map<String, dynamic>>[];
        for (var index = 0; index < rawItems.length; index++) {
          final rawItem = rawItems[index];
          if (rawItem is! Map) {
            throw FormatException('Row ${index + 1}: প্রতিটি item object হতে হবে।');
          }
          final item = Map<String, dynamic>.from(rawItem);
          if ((_kind == 'vocabulary' || _kind == 'english_booster') &&
              (item['summary'] as String? ?? '').trim().isEmpty) {
            throw FormatException(_kind == 'vocabulary'
                ? 'Row ${index + 1}: শব্দের অর্থ (summary) দিন।'
                : 'Row ${index + 1}: সঠিক উত্তর (summary) দিন।');
          }
          items.add(item);
        }
      }

      final saved = await _service.bulkSave(
        kind: _kind,
        topic: topic,
        items: items,
        fileNames: photoFiles.map((file) => file.name).toList(),
        imageFiles: photoFiles
            .map((file) => file.bytes!)
            .toList(),
      );
      if (!mounted) return;
      setState(() {
        _bulkJsonFile = null;
        _bulkJsonController.clear();
        _bulkPhotoFiles = [];
      });
      await _loadItems();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${saved.length}টি item “$topic” topic-এ যোগ হয়েছে।')),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error is FormatException
            ? error.message.toString()
            : error.toString());
      }
    } finally {
      if (mounted) setState(() => _isBulkUploading = false);
    }
  }

  String _fileTitle(String fileName) {
    final extension = fileName.lastIndexOf('.');
    final name = extension > 0 ? fileName.substring(0, extension) : fileName;
    return name.replaceAll(RegExp(r'[_-]+'), ' ').trim();
  }

  void _startEdit(LearningContent item) {
    setState(() {
      _editingId = item.id;
      _topicController.text = item.topic;
      _subtopicController.text = item.subtopic;
      _titleController.text = item.title;
      _summaryController.text = item.summary;
      _contentController.text = item.content;
        _synonymsController.text = item.metadata['synonyms']?.toString() ?? '';
        _antonymsController.text = item.metadata['antonyms']?.toString() ?? '';
        _explanationController.text =
          item.metadata['explanation']?.toString() ?? '';
      _publishedAt = item.publishedAt;
        _existingImageUrls = item.imageUrls.isNotEmpty
          ? item.imageUrls
          : item.imageUrl == null
            ? []
            : [item.imageUrl!];
        _imageFiles = [];
      _errorMessage = null;
    });
  }

  void _clearForm() {
    _editingId = null;
    _topicController.clear();
    _subtopicController.clear();
    _titleController.clear();
    _summaryController.clear();
    _contentController.clear();
    _synonymsController.clear();
    _antonymsController.clear();
    _explanationController.clear();
    _existingImageUrls = [];
    _imageFiles = [];
    _bulkJsonFile = null;
    _bulkJsonController.clear();
    _bulkPhotoFiles = [];
    _errorMessage = null;
    _publishedAt = DateTime.now();
  }

  Future<void> _save() async {
    if (_topicController.text.trim().isEmpty ||
        _titleController.text.trim().isEmpty ||
        _contentController.text.trim().isEmpty) {
      setState(() => _errorMessage = 'Topic, title ও content আবশ্যক।');
      return;
    }
    if ((_kind == 'vocabulary' || _kind == 'english_booster') &&
        _summaryController.text.trim().isEmpty) {
      setState(() => _errorMessage = _kind == 'vocabulary'
          ? 'শব্দের অর্থ লিখুন।'
          : 'সঠিক উত্তর লিখুন।');
      return;
    }
    if (_kind == 'photo_card' &&
      _imageFiles.isEmpty &&
      _existingImageUrls.isEmpty) {
      setState(() =>
          _errorMessage = 'Photo Card-এর জন্য JPG বা PNG image নির্বাচন করুন।');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final saved = await _service.save(
        body: {
          if (_editingId != null) 'id': _editingId,
          'kind': _kind,
          'topic': _topicController.text.trim(),
          'subtopic': _subtopicController.text.trim(),
          'title': _titleController.text.trim(),
          'summary': _summaryController.text.trim(),
          'content': _contentController.text.trim(),
          'metadata': {
            if (_kind == 'vocabulary') ...{
              'synonyms': _synonymsController.text.trim(),
              'antonyms': _antonymsController.text.trim(),
            },
            if (_kind == 'english_booster')
              'explanation': _explanationController.text.trim(),
          },
              if (_kind == 'photo_card') 'imageUrls': _existingImageUrls,
          'publishedAt': _dateOnly(_publishedAt),
        },
        fileNames: _imageFiles.map((file) => file.name).toList(),
        imageFiles: _imageFiles.map((file) => file.bytes!).toList(),
      );
      if (!mounted) return;
      setState(_clearForm);
      await _loadItems();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('“${saved.title}” প্রকাশিত হয়েছে।')),
      );
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _delete(LearningContent item) async {
    try {
      await _service.remove(item.id);
      await _loadItems();
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final topicOptions = {
      ..._topics,
      if (_topicController.text.trim().isNotEmpty) _topicController.text.trim(),
    }.toList()
      ..sort();
    final selectedTopic = topicOptions.contains(_topicController.text)
        ? _topicController.text
        : null;
    final topicLabel = switch (_kind) {
      'vocabulary' => 'Letter / Topic',
      'english_booster' => 'Section / Topic',
      'translation' => 'Topic / Category',
      _ => 'Topic / Category',
    };
    final titleLabel = switch (_kind) {
      'vocabulary' => 'Word',
      'english_booster' => 'Exercise title',
      'translation' => 'বাংলা বাক্য',
      _ => 'Title / Question',
    };
    final topicHint = switch (_kind) {
      'vocabulary' => 'যেমন: A, B, C',
      'english_booster' => 'যেমন: Tense, Verb, Phrase & Idioms',
      'translation' => 'যেমন: প্রবাদ ও নীতিবাক্য, বাংলাদেশ',
      _ => 'যেমন: কবি পরিচিতি, সমাস, Economics',
    };
    final summaryLabel = switch (_kind) {
      'vocabulary' => 'বাংলা অর্থ',
      'english_booster' => 'সঠিক উত্তর',
      _ => 'Summary (ঐচ্ছিক)',
    };
    final contentLabel = switch (_kind) {
      'vocabulary' => 'Example sentence',
      'english_booster' => 'Prompt / Question',
      'translation' => 'English translation',
      _ => 'Content / Answer / Rule',
    };

    return Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('Learning Content পরিচালনা'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Content type বেছে নিয়ে Knowledge Booster-এর item যোগ, edit বা delete করুন। Photo Card-এর জন্য JPG/PNG image দিন।',
                  style: TextStyle(color: AppConstants.mutedText),
                ),
                const SizedBox(height: 12),
                if (_errorMessage != null) ...[
                  Text(_errorMessage!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                  const SizedBox(height: 10),
                ],
                DropdownButtonFormField<String>(
                  key: const ValueKey('learning-content-kind'),
                  value: _kind,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Content type',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final kind in _kinds)
                      DropdownMenuItem(
                          value: kind.value, child: Text(kind.label)),
                  ],
                  onChanged: _isSaving
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() {
                            _kind = value;
                            _clearForm();
                          });
                          _loadItems();
                        },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const ValueKey('learning-content-topic'),
                  value: selectedTopic,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: topicLabel,
                    hintText: topicHint,
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    for (final topic in topicOptions)
                      DropdownMenuItem(value: topic, child: Text(topic)),
                    const DropdownMenuItem(
                      value: _createTopicValue,
                      child: Text('+ নতুন topic তৈরি করুন'),
                    ),
                  ],
                  onChanged: _isSaving || _isBulkUploading
                      ? null
                      : (value) {
                          if (value == _createTopicValue) {
                            _createTopic();
                          } else if (value != null) {
                            setState(() {
                              _topicController.text = value;
                              _errorMessage = null;
                            });
                          }
                        },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _isSaving || _isBulkUploading
                          ? null
                          : _pickBulkFile,
                      icon: const Icon(Icons.upload_file_outlined),
                        label: Text(_kind == 'photo_card'
                          ? _bulkPhotoFiles.isEmpty
                            ? 'একাধিক JPG/PNG ছবি নির্বাচন'
                            : '${_bulkPhotoFiles.length}টি ছবি নির্বাচিত'
                          : _bulkJsonFile?.name ?? 'JSON file নির্বাচন'),
                    ),
                    IconButton(
                        tooltip: _kind == 'photo_card'
                          ? 'Photo Card bulk upload info'
                          : 'JSON format দেখুন',
                      onPressed: _showBulkFormat,
                      icon: const Icon(Icons.help_outline),
                    ),
                  ],
                ),
                if (_kind != 'photo_card') ...[
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('learning-content-json-input'),
                    controller: _bulkJsonController,
                    minLines: 5,
                    maxLines: 12,
                    keyboardType: TextInputType.multiline,
                    autocorrect: false,
                    onChanged: (_) {
                      if (_errorMessage != null) {
                        setState(() => _errorMessage = null);
                      }
                    },
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    decoration: const InputDecoration(
                      labelText: 'JSON code paste করুন',
                      hintText: '[\n  { "title": "...", "summary": "...", "content": "..." }\n]',
                      helperText: 'JSON file নির্বাচন করলে code এখানে দেখা যাবে।',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isSaving || _isBulkUploading
                        ? null
                        : _uploadBulk,
                    icon: _isBulkUploading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.playlist_add),
                    label: Text(
                        _isBulkUploading ? 'Upload হচ্ছে' : 'Bulk upload'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _subtopicController,
                  decoration: const InputDecoration(
                    labelText: 'Subtopic / Person (ঐচ্ছিক)',
                    hintText: 'যেমন: রবীন্দ্রনাথ ঠাকুর, নদ-নদী',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    labelText: titleLabel,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _summaryController,
                  minLines: 1,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: summaryLabel,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _contentController,
                  minLines: 4,
                  maxLines: 10,
                  decoration: InputDecoration(
                    labelText: contentLabel,
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('learning-content-synonyms'),
                  controller: _synonymsController,
                  decoration: const InputDecoration(
                    labelText: 'Synonyms (ঐচ্ছিক)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('learning-content-antonyms'),
                  controller: _antonymsController,
                  decoration: const InputDecoration(
                    labelText: 'Antonyms (ঐচ্ছিক)',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_kind == 'english_booster') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _explanationController,
                    minLines: 2,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'ব্যাখ্যা (ঐচ্ছিক)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                if (_kind == 'current_affair')
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _publishedAt,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) setState(() => _publishedAt = picked);
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'News date',
                        suffixIcon: Icon(Icons.calendar_today_outlined),
                        border: OutlineInputBorder(),
                      ),
                      child: Text(_dateOnly(_publishedAt)),
                    ),
                  ),
                if (_kind == 'current_affair' ||
                    _kind == 'photo_card' ||
                    _kind == 'math_trick') ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _isSaving || _isBulkUploading ? null : _pickImage,
                    icon: const Icon(Icons.image_outlined),
                      label: Text(_kind == 'photo_card'
                        ? _imageFiles.isEmpty
                            ? 'একটি card-এ একাধিক JPG/PNG ছবি দিন'
                          : '${_existingImageUrls.length + _imageFiles.length}টি ছবি যুক্ত আছে'
                        : _kind == 'current_affair'
                            ? 'News cover image (ঐচ্ছিক)'
                            : 'JPG / PNG ছবি নির্বাচন করুন'),
                  ),
                  if (_existingImageUrls.isNotEmpty || _imageFiles.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final imageUrl in _existingImageUrls)
                          SizedBox(
                            width: 88,
                            height: 88,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LearningContentImage(
                                      imageUrl: imageUrl,
                                      icon: Icons.photo_outlined,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: IconButton.filledTonal(
                                    tooltip: 'সংরক্ষিত ছবি সরান',
                                    onPressed: () => setState(
                                      () => _existingImageUrls.remove(imageUrl),
                                    ),
                                    icon: const Icon(Icons.close, size: 16),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        for (var imageIndex = 0;
                            imageIndex < _imageFiles.length;
                            imageIndex++)
                          SizedBox(
                            width: 88,
                            height: 88,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.memory(
                                      _imageFiles[imageIndex].bytes!,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: IconButton.filledTonal(
                                    tooltip: 'ছবি সরান',
                                    onPressed: () => setState(
                                      () => _imageFiles.removeAt(imageIndex),
                                    ),
                                    icon: const Icon(Icons.close, size: 16),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _isSaving ? null : _save,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.publish_outlined),
                      label: Text(_isSaving
                          ? 'সংরক্ষণ হচ্ছে'
                          : _editingId == null
                              ? 'Publish করুন'
                              : 'Update করুন'),
                    ),
                    if (_editingId != null)
                      OutlinedButton.icon(
                        onPressed: () => setState(_clearForm),
                        icon: const Icon(Icons.close),
                        label: const Text('Edit বাতিল'),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text('এই type-এর content (${_items.length})',
                          style: Theme.of(context).textTheme.titleMedium),
                    ),
                    IconButton(
                      tooltip: 'তালিকা refresh করুন',
                      onPressed: _loadItems,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                if (_isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (_items.isEmpty)
                  const Text('এখনো কোনো content যোগ করা হয়নি।')
                else
                  for (final item in _items)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: item.imageUrl == null
                            ? const Icon(Icons.article_outlined)
                            : SizedBox(
                                width: 48,
                                height: 48,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LearningContentImage(
                                    imageUrl: item.imageUrl,
                                    icon: Icons.photo_outlined,
                                  ),
                                ),
                              ),
                        title: Text(item.title),
                        subtitle: Text(
                          '${item.topic}${item.subtopic.isEmpty ? '' : ' • ${item.subtopic}'}',
                        ),
                        trailing: Wrap(
                          spacing: 0,
                          children: [
                            IconButton(
                              tooltip: 'Edit করুন',
                              onPressed: () => _startEdit(item),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'মুছুন',
                              onPressed: () => _delete(item),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      );
  }
}

String _dateOnly(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
