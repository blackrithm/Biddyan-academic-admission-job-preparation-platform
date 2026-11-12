import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';

class AdminMapsScreen extends StatefulWidget {
  const AdminMapsScreen({super.key});

  @override
  State<AdminMapsScreen> createState() => _AdminMapsScreenState();
}

class _AdminMapsScreenState extends State<AdminMapsScreen> {
  static const _countries = <({String code, String name})>[
    (code: 'BD', name: 'বাংলাদেশ'),
    (code: 'AF', name: 'Afghanistan'),
    (code: 'AU', name: 'Australia'),
    (code: 'CA', name: 'Canada'),
    (code: 'CN', name: 'China'),
    (code: 'EG', name: 'Egypt'),
    (code: 'FR', name: 'France'),
    (code: 'DE', name: 'Germany'),
    (code: 'IN', name: 'India'),
    (code: 'ID', name: 'Indonesia'),
    (code: 'JP', name: 'Japan'),
    (code: 'KE', name: 'Kenya'),
    (code: 'MY', name: 'Malaysia'),
    (code: 'NP', name: 'Nepal'),
    (code: 'PK', name: 'Pakistan'),
    (code: 'SA', name: 'Saudi Arabia'),
    (code: 'SG', name: 'Singapore'),
    (code: 'ZA', name: 'South Africa'),
    (code: 'GB', name: 'United Kingdom'),
    (code: 'US', name: 'United States'),
  ];

  static const _sampleJson = '''{
  "countryCode": "BD",
  "country": "বাংলাদেশ",
  "questions": [
    {
      "subtopic": "নদ-নদী",
      "question": "বাংলাদেশের দীর্ঘতম নদী কোনটি?",
      "answer": "সুরমা-মেঘনা নদী ব্যবস্থা",
      "explanation": "বাংলাদেশের ভেতরে প্রবাহিত দীর্ঘতম নদী ব্যবস্থা সুরমা-মেঘনা।"
    },
    {
      "subtopic": "বিভাগ ও জেলা",
      "question": "বাংলাদেশের দক্ষিণ-পশ্চিমাঞ্চলের একটি উপকূলীয় জেলা কোনটি?",
      "answer": "খুলনা",
      "explanation": "খুলনা বাংলাদেশের দক্ষিণ-পশ্চিমাঞ্চলে অবস্থিত একটি জেলা।"
    }
  ]
}''';

  final _jsonController = TextEditingController(text: _sampleJson);
  List<MapQuestion> _items = const [];
  String _selectedCountryCode = 'BD';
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
      final items = await MapQuestionService(apiClient).listAdmin();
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
      final contents = utf8.decode(file.bytes!);
      final decoded = jsonDecode(contents);
      if (decoded is Map<String, dynamic> &&
          _countries.any((country) => country.code == decoded['countryCode'])) {
        _selectedCountryCode = decoded['countryCode'] as String;
      }
      setState(() {
        _jsonController.text = contents;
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
      final country = _countries.firstWhere(
        (item) => item.code == _selectedCountryCode,
      );
      decoded['countryCode'] = country.code;
      decoded['country'] = country.name;
      final saved = await MapQuestionService(apiClient).saveBatch(decoded);
      await _loadItems();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('${saved.length}টি map question সংরক্ষিত হয়েছে।')),
      );
      _jsonController.text = const JsonEncoder.withIndent('  ').convert({
        'countryCode': saved.first.countryCode,
        'country': saved.first.country,
        'questions': [
          for (final item in saved)
            {
              'id': item.id,
              'subtopic': item.subtopic,
              'question': item.question,
              'answer': item.answer,
              'explanation': item.explanation,
            },
        ],
      });
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _edit(MapQuestion item) {
    setState(() => _selectedCountryCode = item.countryCode);
    _jsonController.text = const JsonEncoder.withIndent('  ').convert({
      'countryCode': item.countryCode,
      'country': item.country,
      'questions': [
        {
          'id': item.id,
          'subtopic': item.subtopic,
          'question': item.question,
          'answer': item.answer,
          'explanation': item.explanation,
        },
      ],
    });
  }

  Future<void> _delete(MapQuestion item) async {
    try {
      await MapQuestionService(apiClient).remove(item.id);
      await _loadItems();
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('Maps প্রশ্ন পরিচালনা'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'countryCode ও country নির্বাচন করে subtopic-সহ JSON question upload করুন। নতুন subtopic country অনুযায়ী filter-এ যুক্ত হবে।',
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
                  value: _selectedCountryCode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'দেশ নির্বাচন করুন',
                    prefixIcon: Icon(Icons.flag_outlined),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final country in _countries)
                      DropdownMenuItem(
                        value: country.code,
                        child: Text(country.name),
                      ),
                  ],
                  onChanged: _isSaving
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _selectedCountryCode = value);
                          }
                        },
                ),
                const SizedBox(height: 10),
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
                          Text(_isSaving ? 'সংরক্ষণ হচ্ছে' : 'Save questions'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _jsonController,
                  minLines: 14,
                  maxLines: 24,
                  keyboardType: TextInputType.multiline,
                  textAlignVertical: TextAlignVertical.top,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Map questions JSON',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text('প্রশ্ন (${_items.length})',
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
                  const Text('এখনো কোনো map question যোগ করা হয়নি।')
                else
                  for (final item in _items)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(item.question),
                        subtitle: Text('${item.country} • ${item.subtopic}'),
                        trailing: Wrap(
                          spacing: 0,
                          children: [
                            IconButton(
                              tooltip: 'JSON edit করুন',
                              onPressed: () => _edit(item),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'প্রশ্ন মুছুন',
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
