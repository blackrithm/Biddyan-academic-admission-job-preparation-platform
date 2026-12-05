import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';

const _dashboardExamTypes = <String>[
  'SSC',
  'HSC',
  'Varsity',
  'Medical',
  'Engineering',
  'Agriculture',
  'BCS প্রস্তুতি',
  'শিক্ষক নিবন্ধন',
  'বার কাউন্সিল',
  'ব্যাংক জব',
  'সরকারি চাকরি',
  'নন-ক্যাডার',
];

List<String> _examTypesFromTopics(List<TopicNode> topics) {
  final examTypes = [..._dashboardExamTypes];
  for (final root in topics) {
    for (final topic in root.children) {
      final name = switch (topic.name) {
        'BCS' => 'BCS প্রস্তুতি',
        'Bank' => 'ব্যাংক জব',
        _ => topic.name,
      };
      if (!examTypes.contains(name)) examTypes.add(name);
    }
  }
  return examTypes;
}

String _filterTypeLabel(String value) => switch (value.trim()) {
      'BCS' => 'BCS প্রস্তুতি',
      'Bank' => 'ব্যাংক জব',
      'বিশ্ববিদ্যালয় ভর্তি' => 'Varsity',
      'মেডিকেল ভর্তি' => 'Medical',
      'ইঞ্জিনিয়ারিং ভর্তি' => 'Engineering',
      'SSC / HSC' => 'SSC',
      _ => value.trim(),
    };

List<String> _batchFilterTypes(
  List<TopicNode> topics,
  List<Map<String, dynamic>> batches,
) {
  final types = <String>{
    for (final type in _examTypesFromTopics(topics)) _filterTypeLabel(type),
  };
  for (final batch in batches) {
    final type = _filterTypeLabel(batch['exam_type']?.toString() ?? '');
    if (type.isNotEmpty) types.add(type);
  }
  return ['সব', ...types];
}

bool _matchesBatchType(Map<String, dynamic> batch, String selectedType) {
  if (selectedType == 'সব') return true;
  final type = batch['exam_type']?.toString().trim() ?? '';
  if (type == 'SSC / HSC' && selectedType == 'HSC') return true;
  return _filterTypeLabel(type) == selectedType;
}

const _batchQuestionTypes = ['সব', 'MCQ', 'Written'];

bool _matchesQuestionType(Map<String, dynamic> batch, String selectedType) {
  if (selectedType == 'সব') return true;
  final expected = selectedType.toLowerCase();
  final batchTypes = batch['question_types'];
  return batchTypes is Iterable &&
      batchTypes.any((type) => type.toString().toLowerCase() == expected);
}

class ExamBatchesScreen extends ConsumerStatefulWidget {
  const ExamBatchesScreen({super.key});

  @override
  ConsumerState<ExamBatchesScreen> createState() => _ExamBatchesScreenState();
}

class _ExamBatchesScreenState extends ConsumerState<ExamBatchesScreen> {
  late Future<List<Map<String, dynamic>>> _batches;
  late Future<List<TopicNode>> _topics;
  String _selectedExamType = 'সব';
  String _selectedQuestionType = 'সব';

  @override
  void initState() {
    super.initState();
    _batches = ExamService(apiClient).batchList();
    _topics = TopicService(apiClient).getTree();
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(authNotifierProvider).user != null;
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: const BrandHeader(),
      drawer: const BrandDrawer(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _batches,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text(snapshot.error.toString()));
              }
              final batches = snapshot.data ?? const [];
              if (batches.isEmpty) {
                return const Center(
                    child: Text('এখনো কোনো এক্সাম ব্যাচ প্রকাশ করা হয়নি।'));
              }
              return FutureBuilder<List<TopicNode>>(
                future: _topics,
                builder: (context, topicSnapshot) {
                  if (topicSnapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final types = _batchFilterTypes(
                    topicSnapshot.data ?? const [],
                    batches,
                  );
                  final questionTypes = _batchQuestionTypes;
                  final filteredBatches = batches
                      .where((batch) =>
                          _matchesBatchType(batch, _selectedExamType) &&
                          _matchesQuestionType(batch, _selectedQuestionType))
                      .toList();
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ব্যাচ খুঁজুন',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 2),
                                const Text('বিষয় ও প্রশ্নের ধরন বেছে নিন'),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color:
                                  AppConstants.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${filteredBatches.length}টি ব্যাচ',
                              style: const TextStyle(
                                  color: AppConstants.primary,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _BatchFilterPanel(
                        topicTypes: types,
                        questionTypes: questionTypes,
                        selectedTopicType: _selectedExamType,
                        selectedQuestionType: _selectedQuestionType,
                        resultCount: filteredBatches.length,
                        onTopicSelected: (type) =>
                            setState(() => _selectedExamType = type),
                        onQuestionTypeSelected: (type) =>
                            setState(() => _selectedQuestionType = type),
                      ),
                      const SizedBox(height: 16),
                      if (filteredBatches.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 32),
                          decoration: BoxDecoration(
                            color: AppConstants.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E9E8)),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.manage_search,
                                  size: 34,
                                  color: AppConstants.mutedText
                                      .withValues(alpha: 0.8)),
                              const SizedBox(height: 10),
                              const Text('এই ফিল্টারে কোনো ব্যাচ পাওয়া যায়নি',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              const Text(
                                  'অন্য বিষয় বা প্রশ্নের ধরন বেছে দেখুন।',
                                  textAlign: TextAlign.center),
                              if (_selectedExamType != 'সব' ||
                                  _selectedQuestionType != 'সব') ...[
                                const SizedBox(height: 12),
                                TextButton.icon(
                                  onPressed: () => setState(() {
                                    _selectedExamType = 'সব';
                                    _selectedQuestionType = 'সব';
                                  }),
                                  icon: const Icon(Icons.restart_alt),
                                  label: const Text('ফিল্টার মুছুন'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      for (final batch in filteredBatches)
                        _PublicBatchCard(
                          batch: batch,
                          onTap: () =>
                              context.push('/exam-batches/${batch['id']}'),
                          onPayNow: () =>
                              context.push('/exam-batches/${batch['id']}/pay'),
                        ),
                      if (!signedIn)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: OutlinedButton.icon(
                            onPressed: () => context.push('/account'),
                            icon: const Icon(Icons.login),
                            label: const Text('ব্যাচে যোগ দিতে sign in করুন'),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
      bottomNavigationBar: BrandBottomNavigation(
        selectedIndex: 2,
        onSelected: (index) => BrandBottomNavigation.navigate(context, index),
      ),
    );
  }
}

class MyExamBatchesScreen extends ConsumerStatefulWidget {
  const MyExamBatchesScreen({super.key});

  @override
  ConsumerState<MyExamBatchesScreen> createState() =>
      _MyExamBatchesScreenState();
}

class _MyExamBatchesScreenState extends ConsumerState<MyExamBatchesScreen> {
  late Future<List<Map<String, dynamic>>> _batches;
  String? _loadedUserId;

  @override
  void initState() {
    super.initState();
    _batches = Future.value(const <Map<String, dynamic>>[]);
  }

  void _reload() {
    setState(() => _batches = ExamService(apiClient).myBatches());
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authNotifierProvider).user;
    if (user == null) {
      _loadedUserId = null;
    } else if (_loadedUserId != user.userId) {
      _loadedUserId = user.userId;
      _batches = ExamService(apiClient).myBatches();
    }

    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: const BrandHeader(),
      drawer: const BrandDrawer(),
      body: user == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.groups_outlined,
                        size: 38, color: AppConstants.primary),
                    const SizedBox(height: 12),
                    const Text(
                      'আপনার ব্যাচ দেখতে সাইন ইন করুন',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => context.push(
                        '/account?redirect=${Uri.encodeComponent('/exam-batches/mine')}',
                      ),
                      icon: const Icon(Icons.login),
                      label: const Text('সাইন ইন'),
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _batches,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(snapshot.error.toString()),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _reload,
                              icon: const Icon(Icons.refresh),
                              label: const Text('আবার চেষ্টা করুন'),
                            ),
                          ],
                        ),
                      );
                    }
                    final batches = snapshot.data ?? const [];
                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text(
                          'Your Enrolled Batch',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 12),
                        if (batches.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 36),
                            child: Text(
                              'আপনি এখনো কোনো ব্যাচে যুক্ত হননি।',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        for (final batch in batches)
                          _PublicBatchCard(
                            batch: batch,
                            onTap: () =>
                                context.push('/exam-batches/${batch['id']}'),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
      bottomNavigationBar: BrandBottomNavigation(
        selectedIndex: 2,
        onSelected: (index) => BrandBottomNavigation.navigate(context, index),
      ),
    );
  }
}

