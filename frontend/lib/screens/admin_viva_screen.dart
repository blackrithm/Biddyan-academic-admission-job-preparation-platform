import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';

class AdminVivaScreen extends StatefulWidget {
  const AdminVivaScreen({super.key});

  @override
  State<AdminVivaScreen> createState() => _AdminVivaScreenState();
}

class _AdminVivaScreenState extends State<AdminVivaScreen> {
  static const _sampleJson = '''{
  "title": "বিসিএস প্রশাসন: নমুনা ভাইভা",
  "category": "bcs",
  "subcategory": "administration",
  "candidateGender": "female",
  "publishedAt": "2026-10-31",
  "summary": "ডেমো transcript; অনুশীলনের জন্য তৈরি।",
  "turns": [
    {
      "interviewer": "ইন্টারভিউয়ার ১",
      "question": "আপনি কেন সরকারি চাকরিতে আসতে চান?",
      "answer": "জনসেবার মাধ্যমে মানুষের দৈনন্দিন সমস্যা সমাধানে কাজ করতে চাই।"
    },
    {
      "interviewer": "ইন্টারভিউয়ার ২",
      "question": "বাংলাদেশের সংবিধানের মূলনীতি কী কী?",
      "answer": "জাতীয়তাবাদ, সমাজতন্ত্র, গণতন্ত্র ও ধর্মনিরপেক্ষতা।"
    },
    {
      "interviewer": "ইন্টারভিউয়ার ৩",
      "question": "একজন প্রশাসনিক কর্মকর্তার জন্য নিরপেক্ষতা কেন জরুরি?",
      "answer": "নিরপেক্ষতা ন্যায্য সিদ্ধান্ত, আইনের সমান প্রয়োগ এবং জনআস্থা নিশ্চিত করে।"
    }
  ]
}''';

  final _jsonController = TextEditingController(text: _sampleJson);
  List<VivaInterview> _items = const [];
  String _candidateGender = 'female';
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _jsonController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final items = await VivaService(apiClient).listAdmin();
      if (mounted) setState(() => _items = items);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickJson() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );
    final files = result?.files;
    final file = files == null || files.isEmpty ? null : files.first;
    if (file == null || file.bytes == null) return;
    try {
      final decoded = utf8.decode(file.bytes!);
      final parsed = jsonDecode(decoded);
      if (parsed is Map<String, dynamic> &&
          ['male', 'female'].contains(parsed['candidateGender'])) {
        _candidateGender = parsed['candidateGender'] as String;
      }
      setState(() {
        _jsonController.text = decoded;
        _errorMessage = null;
      });
    } catch (error) {
      setState(() => _errorMessage = 'JSON ফাইল পড়া যায়নি: $error');
    }
  }

  Future<void> _saveJson() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final decoded = jsonDecode(_jsonController.text);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('JSON-এর root একটি object হতে হবে।');
      }
      decoded['candidateGender'] = _candidateGender;
      final id = decoded['id']?.toString();
      final service = VivaService(apiClient);
      final saved = id == null || id.isEmpty
          ? await service.create(decoded)
          : await service.update(id, decoded);
      await _loadItems();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(id == null || id.isEmpty
              ? 'ভাইভা প্রকাশিত হয়েছে।'
              : 'ভাইভা আপডেট হয়েছে।'),
        ),
      );
      _jsonController.text = const JsonEncoder.withIndent('  ').convert({
        'id': saved.id,
        'title': saved.title,
        'category': saved.category,
        if (saved.subcategory != null) 'subcategory': saved.subcategory,
        'candidateGender': saved.candidateGender,
        'publishedAt': _dateOnly(saved.publishedAt),
        'summary': saved.summary,
        'turns': [
          for (final turn in saved.turns)
            {
              'interviewer': turn.interviewer,
              'question': turn.question,
              'answer': turn.answer,
            },
        ],
      });
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _loadForEdit(VivaInterview item) async {
    try {
      final viva = await VivaService(apiClient).getAdmin(item.id);
      _jsonController.text = const JsonEncoder.withIndent('  ').convert({
        'id': viva.id,
        'title': viva.title,
        'category': viva.category,
        if (viva.subcategory != null) 'subcategory': viva.subcategory,
        'candidateGender': viva.candidateGender,
        'publishedAt': _dateOnly(viva.publishedAt),
        'summary': viva.summary,
        'isPublished': true,
        'turns': [
          for (final turn in viva.turns)
            {
              'interviewer': turn.interviewer,
              'question': turn.question,
              'answer': turn.answer,
            },
        ],
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('JSON editor-এ ভাইভাটি লোড হয়েছে।')),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    }
  }

  Future<void> _delete(VivaInterview item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ভাইভা মুছে ফেলবেন?'),
        content: Text('“${item.title}” স্থায়ীভাবে মুছে যাবে।'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('মুছুন'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await VivaService(apiClient).remove(item.id);
      await _loadItems();
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('Real Viva পরিচালনা'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'JSON transcript upload করুন; নতুন record তৈরি হবে, আর JSON-এ id থাকলে record update হবে।',
                  style: TextStyle(color: AppConstants.mutedText),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'male',
                      icon: Icon(Icons.male),
                      label: Text('Male candidate'),
                    ),
                    ButtonSegment(
                      value: 'female',
                      icon: Icon(Icons.female),
                      label: Text('Female candidate'),
                    ),
                  ],
                  selected: {_candidateGender},
                  onSelectionChanged: (value) =>
                      setState(() => _candidateGender = value.first),
                ),
                const SizedBox(height: 12),
                if (_errorMessage != null) ...[
                  Text(
                    _errorMessage!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  const SizedBox(height: 10),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _isSaving ? null : _pickJson,
                      icon: const Icon(Icons.upload_file_outlined),
                      label: const Text('JSON ফাইল খুলুন'),
                    ),
                    FilledButton.icon(
                      onPressed: _isSaving ? null : _saveJson,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.publish_outlined),
                      label:
                          Text(_isSaving ? 'সংরক্ষণ হচ্ছে' : 'Save / publish'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _jsonController,
                  minLines: 16,
                  maxLines: 24,
                  keyboardType: TextInputType.multiline,
                  textAlignVertical: TextAlignVertical.top,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Viva JSON',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text('প্রকাশিত ভাইভা (${_items.length})',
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
                  const Text('এখনো কোনো ভাইভা যোগ করা হয়নি।')
                else
                  for (final item in _items)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(item.title),
                        subtitle: Text(
                          '${item.categoryLabel}${item.subcategoryLabel == null ? '' : ' • ${item.subcategoryLabel}'} • ${_dateOnly(item.publishedAt)} • ${item.turnCount}টি প্রশ্ন',
                        ),
                        trailing: Wrap(
                          spacing: 0,
                          children: [
                            IconButton(
                              tooltip: 'JSON edit করুন',
                              onPressed: () => _loadForEdit(item),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'ভাইভা মুছুন',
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

String _dateOnly(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
