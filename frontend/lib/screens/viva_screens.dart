import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../services/speech_service.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/speech_playback_button.dart';

class VivaListScreen extends StatefulWidget {
  const VivaListScreen({super.key, this.service});

  final VivaService? service;

  @override
  State<VivaListScreen> createState() => _VivaListScreenState();
}

class _VivaListScreenState extends State<VivaListScreen> {
  static const _categories = <({String? value, String label})>[
    (value: null, label: 'সব'),
    (value: 'bcs', label: 'বিসিএস'),
    (value: 'bank', label: 'ব্যাংক'),
    (value: 'teacher_registration', label: 'শিক্ষক নিবন্ধন'),
    (value: 'bar_council', label: 'বার কাউন্সিল'),
    (value: 'non_cadre', label: 'নন ক্যাডার'),
    (value: 'government_job', label: 'সরকারি চাকরি'),
    (value: 'private_job', label: 'বেসরকারি চাকরি'),
  ];
  static const _bcsSubcategories = <({String? value, String label})>[
    (value: null, label: 'সব ক্যাডার'),
    (value: 'administration', label: 'প্রশাসন'),
    (value: 'foreign_service', label: 'পররাষ্ট্র'),
    (value: 'police', label: 'পুলিশ'),
    (value: 'customs', label: 'কাস্টম'),
    (value: 'health', label: 'স্বাস্থ্য'),
    (value: 'teacher', label: 'শিক্ষক'),
    (value: 'other', label: 'অন্যান্য'),
  ];

  final _searchController = TextEditingController();
  late Future<List<VivaInterview>> _vivas;
  String? _selectedCategory;
  String? _selectedBcsSubcategory;
  DateTimeRange? _dateRange;

  @override
  void initState() {
    super.initState();
    _vivas = (widget.service ?? VivaService(apiClient)).list();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const BrandHeader(),
        body: FutureBuilder<List<VivaInterview>>(
          future: _vivas,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                  child: Text('ভাইভা লোড করা যায়নি: ${snapshot.error}'));
            }
            final query = _searchController.text.trim().toLowerCase();
            final items =
                (snapshot.data ?? const <VivaInterview>[]).where((viva) {
              final matchesCategory = _selectedCategory == null ||
                  viva.category == _selectedCategory;
                final matchesSubcategory = _selectedCategory != 'bcs' ||
                  _selectedBcsSubcategory == null ||
                  viva.subcategory == _selectedBcsSubcategory;
              final matchesSearch = query.isEmpty ||
                  viva.title.toLowerCase().contains(query) ||
                  viva.summary.toLowerCase().contains(query) ||
                  viva.categoryLabel.toLowerCase().contains(query) ||
                  (viva.subcategoryLabel?.toLowerCase().contains(query) ??
                    false);
              final date = DateUtils.dateOnly(viva.publishedAt.toLocal());
              final matchesDate = _dateRange == null ||
                  (!date.isBefore(DateUtils.dateOnly(_dateRange!.start)) &&
                      !date.isAfter(DateUtils.dateOnly(_dateRange!.end)));
                return matchesCategory &&
                  matchesSubcategory &&
                  matchesSearch &&
                  matchesDate;
            }).toList();