class ExamBatchDetailScreen extends ConsumerStatefulWidget {
  const ExamBatchDetailScreen(
      {super.key, required this.batchId, this.autoEnroll = false});

  final String batchId;
  final bool autoEnroll;

  @override
  ConsumerState<ExamBatchDetailScreen> createState() =>
      _ExamBatchDetailScreenState();
}

class _ExamBatchDetailScreenState extends ConsumerState<ExamBatchDetailScreen> {
  late Future<Map<String, dynamic>> _details;
  bool _enrolling = false;

  @override
  void initState() {
    super.initState();
    _details = ExamService(apiClient).batchDetails(widget.batchId);
    if (widget.autoEnroll) {
      _autoEnrollWhenLoaded();
    }
  }

  Future<void> _autoEnrollWhenLoaded() async {
    try {
      final batch = await _details;
      if (batch['is_enrolled'] == true || !mounted) return;
      final price = double.tryParse(batch['price']?.toString() ?? '') ?? 0;
      if (price > 0) {
        await _payNow();
      } else {
        await _enroll();
      }
    } catch (_) {}
  }

  Future<void> _enroll() async {
    if (ref.read(authNotifierProvider).user == null) {
      final destination =
          Uri.encodeComponent('/exam-batches/${widget.batchId}?enroll=1');
      await context.push('/account?redirect=$destination');
      return;
    }
    setState(() => _enrolling = true);
    try {
      await ExamService(apiClient).enrollInBatch(widget.batchId);
      if (!mounted) return;
      setState(
          () => _details = ExamService(apiClient).batchDetails(widget.batchId));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _enrolling = false);
    }
  }

  Future<void> _payNow() async {
    if (ref.read(authNotifierProvider).user == null) {
      final destination = Uri.encodeComponent(
        '/exam-batches/${widget.batchId}/pay',
      );
      await context.push('/account?redirect=$destination');
      return;
    }
    await context.push('/exam-batches/${widget.batchId}/pay');
    if (mounted) {
      setState(
          () => _details = ExamService(apiClient).batchDetails(widget.batchId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: const BrandHeader(),
      drawer: const BrandDrawer(),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _details,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text(snapshot.error.toString()));
          }
          final batch = snapshot.data!;
          final enrolled = batch['is_enrolled'] == true;
          final price = double.tryParse(batch['price']?.toString() ?? '') ?? 0;
          final paymentRequest =
              batch['payment_request'] as Map<String, dynamic>?;
          final paymentStatus = paymentRequest?['status']?.toString();
          final demoExamIds =
              (batch['demo_exam_ids'] as List<dynamic>? ?? const [])
                  .map((id) => id.toString())
                  .toSet();
          final exams = (batch['exams'] as List<dynamic>? ?? const [])
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
          final displayedExamCount =
              int.tryParse(batch['exam_count']?.toString() ?? '') ??
                  exams.length;
          final originalPrice =
              double.tryParse(batch['original_price']?.toString() ?? '');
          final fullDescription =
              (batch['description'] as String? ?? '').trim();
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  _ExamBatchHero(
                    batch: batch,
                    examCount: displayedExamCount,
                    enrolled: enrolled,
                    price: price,
                    originalPrice: originalPrice,
                    paymentStatus: paymentStatus,
                    isLoading: _enrolling,
                    onPay: _payNow,
                    onEnroll: _enroll,
                  ),
                  if (fullDescription.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _BatchFullDescription(description: fullDescription),
                  ],
                  const SizedBox(height: 28),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ব্যাচের পরীক্ষাসমূহ',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'সময়সূচি ও পরীক্ষার বিবরণ',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      _ExamInfoChip(
                        icon: Icons.quiz_outlined,
                        label: '${exams.length}টি পরীক্ষা',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (exams.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppConstants.surface,
                        border: Border.all(color: const Color(0xFFE2E9E8)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.event_busy_outlined,
                              color: AppConstants.mutedText),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'এই ব্যাচে এখনো কোনো পরীক্ষা যোগ করা হয়নি।',
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final exam in exams)
                    _BatchExamTile(
                      exam: exam,
                      enrolled: enrolled,
                      isDemo: demoExamIds.contains(exam['id']?.toString()),
                      batchId: batch['id'].toString(),
                      hasWritten: batch['batch_question_type'] == 'written' ||
                          batch['batch_question_type'] == 'both' ||
                          ((batch['question_types'] as List<dynamic>? ??
                                  const [])
                              .contains('written')),
                    ),
                ],
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: BrandBottomNavigation(
        selectedIndex: 2,
        onSelected: (index) => BrandBottomNavigation.navigate(context, index),
      ),
    );
  }
}

