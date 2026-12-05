import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import 'admin_exam_catalog_screen.dart';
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

class AdminExamManagementPage extends StatelessWidget {
  const AdminExamManagementPage({super.key});

  @override
  Widget build(BuildContext context) => AdminSectionShell(
      title: 'পরীক্ষা পরিচালনা',
      child: const AdminExamCatalogScreen(),
    );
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
  const AdminResultsPage({super.key, this.examService});

  final ExamService? examService;

  @override
  ConsumerState<AdminResultsPage> createState() => _AdminResultsPageState();
}

class _AdminResultsPageState extends ConsumerState<AdminResultsPage> {
  String? _examTitle;
  String? _category;
  String? _batchId;
  String? _examType;
  String? _questionType;
  DateTimeRange? _dateRange;
  bool _printing = false;
  late Future<List<Map<String, dynamic>>> _results;

  @override
  void initState() {
    super.initState();
    _results = _examService.adminResults();
  }

  ExamService get _examService =>
      widget.examService ?? ExamService(apiClient);

  List<Map<String, dynamic>> _batchInfo(Map<String, dynamic> row) {
    final value = row['batches'];
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Map<String, String> _batchOptions(List<Map<String, dynamic>> rows) {
    final options = <String, String>{};
    for (final row in rows) {
      for (final batch in _batchInfo(row)) {
        final id = batch['id']?.toString() ?? '';
        final name = batch['name']?.toString() ?? '';
        if (id.isNotEmpty && name.isNotEmpty) options[id] = name;
      }
    }
    return Map.fromEntries(options.entries.toList()
      ..sort((left, right) => left.value.compareTo(right.value)));
  }

  Map<String, String> _valueOptions(
    List<Map<String, dynamic>> rows,
    String field,
  ) {
    final values = rows
        .map((row) => row[field]?.toString() ?? '')
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return {for (final value in values) value: value};
  }

  Map<String, String> _examTypeOptions(List<Map<String, dynamic>> rows) {
    final values = <String>{};
    for (final row in rows) {
      for (final batch in _batchInfo(row)) {
        final value = batch['examType']?.toString() ?? '';
        if (value.isNotEmpty) values.add(value);
      }
    }
    final sorted = values.toList()..sort();
    return {for (final value in sorted) value: value};
  }

  int get _activeFilterCount => [
        _examTitle,
        _category,
        _batchId,
        _examType,
        _questionType,
        if (_dateRange != null) 'date',
      ].where((value) => value != null).length;

  List<Map<String, dynamic>> _filterRows(
    List<Map<String, dynamic>> rows,
  ) =>
      rows.where((row) {
        if (_examTitle != null && row['exam_title'] != _examTitle) {
          return false;
        }
        if (_category != null && row['category_name'] != _category) {
          return false;
        }
        if (_questionType != null && row['question_type'] != _questionType) {
          return false;
        }
        final batches = _batchInfo(row);
        if (_batchId != null &&
            !batches.any((batch) => batch['id'] == _batchId)) {
          return false;
        }
        if (_examType != null &&
            !batches.any((batch) => batch['examType'] == _examType)) {
          return false;
        }
        if (_dateRange != null) {
          final submittedAt = DateTime.tryParse(
            row['submitted_at']?.toString() ?? '',
          )?.toLocal();
          final firstDate = DateTime(
            _dateRange!.start.year,
            _dateRange!.start.month,
            _dateRange!.start.day,
          );
          final afterLastDate = DateTime(
            _dateRange!.end.year,
            _dateRange!.end.month,
            _dateRange!.end.day + 1,
          );
          if (submittedAt == null ||
              submittedAt.isBefore(firstDate) ||
              !submittedAt.isBefore(afterLastDate)) {
            return false;
          }
        }
        return true;
      }).toList();

  Future<void> _selectDateRange() async {
    final now = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDateRange: _dateRange,
    );
    if (selected != null && mounted) setState(() => _dateRange = selected);
  }

  void _clearFilters() => setState(() {
        _examTitle = null;
        _category = null;
        _batchId = null;
        _examType = null;
        _questionType = null;
        _dateRange = null;
      });

