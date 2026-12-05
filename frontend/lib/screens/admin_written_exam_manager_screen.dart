import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/written_answer_image.dart';

class AdminWrittenExamManagerScreen extends StatefulWidget {
  const AdminWrittenExamManagerScreen({super.key});

  @override
  State<AdminWrittenExamManagerScreen> createState() =>
      _AdminWrittenExamManagerScreenState();
}

class _AdminWrittenExamManagerScreenState
    extends State<AdminWrittenExamManagerScreen> {
  final _service = WrittenQuestionService(apiClient);
  final _canvasKey = GlobalKey();
  final _marksController = TextEditingController();
  final _feedbackController = TextEditingController();
  List<Map<String, dynamic>> _submissions = [];
  List<Map<String, dynamic>> _strokes = [];
  String? _selectedId;
  String? _batchFilter;
  String _status = 'pending';
  String _color = 'red';
  double _brushWidth = 4;
  bool _loading = true;
  bool _saving = false;

  Map<String, dynamic>? get _selected {
    for (final item in _submissions) {
      if (item['id'] == _selectedId) return item;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadSubmissions();
  }

  @override
  void dispose() {
    _marksController.dispose();
    _feedbackController.dispose();
    super.dispose();
  }

  Future<void> _loadSubmissions() async {
    setState(() => _loading = true);
    try {
      final items = await _service.adminAnswers(
        batchId: _batchFilter,
        status: _status,
      );
      if (!mounted) return;
      setState(() {
        _submissions = items;
        final stillSelected = items.any((item) => item['id'] == _selectedId);
        _selectedId =
            stillSelected ? _selectedId : items.firstOrNull?['id'] as String?;
        _loadEditorValues(_selected);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Submission load হয়নি: $error')));
    }
  }

  void _select(Map<String, dynamic> item) {
    setState(() {
      _selectedId = item['id'] as String;
      _loadEditorValues(item);
    });
  }

  void _loadEditorValues(Map<String, dynamic>? item) {
    _marksController.text = item?['marks_awarded']?.toString() ?? '';
    _feedbackController.text = item?['feedback'] as String? ?? '';
    final saved = item?['strokes'] as List<dynamic>? ?? const [];
    _strokes = saved
        .whereType<Map>()
        .map((stroke) => Map<String, dynamic>.from(stroke))
        .toList();
  }

  void _startStroke(Offset position, Size size) {
    final point = _normalizedPoint(position, size);
    setState(() {
      _strokes = [
        ..._strokes,
        {
          'color': _color,
          'width': _brushWidth,
          'points': [point],
        },
      ];
    });
  }

  void _extendStroke(Offset position, Size size) {
    if (_strokes.isEmpty) return;
    final points = List<List<double>>.from(
      (_strokes.last['points'] as List<dynamic>).map(
        (point) => List<double>.from(point as List),
      ),
    )..add(_normalizedPoint(position, size));
    setState(() => _strokes.last = {..._strokes.last, 'points': points});
  }

  List<double> _normalizedPoint(Offset point, Size size) => [
        (point.dx / size.width).clamp(0, 1).toDouble(),
        (point.dy / size.height).clamp(0, 1).toDouble(),
      ];

  Future<void> _saveReview() async {
    final item = _selected;
    final marks = double.tryParse(_marksController.text.trim());
    final maximum = double.tryParse(item?['maximum_marks']?.toString() ?? '');
    if (item == null ||
        marks == null ||
        marks < 0 ||
        maximum == null ||
        marks > maximum) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('পূর্ণমানের মধ্যে সঠিক নম্বর দিন')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _service.reviewAnswer(
        submissionId: item['id'] as String,
        strokes: _strokes,
        marksAwarded: marks,
        feedback: _feedbackController.text.trim(),
      );
      await _loadSubmissions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('মূল্যায়ন save হয়েছে')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save হয়নি: $error')));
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
          title: const Text('Written Exam Manager'),
          actions: [
            IconButton(
              tooltip: 'Refresh submissions',
              onPressed: _loading ? null : _loadSubmissions,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(
                builder: (context, constraints) {
                  final queue = _buildQueue();
                  final editor = _buildEditor();
                  if (constraints.maxWidth >= 900) {
                    return Row(
                      children: [
                        SizedBox(width: 350, child: queue),
                        const VerticalDivider(width: 1),
                        Expanded(child: editor),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      SizedBox(height: 230, child: queue),
                      const Divider(height: 1),
                      Expanded(child: editor),
                    ],
                  );
                },
              ),
      );

  Widget _buildQueue() {
    final batches = <String, String>{};
    for (final item in _submissions) {
      batches[item['batch_id'].toString()] = item['batch_name'].toString();
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Column(
            children: [
              DropdownButtonFormField<String?>(
                value: _batchFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Exam batch',
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('সব batch'),
                  ),
                  for (final entry in batches.entries)
                    DropdownMenuItem<String?>(
                      value: entry.key,
                      child: Text(entry.value, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) {
                  setState(() => _batchFilter = value);
                  _loadSubmissions();
                },
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'pending', label: Text('Pending')),
                  ButtonSegment(value: 'reviewed', label: Text('Reviewed')),
                  ButtonSegment(value: 'all', label: Text('সব')),
                ],
                selected: {_status},
                onSelectionChanged: (values) {
                  setState(() => _status = values.first);
                  _loadSubmissions();
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: _submissions.isEmpty
              ? const Center(child: Text('কোনো written submission নেই'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                  itemCount: _submissions.length,
                  itemBuilder: (context, index) {
                    final item = _submissions[index];
                    final selected = item['id'] == _selectedId;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      color: selected ? const Color(0xFFE6F1EF) : null,
                      child: ListTile(
                        dense: true,
                        selected: selected,
                        title: Text(
                          item['display_name']?.toString() ?? 'শিক্ষার্থী',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${item['batch_name']} · ${item['exam_title']}\n${item['question_text']}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: item['marks_awarded'] == null
                            ? const Icon(Icons.pending_outlined,
                                color: Colors.orange)
                            : Text(
                                '${item['marks_awarded']}/${item['maximum_marks']}'),
                        onTap: () => _select(item),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildEditor() {
    final item = _selected;
    if (item == null) {
      return const Center(
          child: Text('মূল্যায়নের জন্য একটি submission নির্বাচন করুন'));
    }
    final imageUrl = item['image_url'] as String;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '${item['display_name']} · ${item['exam_title']}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          '${item['batch_name']} · ${item['question_text']}',
          style: const TextStyle(color: AppConstants.mutedText),
        ),
        const SizedBox(height: 12),
        _buildCanvas(imageUrl),
        const SizedBox(height: 10),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in const [
              ('red', Colors.red, 'ভুল / কাটুন'),
              ('green', Colors.green, 'সঠিক / টিক'),
              ('blue', Colors.blue, 'নোট'),
            ])
              ChoiceChip(
                selected: _color == entry.$1,
                avatar: CircleAvatar(backgroundColor: entry.$2, radius: 8),
                label: Text(entry.$3),
                onSelected: (_) => setState(() => _color = entry.$1),
              ),
            IconButton(
              tooltip: 'শেষ stroke মুছুন',
              onPressed: _strokes.isEmpty
                  ? null
                  : () => setState(() => _strokes.removeLast()),
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: 'সব marking মুছুন',
              onPressed: _strokes.isEmpty
                  ? null
                  : () => setState(() => _strokes.clear()),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        Row(
          children: [
            const Text('Pen'),
            Expanded(
              child: Slider(
                min: 2,
                max: 12,
                divisions: 5,
                value: _brushWidth,
                onChanged: (value) => setState(() => _brushWidth = value),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        TextField(
          controller: _marksController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'প্রাপ্ত নম্বর',
            suffixText: '/ ${item['maximum_marks']}',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _feedbackController,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(
            alignLabelWithHint: true,
            labelText: 'ব্যাখ্যা ও feedback',
            hintText: 'কোথায় সংশোধন প্রয়োজন তা লিখুন',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _saving ? null : _saveReview,
          icon: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(_saving ? 'Save হচ্ছে...' : 'মূল্যায়ন save করুন'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ],
    );
  }

  Widget _buildCanvas(String imageUrl) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: GestureDetector(
          onPanStart: (details) =>
              _startStroke(details.localPosition, _canvasSize()),
          onPanUpdate: (details) =>
              _extendStroke(details.localPosition, _canvasSize()),
          child: Stack(
            key: _canvasKey,
            alignment: Alignment.center,
            children: [
              Image.network(
                resolveWrittenImageUrl(imageUrl),
                width: double.infinity,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  height: 260,
                  child: Center(child: Icon(Icons.broken_image_outlined)),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(painter: WrittenStrokesPainter(_strokes)),
              ),
            ],
          ),
        ),
      );

  Size _canvasSize() {
    final box = _canvasKey.currentContext?.findRenderObject();
    return box is RenderBox ? box.size : Size.zero;
  }
}