            return LayoutBuilder(
              builder: (context, constraints) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const _VivaHeader(),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: 'ভাইভা খুঁজুন',
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'সার্চ মুছুন',
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(Icons.close),
                                ),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final category in _categories)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(category.label),
                                  selected: _selectedCategory == category.value,
                                  onSelected: (_) => setState(() {
                                    _selectedCategory = category.value;
                                    if (category.value != 'bcs') {
                                      _selectedBcsSubcategory = null;
                                    }
                                  }),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (_selectedCategory == 'bcs') ...[
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final subcategory in _bcsSubcategories)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(subcategory.label),
                                    selected: _selectedBcsSubcategory ==
                                        subcategory.value,
                                    onSelected: (_) => setState(
                                      () => _selectedBcsSubcategory =
                                          subcategory.value,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              final range = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now()
                                    .add(const Duration(days: 3650)),
                                initialDateRange: _dateRange,
                              );
                              if (range != null) {
                                setState(() => _dateRange = range);
                              }
                            },
                            icon: const Icon(Icons.date_range_outlined),
                            label: Text(_dateRange == null
                                ? 'তারিখ দিয়ে ফিল্টার'
                                : '${_formatDate(_dateRange!.start)} - ${_formatDate(_dateRange!.end)}'),
                          ),
                          if (_dateRange != null)
                            IconButton(
                              tooltip: 'তারিখ ফিল্টার সরান',
                              onPressed: () =>
                                  setState(() => _dateRange = null),
                              icon: const Icon(Icons.close),
                            ),
                          Text('${items.length}টি ভাইভা'),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (items.isEmpty)
                        const _EmptyVivaState()
                      else
                        for (final viva in items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _VivaListTile(viva: viva),
                          ),
                      if (constraints.maxWidth < 480)
                        const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
}

List<SpeechSegment> buildVivaSpeechSegments(VivaInterview viva) {
  final segments = <SpeechSegment>[];

  for (final turn in viva.turns) {
    final question = turn.question.trim();
    final answer = turn.answer.trim();

    if (question.isNotEmpty) {
      segments.add(
        SpeechSegment(
          text: question,
          gender: SpeechGender.male,
        ),
      );
    }

    if (answer.isNotEmpty) {
      segments.add(
        SpeechSegment(
          text: answer,
            gender: viva.candidateGender.trim().toLowerCase() == 'female'
              ? SpeechGender.female
              : SpeechGender.male,
        ),
      );
    }
  }

  return segments;
}

class VivaDetailScreen extends StatefulWidget {
  const VivaDetailScreen({required this.vivaId, this.service, super.key});

  final String vivaId;
  final VivaService? service;

  @override
  State<VivaDetailScreen> createState() => _VivaDetailScreenState();
}

class _VivaDetailScreenState extends State<VivaDetailScreen> {
  late Future<VivaInterview> _viva;

  @override
  void initState() {
    super.initState();
    _viva = (widget.service ?? VivaService(apiClient)).get(widget.vivaId);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF4F7FB),
        appBar: const BrandHeader(),
        body: FutureBuilder<VivaInterview>(
          future: _viva,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Center(
                child: Text('ভাইভাটি লোড করা যায়নি: ${snapshot.error ?? ''}'),
              );
            }
            final viva = snapshot.data!;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    _VivaDetailHeader(viva: viva),
                    const SizedBox(height: 18),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: SpeechPlaybackButton(
                          expanded: true,
                          label: 'ভাইভা শুনুন',
                          segments: buildVivaSpeechSegments(viva),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    for (var index = 0; index < viva.turns.length; index++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: _VivaTranscriptTurn(
                          turn: viva.turns[index],
                          index: index,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      );
}

class _VivaHeader extends StatelessWidget {
  const _VivaHeader();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4EC),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Icon(Icons.record_voice_over_outlined,
                color: AppConstants.primary, size: 36),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'রিয়েল ভাইভা',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'বিভিন্ন পদের অভিজ্ঞতা থেকে ভাইভা প্রশ্ন ও উত্তর অনুশীলন করুন।',
                    style: TextStyle(color: AppConstants.mutedText),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _VivaListTile extends StatelessWidget {
  const _VivaListTile({required this.viva});

  final VivaInterview viva;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => context.push('/vivas/${viva.id}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF4EC),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.record_voice_over_outlined,
                      color: AppConstants.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(viva.title,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Text(
                        viva.summary.isEmpty
                            ? viva.categoryLabel
                            : viva.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppConstants.mutedText, fontSize: 13),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '${viva.categoryLabel}${viva.subcategoryLabel == null ? '' : ' • ${viva.subcategoryLabel}'}  •  ${_formatDate(viva.publishedAt)}  •  ${viva.turnCount}টি প্রশ্ন',
                        style: const TextStyle(
                          color: AppConstants.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, color: AppConstants.primary),
              ],
            ),
          ),
        ),
      );
}