class _ExamBatchHero extends StatelessWidget {
  const _ExamBatchHero({
    required this.batch,
    required this.examCount,
    required this.enrolled,
    required this.price,
    required this.originalPrice,
    required this.paymentStatus,
    required this.isLoading,
    required this.onPay,
    required this.onEnroll,
  });

  final Map<String, dynamic> batch;
  final int examCount;
  final bool enrolled;
  final double price;
  final double? originalPrice;
  final String? paymentStatus;
  final bool isLoading;
  final VoidCallback onPay;
  final VoidCallback onEnroll;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          final imageUrl = batch['image_url'] as String?;
          final image = SizedBox(
            width: double.infinity,
            height: isWide ? 260 : 205,
            child: _BatchImage(
              imageUrl: imageUrl,
              width: constraints.maxWidth,
              height: isWide ? 260 : 205,
            ),
          );
          final details = Padding(
            padding: EdgeInsets.all(isWide ? 28 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    const _ExamInfoChip(
                      icon: Icons.auto_awesome_outlined,
                      label: 'EXAM BATCH',
                    ),
                    const Spacer(),
                    if (enrolled)
                      const _BatchStatePill(
                        label: 'Enrolled',
                        icon: Icons.verified_outlined,
                        color: Color(0xFF167A53),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  batch['name'] as String? ?? '',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontSize: isWide ? 30 : 24,
                        height: 1.18,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ExamInfoChip(
                      icon: Icons.category_outlined,
                      label: batch['exam_type']?.toString().isNotEmpty == true
                          ? batch['exam_type'].toString()
                          : 'সাধারণ',
                    ),
                    _ExamInfoChip(
                      icon: Icons.people_outline,
                      label: '${batch['enrolled_count'] ?? 0} জন শিক্ষার্থী',
                    ),
                    _ExamInfoChip(
                      icon: Icons.quiz_outlined,
                      label: '$examCountটি পরীক্ষা',
                    ),
                  ],
                ),
                if ((batch['short_description'] as String? ?? '')
                    .trim()
                    .isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    batch['short_description'] as String,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
                const SizedBox(height: 22),
                const Divider(height: 1),
                const SizedBox(height: 18),
                if (!enrolled && price > 0 && paymentStatus == 'pending')
                  const _PaymentReviewNotice()
                else if (enrolled)
                  const _BatchStatePill(
                    label: 'আপনি এই ব্যাচে যুক্ত আছেন',
                    icon: Icons.check_circle_outline,
                    color: Color(0xFF167A53),
                  )
                else
                  Wrap(
                    spacing: 18,
                    runSpacing: 14,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            price > 0 ? 'ব্যাচ ফি' : 'প্রবেশমূল্য',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 2),
                          _BatchPrice(
                            price: price,
                            originalPrice: originalPrice,
                            compact: !isWide,
                          ),
                        ],
                      ),
                      FilledButton.icon(
                        onPressed: isLoading
                            ? null
                            : price > 0
                                ? onPay
                                : onEnroll,
                        icon: isLoading
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(price > 0
                                ? Icons.lock_open_outlined
                                : Icons.add),
                        label: Text(
                          price > 0
                              ? paymentStatus == 'failed'
                                  ? 'আবার পেমেন্ট করুন'
                                  : 'ব্যাচে যোগ দিন'
                              : 'বিনামূল্যে যোগ দিন',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: price > 0
                              ? AppConstants.accent
                              : AppConstants.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 46),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          );

          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [image, details],
          );

          return DecoratedBox(
            decoration: BoxDecoration(
              color: AppConstants.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E9E8)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A00343A),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: content,
            ),
          );
        },
      );
}

class _BatchFullDescription extends StatelessWidget {
  const _BatchFullDescription({required this.description});

  final String description;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'বিস্তারিত',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      );
}

class _BatchPrice extends StatelessWidget {
  const _BatchPrice({
    required this.price,
    this.originalPrice,
    this.compact = false,
  });