  Widget _filterDropdown({
    required String label,
    required String allLabel,
    required Map<String, String> options,
    required String? value,
    required ValueChanged<String?> onChanged,
  }) =>
      DropdownButtonFormField<String>(
        value: value ?? '',
        isExpanded: true,
        decoration: InputDecoration(labelText: label, isDense: true),
        items: [
          DropdownMenuItem(value: '', child: Text(allLabel)),
          for (final option in options.entries)
            DropdownMenuItem(
              value: option.key,
              child: Text(option.value, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (selected) => onChanged(
          selected == null || selected.isEmpty ? null : selected,
        ),
      );

  String _questionTypeLabel(String? value) => switch (value) {
        'mcq' => 'MCQ',
        'written' => 'Written',
        'video' => 'Video',
        _ => 'সব ধরন',
      };

  String _dateLabel(DateTimeRange? range) {
    if (range == null) return 'সব তারিখ';
    String date(DateTime value) =>
        '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
    return '${date(range.start)} – ${date(range.end)}';
  }

  String _formatDateTime(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '—';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} $hour:$minute';
  }

  String _batchNames(Map<String, dynamic> row) => _batchInfo(row)
      .map((batch) => batch['name']?.toString() ?? '')
      .where((name) => name.isNotEmpty)
      .join(', ');

  Future<void> _printResults(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty || _printing) return;
    setState(() => _printing = true);
    try {
      final logoBytes = await rootBundle.load('assets/biddyan_logo.png');
      final regularBytes = await rootBundle.load(
        'assets/fonts/NotoSerifBengali-Regular.ttf',
      );
      final boldBytes = await rootBundle.load(
        'assets/fonts/NotoSerifBengali-Bold.ttf',
      );
      final logo = pw.MemoryImage(logoBytes.buffer.asUint8List());
      final regularFont = pw.Font.ttf(regularBytes);
      final boldFont = pw.Font.ttf(boldBytes);
      final selectedBatch = _batchOptions(rows)[_batchId];
      final batchLabel = _batchId == null
          ? 'সব ব্যাচ'
          : selectedBatch ?? 'নির্বাচিত ব্যাচ';
      final examLabel = _examTitle ?? 'সব পরীক্ষা / প্রশ্ন';
      final questionTypeLabel = _questionTypeLabel(_questionType);
      final dateLabel = _dateLabel(_dateRange);

      await Printing.layoutPdf(
        name: 'biddyan_exam_participants.pdf',
        onLayout: (format) async {
          final document = pw.Document(
            theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
            title: 'Exam participation report',
            author: 'Biddyan',
          );
          document.addPage(
            pw.MultiPage(
              pageFormat: format,
              margin: const pw.EdgeInsets.fromLTRB(28, 94, 28, 48),
              header: (context) => pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 12),
                padding: const pw.EdgeInsets.only(bottom: 8),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(
                      color: PdfColor.fromInt(0xFF00736D),
                      width: 1,
                    ),
                  ),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.SizedBox(width: 46, height: 42, child: pw.Image(logo)),
                    pw.SizedBox(width: 10),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Biddyan • পরীক্ষার অংশগ্রহণ প্রতিবেদন',
                            style: pw.TextStyle(
                              font: boldFont,
                              fontSize: 12,
                              color: const PdfColor.fromInt(0xFF00343A),
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            'ব্যাচ: $batchLabel    প্রশ্ন/পরীক্ষা: $examLabel',
                            style: pw.TextStyle(font: regularFont, fontSize: 8),
                          ),
                          pw.Text(
                            'প্রশ্নের ধরন: $questionTypeLabel    তারিখ: $dateLabel    অংশগ্রহণকারী: ${rows.length} জন',
                            style: pw.TextStyle(font: regularFont, fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              footer: (context) => pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(
                  'পৃষ্ঠা ${context.pageNumber} / ${context.pagesCount}',
                  style: pw.TextStyle(font: regularFont, fontSize: 8),
                ),
              ),
              build: (context) => [
                pw.TableHelper.fromTextArray(
                  headers: const [
                    '#',
                    'অংশগ্রহণকারী',
                    'প্রশ্ন/পরীক্ষা',
                    'এক্সাম ব্যাচ',
                    'প্রশ্নের ধরন',
                    'ফলাফল',
                    'জমার সময়',
                  ],
                  data: [
                    for (var index = 0; index < rows.length; index++)
                      _pdfRow(rows[index], index + 1),
                  ],
                  headerStyle: pw.TextStyle(
                    font: boldFont,
                    fontSize: 7,
                    color: PdfColors.white,
                  ),
                  headerDecoration: const pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFF00736D),
                  ),
                  cellStyle: pw.TextStyle(font: regularFont, fontSize: 7),
                  cellAlignment: pw.Alignment.centerLeft,
                  cellPadding: const pw.EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 5,
                  ),
                  columnWidths: {
                    0: const pw.FixedColumnWidth(22),
                    1: const pw.FlexColumnWidth(1.4),
                    2: const pw.FlexColumnWidth(1.5),
                    3: const pw.FlexColumnWidth(1.2),
                    4: const pw.FixedColumnWidth(58),
                    5: const pw.FlexColumnWidth(1.3),
                    6: const pw.FixedColumnWidth(72),
                  },
                ),
              ],
            ),
          );
          return document.save();
        },
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF তৈরি করা যায়নি: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  List<String> _pdfRow(Map<String, dynamic> row, int index) {
    final questionType = _questionTypeLabel(row['question_type']?.toString());
    final participant = [
      row['display_name']?.toString() ?? 'Guest',
      row['phone_number']?.toString() ?? '',
    ].where((value) => value.isNotEmpty).join('\n');
    final score = row['score'];
    final result = row['question_type'] == 'written'
        ? score == null
            ? '${row['review_status'] == 'reviewed' ? 'Reviewed' : 'Review pending'} • ${row['submitted_count'] ?? 0} উত্তর'
            : 'Score: $score • ${row['submitted_count'] ?? 0} উত্তর'
        : 'Score: $score • সঠিক ${row['correct_count']} / ভুল ${row['wrong_count']}';
    return [
      index.toString(),
      participant,
      row['exam_title']?.toString() ?? '—',
      _batchNames(row).isEmpty ? 'একক পরীক্ষা' : _batchNames(row),
      questionType,
      result,
      _formatDateTime(row['submitted_at']),
    ];
  }