class _EmptyVivaState extends StatelessWidget {
  const _EmptyVivaState();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 16),
        child: Column(
          children: [
            const Icon(Icons.search_off_outlined,
                size: 42, color: AppConstants.mutedText),
            const SizedBox(height: 10),
            const Text('এই ফিল্টারে কোনো ভাইভা পাওয়া যায়নি'),
            const SizedBox(height: 4),
            Text('অন্য category বা search দিয়ে দেখুন।',
                style: TextStyle(color: AppConstants.mutedText)),
          ],
        ),
      );
}

class _VivaDetailHeader extends StatelessWidget {
  const _VivaDetailHeader({required this.viva});

  final VivaInterview viva;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            colors: [Color(0xFF1D2A6F), Color(0xFF2C7AEF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1D2A6F).withValues(alpha: 0.22),
              blurRadius: 20,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${viva.categoryLabel}${viva.subcategoryLabel == null ? '' : ' • ${viva.subcategoryLabel}'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.headphones_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              viva.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            if (viva.summary.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                viva.summary,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.88),
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.calendar_today_rounded, color: Colors.white70, size: 15),
                const SizedBox(width: 8),
                Text(
                  _formatDate(viva.publishedAt),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

class _VivaTranscriptTurn extends StatelessWidget {
  const _VivaTranscriptTurn({required this.turn, required this.index});

  final VivaTurn turn;
  final int index;

  static const _avatarColors = [
    Color(0xFFDBEBFF),
    Color(0xFFFFE7D5),
    Color(0xFFE2F7EC),
  ];

  static const _avatarForeground = [
    Color(0xFF1F5FBF),
    Color(0xFF9C5A2A),
    Color(0xFF1B7F58),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final interviewer = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: _avatarColors[index % _avatarColors.length],
                child: Icon(
                  Icons.record_voice_over_outlined,
                  color: _avatarForeground[index % _avatarForeground.length],
                  size: 23,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                turn.interviewer,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2E3A59),
                ),
              ),
            ],
          );
          final conversation = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFE3E8F3),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F6FF),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'ইন্টারভিউয়ার',
                        style: TextStyle(
                          color: Color(0xFF2A4E9A),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      turn.question,
                      style: const TextStyle(
                        height: 1.5,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1F2A37),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth < 540
                            ? (constraints.maxWidth - 50).clamp(0, 500)
                            : 540,
                      ),
                      child: Container(
                        key: const ValueKey('candidate-answer-bubble'),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFE3E8F3),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F9F4),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'ক্যান্ডিডেট',
                                style: TextStyle(
                                  color: Color(0xFF247C58),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              turn.answer,
                              style: const TextStyle(
                                height: 1.55,
                                fontSize: 15,
                                color: Color(0xFF1F2A37),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  CircleAvatar(
                    key: const ValueKey('candidate-answer-avatar'),
                    radius: 18,
                    backgroundColor: const Color(0xFFD9F4E8),
                    child: const Icon(
                      Icons.person_outline,
                      color: Color(0xFF1B7F58),
                      size: 21,
                    ),
                  ),
                ],
              ),
            ],
          );

          if (constraints.maxWidth < 620) {
            return Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor:
                          _avatarColors[index % _avatarColors.length],
                      child: Icon(
                        Icons.record_voice_over_outlined,
                        color: _avatarForeground[index % _avatarForeground.length],
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        turn.interviewer,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF2E3A59),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                conversation,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 92, child: interviewer),
              const SizedBox(width: 14),
              Expanded(child: conversation),
            ],
          );
        },
      );
}

String _formatDate(DateTime date) => '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