  final double price;
  final double? originalPrice;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (price <= 0) {
      return Text(
        'ফ্রি',
        style: TextStyle(
          color: AppConstants.primary,
          fontSize: compact ? 17 : 24,
          fontWeight: FontWeight.w800,
        ),
      );
    }
    final hasDiscount = originalPrice != null && originalPrice! > price;
    final discountPercent = hasDiscount
        ? ((originalPrice! - price) / originalPrice! * 100).round()
        : 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasDiscount)
          Wrap(
            spacing: 7,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _formatPrice(originalPrice!),
                style: const TextStyle(
                  color: AppConstants.mutedText,
                  fontSize: 12,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
              Text(
                '$discountPercent% ছাড়',
                style: const TextStyle(
                  color: Color(0xFF167A53),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        Text(
          _formatPrice(price),
          style: TextStyle(
            color: AppConstants.primary,
            fontSize: compact ? 18 : 24,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _ExamInfoChip extends StatelessWidget {
  const _ExamInfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF3F2),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: AppConstants.primary),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: AppConstants.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}

class _BatchStatePill extends StatelessWidget {
  const _BatchStatePill({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}

class _PaymentReviewNotice extends StatelessWidget {
  const _PaymentReviewNotice();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF6DF),
          border: Border.all(color: const Color(0xFFF0D28A)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          children: [
            Icon(Icons.hourglass_top, color: Color(0xFF9A6900), size: 19),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'পেমেন্ট যাচাই চলছে',
                    style: TextStyle(
                      color: Color(0xFF765000),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Admin approve করলে ব্যাচে যুক্ত হবেন।',
                    style: TextStyle(color: Color(0xFF765000), fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _BatchExamTile extends StatelessWidget {
  const _BatchExamTile(
      {required this.exam,
      required this.enrolled,
      required this.isDemo,
      required this.batchId,
      required this.hasWritten});

  final Map<String, dynamic> exam;
  final bool enrolled;
  final bool isDemo;
  final String batchId;
  final bool hasWritten;

  @override
  Widget build(BuildContext context) {
    final startsAt = DateTime.parse(exam['starts_at'] as String).toLocal();
    final endsAt = DateTime.parse(exam['ends_at'] as String).toLocal();
    final now = DateTime.now();
    final isLive = !now.isBefore(startsAt) && now.isBefore(endsAt);
    final isUpcoming = now.isBefore(startsAt);
    final state = isUpcoming
        ? 'আসন্ন'
        : isLive
            ? 'এখন চলছে'
            : 'সময় শেষ';
    final stateColor = isLive
        ? const Color(0xFF167A53)
        : isUpcoming
            ? AppConstants.primary
            : AppConstants.mutedText;
    final canStart = isLive && (enrolled || isDemo);
    final details = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: stateColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            isLive
                ? Icons.play_circle_outline
                : isUpcoming
                    ? Icons.event_outlined
                    : Icons.task_alt_outlined,
            color: stateColor,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${exam['title'] as String? ?? ''}${isDemo ? '  ·  DEMO' : ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppConstants.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${_formatDate(startsAt)}  ·  ${exam['duration_minutes']} মিনিট  ·  ${exam['question_count']} প্রশ্ন',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppConstants.mutedText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final statePill = _BatchStatePill(
      label: state,
      icon: isLive
          ? Icons.circle
          : isUpcoming
              ? Icons.schedule
              : Icons.check_circle_outline,
      color: stateColor,
    );
    final examAction = canStart
        ? FilledButton.icon(
            onPressed: () => context.push('/exam/${exam['id']}'),
            icon: const Icon(Icons.arrow_forward, size: 17),
            label: Text(isDemo && !enrolled ? 'Demo দিন' : 'পরীক্ষা দিন'),
            style: FilledButton.styleFrom(
              backgroundColor: AppConstants.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          )
        : null;
    final topicId = exam['topic_id']?.toString();
    final writtenAction = canStart && hasWritten && topicId != null
        ? OutlinedButton.icon(
            onPressed: () => context.push(Uri(
              path: '/written-practice',
              queryParameters: {
                'topicId': topicId,
                'topicName': exam['topic_name']?.toString() ?? 'লিখিত পরীক্ষা',
                'mode': 'exam',
                'examId': exam['id'].toString(),
                'batchId': batchId,
              },
            ).toString()),
            icon: const Icon(Icons.camera_alt_outlined, size: 17),
            label: const Text('লিখিত উত্তর'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppConstants.primary,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          )
        : null;
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      children: [
        if (examAction != null) examAction,
        if (writtenAction != null) writtenAction,
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 620;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: AppConstants.surface,
            border: Border.all(color: const Color(0xFFE2E9E8)),
            borderRadius: BorderRadius.circular(11),
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    details,
                    const SizedBox(height: 13),
                    Row(
                      children: [
                        statePill,
                        const Spacer(),
                        if (canStart) Flexible(child: actions),
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: details),
                    const SizedBox(width: 18),
                    statePill,
                    if (canStart) ...[
                      const SizedBox(width: 12),
                      actions,
                    ],
                  ],
                ),
        );
      },
    );
  }
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

String _formatPrice(double price) =>
    '৳${price.toStringAsFixed(price.truncateToDouble() == price ? 0 : 2)}';

String _batchPriceLabel(Map<String, dynamic> batch) {
  final price = double.tryParse(batch['price']?.toString() ?? '') ?? 0;
  return price > 0 ? _formatPrice(price) : 'Free';
}

class AdminExamBatchesScreen extends StatefulWidget {
  const AdminExamBatchesScreen({super.key});

  @override
  State<AdminExamBatchesScreen> createState() => _AdminExamBatchesScreenState();
}

class _AdminExamBatchesScreenState extends State<AdminExamBatchesScreen> {
  late Future<List<Map<String, dynamic>>> _batches;
  late Future<List<Exam>> _exams;
  late Future<List<TopicNode>> _topics;
  List<Map<String, dynamic>>? _orderedBatches;
  String _selectedExamType = 'সব';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _orderedBatches = null;
    _batches = ExamService(apiClient).batchList();
    _exams = ExamService(apiClient).list(useMockDataOnError: false);
    _topics = TopicService(apiClient).getTree();
  }

  Future<void> _createBatch() async {
    final exams = await _exams;
    final examTypes = _examTypesFromTopics(await _topics);
    if (!mounted) return;
    final created = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _CreateExamBatchDialog(exams: exams, examTypes: examTypes),
    );
    if (created == true && mounted) setState(_load);
  }

  Future<void> _editBatch(
    Map<String, dynamic> batch,
    List<Exam> exams,
    List<String> examTypes,
  ) async {
    try {
      final batchId = batch['id'].toString();
      final details = await ExamService(apiClient).batchDetails(batchId);
      final types = [...examTypes];
      final existingType = details['exam_type']?.toString() ?? '';
      if (existingType.isNotEmpty && !types.contains(existingType)) {
        types.add(existingType);
      }
      if (!mounted) return;
      final updated = await showDialog<bool>(
        context: context,
        builder: (context) => _CreateExamBatchDialog(
          exams: exams,
          examTypes: types,
          initialBatch: details,
        ),
      );
      if (updated == true && mounted) setState(_load);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ব্যাচের তথ্য লোড করা যায়নি: $error')),
        );
      }
    }
  }

  Future<void> _reorderBatches(
    List<Map<String, dynamic>> batches,
    List<Map<String, dynamic>> visibleBatches,
    int oldIndex,
    int newIndex,
  ) async {
    if (newIndex > oldIndex) newIndex -= 1;
    if (oldIndex == newIndex) return;

    final reorderedVisible = [...visibleBatches];
    final movedBatch = reorderedVisible.removeAt(oldIndex);
    reorderedVisible.insert(newIndex, movedBatch);
    final visibleIds =
        reorderedVisible.map((batch) => batch['id'].toString()).toSet();
    final positions = <int>[
      for (var index = 0; index < batches.length; index++)
        if (visibleIds.contains(batches[index]['id'].toString())) index,
    ];
    final reorderedAll = [...batches];
    for (var index = 0; index < positions.length; index++) {
      reorderedAll[positions[index]] = reorderedVisible[index];
    }
    setState(() => _orderedBatches = reorderedAll);

    try {
      await ExamService(apiClient).reorderBatches(
        reorderedAll.map((batch) => batch['id'].toString()).toList(),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _orderedBatches = batches);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('সাজানো সংরক্ষণ করা যায়নি: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('এক্সাম ব্যাচ পরিচালনা'),
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _batches,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text(snapshot.error.toString()));
            }
            final batches = _orderedBatches ?? snapshot.data ?? const [];
            return FutureBuilder<List<TopicNode>>(
              future: _topics,
              builder: (context, topicSnapshot) {
                if (topicSnapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                return FutureBuilder<List<Exam>>(
                  future: _exams,
                  builder: (context, examSnapshot) {
                    if (examSnapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (examSnapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('পরীক্ষার তালিকা লোড করা যায়নি।'),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: () => setState(_load),
                              icon: const Icon(Icons.refresh),
                              label: const Text('আবার চেষ্টা করুন'),
                            ),
                          ],
                        ),
                      );
                    }
                    final examTypes = _batchFilterTypes(
                      topicSnapshot.data ?? const [],
                      batches,
                    );
                    final filtered = batches
                        .where((batch) =>
                            _matchesBatchType(batch, _selectedExamType))
                        .toList();
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: _createBatch,
                              icon: const Icon(Icons.add),
                              label: const Text('নতুন ব্যাচ'),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 42,
                          child: ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final type in examTypes)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(type),
                                    selected: _selectedExamType == type,
                                    onSelected: (_) => setState(
                                        () => _selectedExamType = type),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: batches.isEmpty
                              ? const Center(
                                  child: Text('কোনো exam batch তৈরি হয়নি।'))
                              : filtered.isEmpty
                                  ? const Center(
                                      child:
                                          Text('এই ধরনের কোনো exam batch নেই।'))
                                  : ReorderableListView.builder(
                                      padding: const EdgeInsets.all(16),
                                      buildDefaultDragHandles: false,
                                      itemCount: filtered.length,
                                      onReorder: (oldIndex, newIndex) =>
                                          _reorderBatches(
                                        batches,
                                        filtered,
                                        oldIndex,
                                        newIndex,
                                      ),
                                      itemBuilder: (context, index) {
                                        final batch = filtered[index];
                                        return Card(
                                          key: ValueKey(batch['id'].toString()),
                                          margin:
                                              const EdgeInsets.only(bottom: 10),
                                          child: ListTile(
                                            leading: _BatchImage(
                                                imageUrl: batch['image_url']
                                                    as String?),
                                            title: Text(
                                                batch['name'] as String? ?? '',
                                                style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.w700)),
                                            subtitle: Text(
                                                '${batch['exam_type'] ?? ''}  •  ${batch['exam_count'] ?? 0}টি পরীক্ষা  •  ${batch['enrolled_count'] ?? 0} জন enrolled  •  ${_batchPriceLabel(batch)}'),
                                            trailing: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  tooltip: 'সম্পাদনা',
                                                  onPressed: () => _editBatch(
                                                    batch,
                                                    examSnapshot.data ??
                                                        const [],
                                                    examTypes.skip(1).toList(),
                                                  ),
                                                  icon: const Icon(
                                                      Icons.edit_outlined),
                                                ),
                                                ReorderableDragStartListener(
                                                  index: index,
                                                  child: const Padding(
                                                    padding:
                                                        EdgeInsets.symmetric(
                                                            horizontal: 8),
                                                    child:
                                                        Icon(Icons.drag_handle),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      );
}

class _CreateExamBatchDialog extends StatefulWidget {
  const _CreateExamBatchDialog({
    required this.exams,
    required this.examTypes,
    this.initialBatch,
  });

  final List<Exam> exams;
  final List<String> examTypes;
  final Map<String, dynamic>? initialBatch;

  @override
  State<_CreateExamBatchDialog> createState() => _CreateExamBatchDialogState();
}

class _CreateExamBatchDialogState extends State<_CreateExamBatchDialog> {
  final _name = TextEditingController();
  final _shortDescription = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _originalPrice = TextEditingController();
  final _examCountOverride = TextEditingController();
  final _enrolledCountOverride = TextEditingController();
  String _type = _dashboardExamTypes.first;
  String _batchQuestionType = 'both';
  Exam? _selectedExam;
  DateTime _scheduledAt = DateTime.now().add(const Duration(days: 1));
  final List<Map<String, String>> _scheduledExams = [];
  String? _imageUrl;
  bool _isPaid = false;
  final Set<String> _demoExamIds = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final batch = widget.initialBatch;
    if (batch == null) return;
    _name.text = batch['name'] as String? ?? '';
    _shortDescription.text = batch['short_description'] as String? ?? '';
    _description.text = batch['description'] as String? ?? '';
    _type = batch['exam_type'] as String? ?? _type;
    _batchQuestionType =
        batch['batch_question_type'] as String? ?? _batchQuestionType;
    _imageUrl = batch['image_url'] as String?;
    final batchPrice = double.tryParse(batch['price']?.toString() ?? '') ?? 0;
    _isPaid = batchPrice > 0;
    _price.text = batchPrice > 0 ? batchPrice.toString() : '';
    _originalPrice.text = batch['original_price']?.toString() ?? '';
    _examCountOverride.text = batch['exam_count_override']?.toString() ?? '';
    _enrolledCountOverride.text =
        batch['enrolled_count_override']?.toString() ?? '';
    _demoExamIds.addAll(
      (batch['demo_exam_ids'] as List<dynamic>? ?? const [])
          .map((id) => id.toString()),
    );
    for (final item in batch['exams'] as List<dynamic>? ?? const []) {
      final exam = Map<String, dynamic>.from(item as Map);
      final examId = (exam['id'] ?? exam['exam_id'])?.toString() ?? '';
      final startsAt = exam['starts_at']?.toString() ?? '';
      if (examId.isNotEmpty && startsAt.isNotEmpty) {
        _scheduledExams.add({'examId': examId, 'startsAt': startsAt});
      }
    }
  }

  Future<void> _pickImage() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 900,
      imageQuality: 75,
    );
    if (image == null || !mounted) return;
    try {
      final bytes = await image.readAsBytes();
      final extension = image.name.split('.').last.toLowerCase();
      final mimeType = switch (extension) {
        'png' => 'png',
        'webp' => 'webp',
        'gif' => 'gif',
        _ => 'jpeg',
      };
      setState(() =>
          _imageUrl = 'data:image/$mimeType;base64,${base64Encode(bytes)}');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ছবি লোড করা যায়নি: $error')),
        );
      }
    }
  }

  Future<void> _pickSchedule() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledAt,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_scheduledAt));
    if (time == null) return;
    setState(() => _scheduledAt =
        DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _scheduledExams.isEmpty) return;
    final price = _isPaid ? double.tryParse(_price.text.trim()) : 0.0;
    if (price == null || price < 0 || (_isPaid && price == 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paid ব্যাচের জন্য সঠিক মূল্য লিখুন।')),
      );
      return;
    }
    final originalPriceText = _originalPrice.text.trim();
    final originalPrice = !_isPaid || originalPriceText.isEmpty
        ? null
        : double.tryParse(originalPriceText);
    final examCountText = _examCountOverride.text.trim();
    final examCountOverride =
        examCountText.isEmpty ? null : int.tryParse(examCountText);
    final enrolledCountText = _enrolledCountOverride.text.trim();
    final enrolledCountOverride =
        enrolledCountText.isEmpty ? null : int.tryParse(enrolledCountText);
    if ((_isPaid &&
            originalPriceText.isNotEmpty &&
            (originalPrice == null || originalPrice < price)) ||
        (examCountText.isNotEmpty &&
            (examCountOverride == null || examCountOverride < 0)) ||
        (enrolledCountText.isNotEmpty &&
            (enrolledCountOverride == null || enrolledCountOverride < 0))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'মূল মূল্য অফার মূল্যের চেয়ে বেশি এবং মোট সংখ্যা ০ বা তার বেশি দিন।',
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final service = ExamService(apiClient);
      final values = {
        'name': _name.text.trim(),
        'examType': _type,
        'batchQuestionType': _batchQuestionType,
        'shortDescription': _shortDescription.text.trim(),
        'description': _description.text.trim(),
        'price': price,
        'originalPrice': originalPrice,
        'examCountOverride': examCountOverride,
        'enrolledCountOverride': enrolledCountOverride,
        'demoExamIds': _demoExamIds.toList(),
        'imageUrl': _imageUrl,
        'exams': _scheduledExams,
      };
      final existingBatch = widget.initialBatch;
      if (existingBatch == null) {
        await service.createBatch(
          name: values['name']! as String,
          examType: values['examType']! as String,
          batchQuestionType: values['batchQuestionType']! as String,
          shortDescription: values['shortDescription']! as String,
          description: values['description']! as String,
          price: values['price']! as double,
          originalPrice: values['originalPrice'] as double?,
          examCountOverride: values['examCountOverride'] as int?,
          enrolledCountOverride: values['enrolledCountOverride'] as int?,
          demoExamIds: values['demoExamIds']! as List<String>,
          imageUrl: values['imageUrl'] as String?,
          exams: values['exams']! as List<Map<String, String>>,
        );
      } else {
        await service.updateBatch(
          batchId: existingBatch['id'].toString(),
          name: values['name']! as String,
          examType: values['examType']! as String,
          batchQuestionType: values['batchQuestionType']! as String,
          shortDescription: values['shortDescription']! as String,
          description: values['description']! as String,
          price: values['price']! as double,
          originalPrice: values['originalPrice'] as double?,
          examCountOverride: values['examCountOverride'] as int?,
          enrolledCountOverride: values['enrolledCountOverride'] as int?,
          demoExamIds: values['demoExamIds']! as List<String>,
          imageUrl: values['imageUrl'] as String?,
          exams: values['exams']! as List<Map<String, String>>,
        );
      }
      if (mounted) Navigator.pop(context, true);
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
  void dispose() {
    _name.dispose();
    _shortDescription.dispose();
    _description.dispose();
    _price.dispose();
    _originalPrice.dispose();
    _examCountOverride.dispose();
    _enrolledCountOverride.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
            widget.initialBatch == null ? 'নতুন exam batch' : 'ব্যাচ সম্পাদনা'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                    controller: _name,
                    decoration:
                        const InputDecoration(labelText: 'ব্যাচের নাম')),
                const SizedBox(height: 12),
                TextField(
                  controller: _shortDescription,
                  maxLength: 160,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'সংক্ষিপ্ত বর্ণনা',
                    helperText: 'ব্যাচের কার্ডে দেখাবে',
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Free')),
                    ButtonSegment(value: true, label: Text('Paid')),
                  ],
                  selected: {_isPaid},
                  onSelectionChanged: (selection) =>
                      setState(() => _isPaid = selection.first),
                ),
                if (_isPaid) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _originalPrice,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'মূল মূল্য (৳)',
                      prefixText: '৳ ',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _price,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'ডিসকাউন্টেড / অফার মূল্য (৳)',
                      prefixText: '৳ ',
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    _BatchImage(imageUrl: _imageUrl, width: 84, height: 68),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _saving ? null : _pickImage,
                            icon: const Icon(Icons.image_outlined),
                            label: Text(_imageUrl == null
                                ? 'ছবি আপলোড করুন'
                                : 'ছবি পরিবর্তন করুন'),
                          ),
                          if (_imageUrl != null)
                            TextButton.icon(
                              onPressed: _saving
                                  ? null
                                  : () => setState(() => _imageUrl = null),
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('ছবি সরান'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _type,
                  decoration: const InputDecoration(labelText: 'পরীক্ষার ধরন'),
                  items: [
                    for (final type in widget.examTypes)
                      DropdownMenuItem(value: type, child: Text(type))
                  ],
                  onChanged: (value) =>
                      setState(() => _type = value ?? widget.examTypes.first),
                ),
                const SizedBox(height: 10),
                const Text(
                  'প্রশ্নের ধরন',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'mcq', label: Text('MCQ')),
                    ButtonSegment(value: 'written', label: Text('Written')),
                    ButtonSegment(value: 'both', label: Text('Both')),
                  ],
                  selected: {_batchQuestionType},
                  onSelectionChanged: _saving
                      ? null
                      : (selection) =>
                          setState(() => _batchQuestionType = selection.first),
                  showSelectedIcon: false,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _examCountOverride,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'মোট পরীক্ষা',
                          hintText: 'Auto',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _enrolledCountOverride,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'মোট Enrolled',
                          hintText: 'Auto',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                    controller: _description,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'বিস্তারিত বর্ণনা',
                      helperText: 'Details পেজে পুরো বর্ণনা দেখাবে',
                    )),
                const Divider(height: 28),
                DropdownButtonFormField<Exam>(
                  value: _selectedExam,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'ব্যাচে পরীক্ষা যোগ করুন'),
                  items: [
                    for (final exam in widget.exams.where((exam) =>
                        !_scheduledExams
                            .any((item) => item['examId'] == exam.id)))
                      DropdownMenuItem(
                          value: exam,
                          child: Text(exam.title,
                              overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (value) => setState(() => _selectedExam = value),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                    onPressed: _pickSchedule,
                    icon: const Icon(Icons.calendar_month),
                    label: Text(_formatDate(_scheduledAt))),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _selectedExam == null
                        ? null
                        : () {
                            setState(() {
                              _scheduledExams.add({
                                'examId': _selectedExam!.id,
                                'startsAt':
                                    _scheduledAt.toUtc().toIso8601String()
                              });
                              _selectedExam = null;
                            });
                          },
                    icon: const Icon(Icons.add),
                    label: const Text('তালিকায় যোগ করুন'),
                  ),
                ),
                for (var index = 0; index < _scheduledExams.length; index++)
                  ListTile(
                    dense: true,
                    title: Text(widget.exams
                        .firstWhere((exam) =>
                            exam.id == _scheduledExams[index]['examId'])
                        .title),
                    subtitle: Text(_formatDate(
                        DateTime.parse(_scheduledExams[index]['startsAt']!)
                            .toLocal())),
                    trailing: IconButton(
                      tooltip: 'সরান',
                      onPressed: () => setState(() {
                        _demoExamIds.remove(_scheduledExams[index]['examId']);
                        _scheduledExams.removeAt(index);
                      }),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                if (_isPaid && _scheduledExams.isNotEmpty) ...[
                  const Divider(height: 24),
                  const Text('Paid course-এ কোন পরীক্ষাগুলো demo থাকবে?'),
                  for (final scheduled in _scheduledExams)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _demoExamIds.contains(scheduled['examId']),
                      title: Text(
                        widget.exams
                            .firstWhere(
                                (exam) => exam.id == scheduled['examId'])
                            .title,
                      ),
                      subtitle:
                          const Text('Payment ছাড়াই demo হিসেবে খোলা থাকবে'),
                      onChanged: (selected) => setState(() {
                        final id = scheduled['examId']!;
                        if (selected == true) {
                          _demoExamIds.add(id);
                        } else {
                          _demoExamIds.remove(id);
                        }
                      }),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: _saving ? null : () => Navigator.pop(context, false),
              child: const Text('বাতিল')),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(widget.initialBatch == null
                    ? 'ব্যাচ তৈরি করুন'
                    : 'পরিবর্তন সংরক্ষণ'),
          ),
        ],
      );
}