  Future<void> _edit(Map<String, dynamic> row) async {
    final score = TextEditingController(text: row['score'].toString());
    final correct = TextEditingController(
      text: row['correct_count'].toString(),
    );
    final wrong = TextEditingController(text: row['wrong_count'].toString());
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Exam result edit'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: score,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Score'),
          ),
          TextField(
            controller: correct,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Correct count'),
          ),
          TextField(
            controller: wrong,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Wrong count'),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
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
    await _examService.updateAdminResult(
      attemptId: row['id'] as String,
      score: parsedScore,
      correctCount: parsedCorrectCount,
      wrongCount: parsedWrongCount,
    );
    setState(() => _results = _examService.adminResults());
  }

  Widget _resultCard(Map<String, dynamic> row) {
    final isWritten = row['question_type'] == 'written';
    final score = row['score'];
    final rawExamTitle = row['exam_title']?.toString().trim() ?? '';
    final hasReadableExamTitle = rawExamTitle.isNotEmpty &&
        !RegExp(r'^\?+$').hasMatch(rawExamTitle);
    final examTitle = hasReadableExamTitle
        ? rawExamTitle
        : '${row['category_name']?.toString().trim().isNotEmpty == true ? row['category_name'] : 'অনুশীলন'} • ${_questionTypeLabel(row['question_type']?.toString())}';
    final submittedCount = row['submitted_count']?.toString();
    final details = isWritten
        ? '${score == null ? (row['review_status'] == 'reviewed' ? 'Reviewed' : 'Review pending') : 'Score: $score'}  •  ${submittedCount ?? '0'}টি উত্তর'
        : 'Score: ${score ?? '—'}  •  Correct: ${row['correct_count'] ?? '—'}  •  Wrong: ${row['wrong_count'] ?? '—'}';
    final batches = _batchNames(row);
    return SizedBox(
      width: double.infinity,
      child: Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(
          '${row['display_name'] ?? row['phone_number'] ?? 'Guest'} • $examTitle',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${_questionTypeLabel(row['question_type']?.toString())}  •  ${batches.isEmpty ? 'একক পরীক্ষা' : batches}\n$details  •  ${_formatDateTime(row['submitted_at'])}',
        ),
        trailing: row['editable'] == true
            ? IconButton(
                tooltip: 'Edit result',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _edit(row),
              )
            : const Icon(Icons.description_outlined),
        isThreeLine: true,
      ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminSectionShell(
      title: 'Exam Result Manage & Edit',
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _results,
        builder: (context, snapshot) {
          final allRows = snapshot.data ?? const [];
          final rows = _filterRows(allRows);
          final batches = _batchOptions(allRows);
          final categories = _valueOptions(allRows, 'category_name');
          final exams = _valueOptions(allRows, 'exam_title');
          final questionTypes = <String, String>{
            for (final row in allRows)
              if (row['question_type'] != null)
                row['question_type'].toString():
                    _questionTypeLabel(row['question_type'].toString()),
          };
          final examTypes = _examTypeOptions(allRows);
          final screenWidth = MediaQuery.sizeOf(context).width;
          final isNarrow = screenWidth < 600;
          final fieldWidth = isNarrow
              ? (screenWidth - 24).clamp(0.0, 560.0)
              : ((screenWidth - 72) / 2).clamp(0.0, 560.0);

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Column(
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: ExpansionTile(
                        leading: const Icon(Icons.filter_list),
                        title: const Text('ফলাফল ফিল্টার'),
                        subtitle: Text('$_activeFilterCountটি filter সক্রিয়'),
                        initiallyExpanded: true,
                        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              SizedBox(
                                width: fieldWidth,
                                child: _filterDropdown(
                                  label: 'পরীক্ষা / প্রশ্ন',
                                  allLabel: 'সব পরীক্ষা',
                                  options: exams,
                                  value: _examTitle,
                                  onChanged: (value) => setState(() => _examTitle = value),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _filterDropdown(
                                  label: 'ক্যাটাগরি',
                                  allLabel: 'সব ক্যাটাগরি',
                                  options: categories,
                                  value: _category,
                                  onChanged: (value) => setState(() => _category = value),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _filterDropdown(
                                  label: 'প্রশ্নের ধরন',
                                  allLabel: 'সব ধরন',
                                  options: questionTypes,
                                  value: _questionType,
                                  onChanged: (value) => setState(() => _questionType = value),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _filterDropdown(
                                  label: 'Exam type',
                                  allLabel: 'সব exam type',
                                  options: examTypes,
                                  value: _examType,
                                  onChanged: (value) => setState(() => _examType = value),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: _filterDropdown(
                                  label: 'Exam batch',
                                  allLabel: 'সব ব্যাচ',
                                  options: batches,
                                  value: _batchId,
                                  onChanged: (value) => setState(() => _batchId = value),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: OutlinedButton.icon(
                                  onPressed: _selectDateRange,
                                  icon: const Icon(Icons.calendar_month_outlined),
                                  label: Text(
                                    _dateLabel(_dateRange),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: _activeFilterCount == 0 ? null : _clearFilters,
                              icon: const Icon(Icons.restart_alt),
                              label: const Text('সব filter মুছুন'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 8,
                      children: [
                        Text(
                          '${rows.length} জন অংশগ্রহণকারী',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        FilledButton.icon(
                          onPressed: rows.isEmpty || _printing
                              ? null
                              : () => _printResults(rows),
                          icon: _printing
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.print_outlined),
                          label: const Text('PDF / Print'),
                        ),
                      ],
                    ),
                  ],
                ),
                ),
              ),
              if (snapshot.hasError)
                SliverToBoxAdapter(
                  child: _AdminError(message: snapshot.error.toString()),
                )
              else if (snapshot.connectionState == ConnectionState.waiting)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (rows.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyAdminState(
                    text: 'এই filter-এ কোনো অংশগ্রহণকারী পাওয়া যায়নি।',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _resultCard(rows[index]),
                      childCount: rows.length,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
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
  final _buttonLabelController = TextEditingController();
  final _buttonUrlController = TextEditingController();
  final _items = <AppNotification>[];
  String? _targetCategory;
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
    _buttonLabelController.dispose();
    _buttonUrlController.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (_isPublishing ||
        _titleController.text.trim().isEmpty ||
        _messageController.text.trim().isEmpty) {
      return;
    }
    final title = _titleController.text.trim();
    final message = _messageController.text.trim();
    final buttonLabel = _buttonLabelController.text.trim();
    final buttonUrl = _buttonUrlController.text.trim();
    final buttonUri = Uri.tryParse(buttonUrl);
    if (buttonLabel.isEmpty ||
        buttonUri == null ||
        !buttonUri.hasAuthority ||
        (buttonUri.scheme != 'http' && buttonUri.scheme != 'https')) {
      setState(() => _errorMessage = 'বাটনের নাম এবং সঠিক HTTP/HTTPS URL দিন।');
      return;
    }
    setState(() => _isPublishing = true);
    try {
      final item = await _notificationService.create(
        title: title,
        message: message,
        targetCategory: _targetCategory,
        buttonLabel: buttonLabel,
        buttonUrl: buttonUrl,
      );
      if (!mounted) return;
      setState(() {
        _items.insert(0, item);
        _titleController.clear();
        _messageController.clear();
        _buttonLabelController.clear();
        _buttonUrlController.clear();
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
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _targetCategory ?? '',
            decoration: const InputDecoration(labelText: 'কারা পাবেন'),
            items: [
              const DropdownMenuItem(value: '', child: Text('সব ইউজার')),
              for (final category in preparationCategoryNames)
                DropdownMenuItem(value: category, child: Text(category)),
            ],
            onChanged: (value) => setState(() {
              _targetCategory = value == null || value.isEmpty ? null : value;
            }),
          ),
          const SizedBox(height: 12),
          TextField(
              controller: _buttonLabelController,
              decoration: const InputDecoration(labelText: 'বাটনের নাম')),
          const SizedBox(height: 12),
          TextField(
              controller: _buttonUrlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'বাটনের URL')),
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
                subtitle: Text(
                  '${item.targetCategory ?? 'সব ইউজার'} · ${item.message}'),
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