class _BatchFilterPanel extends StatelessWidget {
  const _BatchFilterPanel({
    required this.topicTypes,
    required this.questionTypes,
    required this.selectedTopicType,
    required this.selectedQuestionType,
    required this.resultCount,
    required this.onTopicSelected,
    required this.onQuestionTypeSelected,
  });

  final List<String> topicTypes;
  final List<String> questionTypes;
  final String selectedTopicType;
  final String selectedQuestionType;
  final int resultCount;
  final ValueChanged<String> onTopicSelected;
  final ValueChanged<String> onQuestionTypeSelected;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppConstants.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE0E8E7)),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0800343A), blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.tune, size: 18, color: AppConstants.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('ফিল্টার',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                Text(
                  '$resultCountটি ফলাফল',
                  style: const TextStyle(
                      color: AppConstants.mutedText, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _BatchFilterGroup(
              icon: Icons.category_outlined,
              title: 'বিষয়',
              options: topicTypes,
              selected: selectedTopicType,
              onSelected: onTopicSelected,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: Color(0xFFE9EEED)),
            ),
            _BatchFilterGroup(
              icon: Icons.quiz_outlined,
              title: 'প্রশ্নের ধরন',
              options: questionTypes,
              selected: selectedQuestionType,
              onSelected: onQuestionTypeSelected,
            ),
          ],
        ),
      );
}

class _BatchFilterGroup extends StatelessWidget {
  const _BatchFilterGroup({
    required this.icon,
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final IconData icon;
  final String title;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppConstants.mutedText),
              const SizedBox(width: 6),
              Text(title,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final option in options)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(option),
                      selected: selected == option,
                      onSelected: (_) => onSelected(option),
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        color: selected == option
                            ? AppConstants.primary
                            : AppConstants.mutedText,
                        fontWeight: selected == option
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontSize: 13,
                      ),
                      selectedColor: const Color(0xFFDCEDEC),
                      backgroundColor: const Color(0xFFF4F7F6),
                      side: BorderSide(
                        color: selected == option
                            ? const Color(0xFFB9D7D4)
                            : const Color(0xFFE3EAE9),
                      ),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
}

class _PublicBatchCard extends StatelessWidget {
  const _PublicBatchCard({
    required this.batch,
    required this.onTap,
    this.onPayNow,
  });

  final Map<String, dynamic> batch;
  final VoidCallback onTap;
  final VoidCallback? onPayNow;

  @override
  Widget build(BuildContext context) {
    final shortDescription =
        (batch['short_description'] as String? ?? '').trim();
    final description = shortDescription.isNotEmpty
        ? shortDescription
        : (batch['description'] as String? ?? '').trim();
    final price = double.tryParse(batch['price']?.toString() ?? '') ?? 0;
    final originalPrice =
        double.tryParse(batch['original_price']?.toString() ?? '');
    final hasDemo =
        (batch['demo_exam_ids'] as Iterable? ?? const []).isNotEmpty;
    final questionTypes = (batch['question_types'] as Iterable? ?? const [])
        .map((type) => type.toString().toLowerCase())
        .toSet();
    final metrics = Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        _BatchMetric(
          icon: Icons.assignment_outlined,
          label: '${batch['exam_count'] ?? 0}টি পরীক্ষা',
        ),
        _BatchMetric(
          icon: Icons.groups_outlined,
          label: '${batch['enrolled_count'] ?? 0} জন enrolled',
        ),
        if (hasDemo)
          const _BatchMetric(
            icon: Icons.play_circle_outline,
            label: 'ডেমো আছে',
          ),
        for (final type in questionTypes)
          _BatchTag(
            label: type == 'mcq'
                ? 'MCQ'
                : type == 'written'
                    ? 'Written'
                    : type.toUpperCase(),
          ),
      ],
    );
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          batch['name'] as String? ?? '',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16,
            height: 1.25,
            fontWeight: FontWeight.w800,
            color: AppConstants.primary,
          ),
        ),
        const SizedBox(height: 6),
        _BatchTag(label: batch['exam_type']?.toString() ?? ''),
      ],
    );
    final summary = description.isEmpty
        ? null
        : Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: AppConstants.mutedText,
              height: 1.35,
            ),
          );
    final detailsButton = OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.arrow_forward, size: 16),
      label: const Text('বিস্তারিত'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
    final payNowButton = price > 0 && onPayNow != null
        ? FilledButton.icon(
            onPressed: onPayNow,
            icon: const Icon(Icons.payments_outlined, size: 16),
            label: const Text('Pay Now'),
            style: FilledButton.styleFrom(
              backgroundColor: AppConstants.accent,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2E9E8)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 680;
            final image = _BatchImage(
              imageUrl: batch['image_url'] as String?,
              width: isWide ? 76 : 62,
              height: isWide ? 76 : 62,
            );
            if (isWide) {
              return Row(
                children: [
                  image,
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        heading,
                        if (summary != null) ...[
                          const SizedBox(height: 7),
                          summary,
                        ],
                        const SizedBox(height: 10),
                        metrics,
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _BatchPrice(
                        price: price,
                        originalPrice: originalPrice,
                        compact: true,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (payNowButton != null) payNowButton,
                          detailsButton,
                        ],
                      ),
                    ],
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    image,
                    const SizedBox(width: 12),
                    Expanded(child: heading),
                  ],
                ),
                if (summary != null) ...[
                  const SizedBox(height: 12),
                  summary,
                ],
                const SizedBox(height: 12),
                metrics,
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1),
                ),
                Row(
                  children: [
                    Expanded(
                      child: _BatchPrice(
                        price: price,
                        originalPrice: originalPrice,
                        compact: true,
                      ),
                    ),
                    if (payNowButton != null) ...[
                      payNowButton,
                      const SizedBox(width: 8),
                    ],
                    detailsButton,
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BatchMetric extends StatelessWidget {
  const _BatchMetric({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppConstants.primary),
            const SizedBox(width: 5),
            Text(label,
                style: const TextStyle(
                    fontSize: 11, color: AppConstants.mutedText)),
          ],
        ),
      );
}

class _BatchTag extends StatelessWidget {
  const _BatchTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 112),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F3F1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppConstants.primary),
        ),
      );
}

class _BatchImage extends StatelessWidget {
  const _BatchImage({
    required this.imageUrl,
    this.width = 48,
    this.height = 48,
  });

  final String? imageUrl;
  final double width;
  final double height;

  Widget _placeholder() => Container(
        width: width,
        height: height,
        color: AppConstants.primary.withValues(alpha: 0.08),
        child: const Icon(Icons.groups_outlined, color: AppConstants.primary),
      );

  @override
  Widget build(BuildContext context) {
    final value = imageUrl?.trim() ?? '';
    if (value.isEmpty) {
      return ClipRRect(
          borderRadius: BorderRadius.circular(10), child: _placeholder());
    }

    Widget image;
    if (value.startsWith('data:image/')) {
      final separator = value.indexOf(',');
      if (separator < 0) return _placeholder();
      try {
        image = Image.memory(
          base64Decode(value.substring(separator + 1)),
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(),
        );
      } on FormatException {
        return _placeholder();
      }
    } else {
      image = Image.network(
        value,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(10), child: image);
  }
}
