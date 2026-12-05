import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../providers/providers.dart';
import '../services/course_service.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/video_embed.dart';

class CourseCatalogScreen extends ConsumerStatefulWidget {
  const CourseCatalogScreen({super.key, this.initialMine = false});

  final bool initialMine;

  @override
  ConsumerState<CourseCatalogScreen> createState() =>
      _CourseCatalogScreenState();
}

class _CourseCatalogScreenState extends ConsumerState<CourseCatalogScreen> {
  late Future<List<Map<String, dynamic>>> _courses;
  late Future<List<String>> _categories;
  final _search = TextEditingController();
  bool _mine = false;
  String _selectedCategory = 'সব';

  @override
  void initState() {
    super.initState();
    _mine = widget.initialMine;
    _load();
    _categories = TopicService(apiClient).getCourseCategories();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() => _courses =
      _mine ? CourseService(apiClient).mine() : CourseService(apiClient).list();

  List<Map<String, dynamic>> _filterCourses(
      List<Map<String, dynamic>> courses) {
    final query = _search.text.trim().toLowerCase();
    return courses.where((course) {
      final searchable =
          '${course['title']} ${course['subtitle']} ${course['category']} ${course['level']}'
              .toLowerCase();
      return searchable.contains(query) &&
          (_selectedCategory == 'সব' ||
              course['category']?.toString().trim() == _selectedCategory);
    }).toList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppConstants.background,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('ভিডিও কোর্স'),
          actions: [
            IconButton(
              tooltip: 'Refresh courses',
              onPressed: () => setState(_load),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                              value: false,
                              icon: Icon(Icons.explore_outlined),
                              label: Text('সব কোর্স')),
                          ButtonSegment(
                              value: true,
                              icon: Icon(Icons.play_circle_outline),
                              label: Text('আমার শেখা')),
                        ],
                        selected: {_mine},
                        showSelectedIcon: false,
                        onSelectionChanged: (value) => setState(() {
                          _mine = value.first;
                          _selectedCategory = 'সব';
                          _load();
                        }),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'কোর্স বা বিষয় খুঁজুন',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FutureBuilder<List<String>>(
                        future: _categories,
                        builder: (context, snapshot) {
                          final categoryOptions = [
                            'সব',
                            ...?snapshot.data,
                          ];
                          if (_selectedCategory != 'সব' &&
                              !categoryOptions.contains(_selectedCategory)) {
                            _selectedCategory = 'সব';
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'ক্যাটাগরি',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppConstants.mutedText,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 42,
                                child: ListView(
                                  padding: EdgeInsets.zero,
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    for (final category in categoryOptions)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(right: 8),
                                        child: ChoiceChip(
                                          label: Text(category),
                                          selected:
                                              _selectedCategory == category,
                                          onSelected: (_) => setState(() {
                                            _selectedCategory = category;
                                          }),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: _courses,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return _LoadError(
                            message: snapshot.error.toString(),
                            onRetry: () => setState(_load));
                      }
                      final allCourses = snapshot.data ?? const [];
                      final courses = _filterCourses(allCourses);
                      if (courses.isEmpty) {
                        return _EmptyCourses(
                            mine: _mine,
                            hasSearch: _search.text.trim().isNotEmpty ||
                                _selectedCategory != 'সব');
                      }
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 820
                              ? 3
                              : constraints.maxWidth >= 560
                                  ? 2
                                  : 1;
                          return GridView.builder(
                            padding: const EdgeInsets.all(16),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: columns,
                              crossAxisSpacing: 14,
                              mainAxisSpacing: 14,
                              mainAxisExtent: 330,
                            ),
                            itemCount: courses.length,
                            itemBuilder: (context, index) => _CourseCard(
                              course: courses[index],
                              onTap: () => context
                                  .push('/courses/${courses[index]['id']}'),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: BrandBottomNavigation(
          selectedIndex: 2,
          onSelected: (index) => BrandBottomNavigation.navigate(context, index),
        ),
      );
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.onTap});

  final Map<String, dynamic> course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final enrolled = course['is_enrolled'] == true;
    final progress = (course['progress'] as num?)?.toDouble() ?? 0;
    return Material(
      color: AppConstants.surface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 154,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _CourseArtwork(url: course['thumbnail_url']?.toString()),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: _Tag(
                        course['category']?.toString().isNotEmpty == true
                            ? course['category'].toString()
                            : 'ভিডিও কোর্স'),
                  ),
                  if (enrolled)
                    const Positioned(
                        right: 12, top: 12, child: _Tag('ENROLLED')),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(course['title']?.toString() ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(course['subtitle']?.toString() ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppConstants.mutedText, fontSize: 12)),
                    const Spacer(),
                    Row(
                      children: [
                        const Icon(Icons.play_lesson_outlined,
                            size: 16, color: AppConstants.primary),
                        const SizedBox(width: 5),
                        Text('${course['lesson_count'] ?? 0} লেসন'),
                        const SizedBox(width: 12),
                        const Icon(Icons.layers_outlined,
                            size: 16, color: AppConstants.primary),
                        const SizedBox(width: 5),
                        Text('${course['module_count'] ?? 0} মডিউল'),
                        const Spacer(),
                        Text(
                            enrolled
                                ? 'চালিয়ে যান'
                                : _priceLabel(course['price']),
                            style: const TextStyle(
                                color: AppConstants.primary,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                    if (enrolled) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                          value: progress / 100, minHeight: 4),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseArtwork extends StatelessWidget {
  const _CourseArtwork({this.url});
  final String? url;

  @override
  Widget build(BuildContext context) {
    final imageUrl = resolveCourseThumbnailUrl(url);
    if (imageUrl != null) {
      return Image.network(imageUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const _CoursePlaceholder());
    }
    return const _CoursePlaceholder();
  }
}

class _CoursePlaceholder extends StatelessWidget {
  const _CoursePlaceholder();
  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFFE4F0EC),
        child: const Center(
            child: Icon(Icons.ondemand_video_outlined,
                size: 46, color: AppConstants.primary)),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(5)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Text(label,
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppConstants.primary)),
        ),
      );
}

class CourseDetailScreen extends ConsumerStatefulWidget {
  const CourseDetailScreen({super.key, required this.courseId});
  final String courseId;
  @override
  ConsumerState<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends ConsumerState<CourseDetailScreen> {
  late Future<Map<String, dynamic>> _course;
  String? _selectedLessonId;
  bool _busy = false;
  String _activeTab = 'Course Content';
  String _selectedSubject = 'সব বিষয়';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _course = CourseService(apiClient).get(widget.courseId);

  Future<void> _enroll(Map<String, dynamic> course) async {
    final user = ref.read(authNotifierProvider).user;
    if (user == null) {
      final redirect = Uri.encodeComponent('/courses/${widget.courseId}');
      await context.push('/account?redirect=$redirect');
      return;
    }
    if ((course['price'] as num? ?? 0) > 0) {
      await context.push('/courses/${widget.courseId}/pay');
      return;
    }
    setState(() => _busy = true);
    try {
      await CourseService(apiClient).enroll(widget.courseId);
      if (mounted) setState(_load);
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _complete(String lessonId, {required bool isDemo}) async {
    if (isDemo) return;
    try {
      await CourseService(apiClient).completeLesson(lessonId);
      if (mounted) setState(_load);
    } catch (error) {
      _showError(error);
    }
  }

  void _showError(Object error) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppConstants.background,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('কোর্স ডিটেইলস'),
          actions: [
            IconButton(
              tooltip: 'কোর্স রিফ্রেশ করুন',
              onPressed: () => setState(_load),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _course,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _LoadError(
                  message: snapshot.error.toString(),
                  onRetry: () => setState(_load));
            }
            final course = snapshot.data!;
            final enrolled = course['enrolled'] == true;
            final isDemo = course['is_demo'] == true;
            final modules = (course['modules'] as List? ?? const [])
                .cast<Map<String, dynamic>>();
            final lessons = [
              for (final module in modules)
                ...(module['lessons'] as List? ?? const [])
                    .cast<Map<String, dynamic>>()
            ];
            final selected = lessons
                    .where((lesson) => lesson['id'] == _selectedLessonId)
                    .firstOrNull ??
                lessons
                    .where((lesson) => lesson['videoUrl'] != null)
                    .firstOrNull;
            if (_selectedLessonId == null && selected != null) {
              _selectedLessonId = selected['id']?.toString();
            }

            final materials = [
              for (final lesson in lessons)
                for (final resource
                    in (lesson['resources'] as List? ?? const [])
                        .cast<Map<String, dynamic>>())
                  {
                    'title':
                        '${lesson['title']} • ${resource['title'] ?? 'Resource'}',
                    'url': resource['url'],
                  },
            ];
            final topicCounts = <String, int>{};
            for (final lesson in lessons) {
              final topic = lesson['topic']?.toString().trim() ?? '';
              if (topic.isNotEmpty) {
                topicCounts.update(topic, (count) => count + 1,
                    ifAbsent: () => 1);
              }
            }
            final subjects = topicCounts.keys.toList()..sort();
            final subjectOptions = ['সব বিষয়', ...subjects];
            final selectedSubject = subjectOptions.contains(_selectedSubject)
                ? _selectedSubject
                : 'সব বিষয়';
            final outlineItems = topicCounts.isNotEmpty
                ? topicCounts.entries
                    .map((entry) => (entry.key, entry.value))
                    .toList()
                : [
                    for (final module in modules)
                      (
                        module['title']?.toString() ?? 'মডিউল',
                        ((module['lessons'] as List?) ?? const []).length,
                      ),
                  ];
            final quizCount = modules.fold<int>(
              0,
              (count, module) =>
                  count + ((module['questions'] as List?)?.length ?? 0),
            );

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
                        decoration: BoxDecoration(
                          color: AppConstants.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.school_outlined,
                                        color: Color(0xFFB7DCD3), size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      course['category']
                                                  ?.toString()
                                                  .trim()
                                                  .isNotEmpty ==
                                              true
                                          ? course['category'].toString()
                                          : 'ভিডিও কোর্স',
                                      style: const TextStyle(
                                        color: Color(0xFFD8EAE5),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                if (isDemo)
                                  const _CoursePill(
                                    label: 'ডেমো প্রিভিউ',
                                    icon: Icons.visibility_outlined,
                                  )
                                else if (enrolled)
                                  const _CoursePill(
                                    label: 'এনরোল করা আছে',
                                    icon: Icons.check_circle_outline,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Text(
                              course['title']?.toString() ?? 'ভিডিও কোর্স',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                            if ((course['subtitle']?.toString() ?? '')
                                .trim()
                                .isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                course['subtitle'].toString(),
                                style: const TextStyle(
                                  color: Color(0xFFD8EAE5),
                                  fontSize: 16,
                                  height: 1.5,
                                ),
                              ),
                            ],
                            if ((course['description']?.toString() ?? '')
                                .trim()
                                .isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                course['description'].toString(),
                                style: const TextStyle(
                                  color: Color(0xFFB7DCD3),
                                  height: 1.6,
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 18,
                              runSpacing: 10,
                              children: [
                                _HeroStat(
                                  icon: Icons.play_lesson_outlined,
                                  value: '${lessons.length}টি ভিডিও',
                                ),
                                _HeroStat(
                                  icon: Icons.menu_book_outlined,
                                  value: '${modules.length}টি মডিউল',
                                ),
                                _HeroStat(
                                  icon: Icons.quiz_outlined,
                                  value: '$quizCountটি প্রশ্ন',
                                ),
                                _HeroStat(
                                  icon: Icons.signal_cellular_alt,
                                  value:
                                      course['level']?.toString() ?? 'সব লেভেল',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppConstants.surface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _MiniStatCard(
                                icon: Icons.play_circle_outline,
                                value: '${lessons.length}',
                                label: 'ভিডিও লেসন',
                              ),
                            ),
                            const SizedBox(
                                height: 42, child: VerticalDivider(width: 1)),
                            Expanded(
                              child: _MiniStatCard(
                                icon: Icons.category_outlined,
                                value: '${subjects.length - 1}',
                                label: 'বিষয়',
                              ),
                            ),
                            const SizedBox(
                                height: 42, child: VerticalDivider(width: 1)),
                            Expanded(
                              child: _MiniStatCard(
                                icon: Icons.groups_outlined,
                                value:
                                    '${course['enrolledCount'] ?? course['enrolled_count'] ?? 0}',
                                label: 'শিক্ষার্থী',
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!enrolled && !isDemo) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF3F0),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final enrollButton = FilledButton(
                                onPressed: _busy ? null : () => _enroll(course),
                                child: Text(
                                  (course['price'] as num? ?? 0) > 0
                                      ? 'এনরোল করুন'
                                      : 'ফ্রি এনরোল',
                                ),
                              );
                              final prompt = Row(
                                children: [
                                  const Icon(Icons.lock_open_outlined,
                                      color: AppConstants.primary),
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Text(
                                      'ভিডিও ক্লাস ও পরীক্ষা দেখতে কোর্সে এনরোল করুন।',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              );

                              if (constraints.maxWidth < 720) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    prompt,
                                    const SizedBox(height: 12),
                                    enrollButton,
                                  ],
                                );
                              }

                              return Row(
                                children: [
                                  Expanded(child: prompt),
                                  const SizedBox(width: 12),
                                  enrollButton,
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'Course Content',
                            icon: Icon(Icons.play_lesson_outlined),
                            label: Text('ক্লাস ও পরীক্ষা'),
                          ),
                          ButtonSegment(
                            value: 'Course Outline',
                            icon: Icon(Icons.account_tree_outlined),
                            label: Text('পাঠ্যসূচি'),
                          ),
                          ButtonSegment(
                            value: 'Materials',
                            icon: Icon(Icons.folder_open_outlined),
                            label: Text('রিসোর্স'),
                          ),
                        ],
                        selected: {_activeTab},
                        showSelectedIcon: false,
                        onSelectionChanged: (value) =>
                            setState(() => _activeTab = value.first),
                      ),
                      const SizedBox(height: 14),
                      if (_activeTab == 'Course Content')
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final player = _LessonViewer(
                              lesson: selected,
                              enrolled: enrolled,
                              preview: isDemo,
                              onComplete: (lessonId) =>
                                  _complete(lessonId, isDemo: isDemo),
                            );
                            final curriculum = _Curriculum(
                              modules: modules,
                              enrolled: enrolled,
                              preview: isDemo,
                              subjects: subjectOptions,
                              selectedSubject: selectedSubject,
                              onSubjectChanged: (subject) => setState(() {
                                _selectedSubject = subject;
                                final nextLesson = lessons
                                    .where((lesson) =>
                                        subject == 'সব বিষয়' ||
                                        lesson['topic']?.toString().trim() ==
                                            subject)
                                    .firstOrNull;
                                _selectedLessonId =
                                    nextLesson?['id']?.toString();
                              }),
                              selectedLessonId: _selectedLessonId,
                              onSelect: (id) =>
                                  setState(() => _selectedLessonId = id),
                              onQuiz: (module) =>
                                  _takeQuiz(context, module, isDemo: isDemo),
                            );
                            if (constraints.maxWidth >= 900) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 7, child: player),
                                  const SizedBox(width: 16),
                                  Expanded(flex: 5, child: curriculum),
                                ],
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                player,
                                const SizedBox(height: 14),
                                curriculum,
                              ],
                            );
                          },
                        )
                      else if (_activeTab == 'Course Outline')
                        _OutlinePanel(items: outlineItems)
                      else
                        _MaterialsPanel(materials: materials),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        bottomNavigationBar: BrandBottomNavigation(
            selectedIndex: 2,
            onSelected: (index) =>
                BrandBottomNavigation.navigate(context, index)),
      );

  Future<void> _takeQuiz(BuildContext context, Map<String, dynamic> module,
      {required bool isDemo}) async {
    final questions =
        (module['questions'] as List? ?? const []).cast<Map<String, dynamic>>();
    if (questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('এই মডিউলে এখনো কোনো পরীক্ষা যোগ হয়নি।')));
      return;
    }
    final answers = <String, int>{};
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
                title: Text(module['quizTitle']?.toString() ?? 'মডিউল পরীক্ষা'),
                content: SizedBox(
                    width: 620,
                    child: SingleChildScrollView(
                        child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var index = 0;
                            index < questions.length;
                            index++) ...[
                          Text('${index + 1}. ${questions[index]['prompt']}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          for (var optionIndex = 0;
                              optionIndex <
                                  (questions[index]['options'] as List? ??
                                          const [])
                                      .length;
                              optionIndex++)
                            RadioListTile<int>(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                value: optionIndex,
                                groupValue: answers['$index'],
                                title: Text(questions[index]['options']
                                        [optionIndex]
                                    .toString()),
                                onChanged: (value) => setDialogState(
                                    () => answers['$index'] = value!)),
                          const Divider(),
                        ]
                      ],
                    ))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('বন্ধ করুন')),
                  FilledButton.icon(
                    onPressed: answers.length != questions.length
                        ? null
                        : () async {
                            try {
                              late final int correctCount;
                              if (isDemo) {
                                correctCount = questions
                                    .asMap()
                                    .entries
                                    .where((entry) =>
                                        answers['${entry.key}'] ==
                                        (entry.value['answerIndex'] as num?)
                                            ?.toInt())
                                    .length;
                              } else {
                                final result = await CourseService(apiClient)
                                    .submitQuiz(
                                        moduleId: module['id'].toString(),
                                        answers: answers);
                                if (!context.mounted) return;
                                Navigator.pop(dialogContext);
                                await showDialog<void>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                          title: Text(result['passed'] == true
                                              ? 'মডিউল সম্পন্ন'
                                              : 'আবার চেষ্টা করুন'),
                                          content: Text(
                                              'স্কোর ${result['score']}%  •  সঠিক ${result['correctCount']}/${result['total_questions']}'),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(context),
                                                child: const Text('ঠিক আছে'))
                                          ],
                                        ));
                                return;
                              }
                              if (!context.mounted) return;
                              Navigator.pop(dialogContext);
                              final score =
                                  (correctCount * 100 / questions.length)
                                      .round();
                              await showDialog<void>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                        title:
                                            const Text('ডেমো পরীক্ষা সম্পন্ন'),
                                        content: Text(
                                            'আপনার স্কোর $score%  •  সঠিক উত্তর $correctCount/${questions.length}'),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              child: const Text('ঠিক আছে'))
                                        ],
                                      ));
                            } catch (error) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(error.toString())));
                              }
                            }
                          },
                    icon: const Icon(Icons.task_alt),
                    label: const Text('পরীক্ষা জমা দিন'),
                  ),
                ],
              )),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.icon, required this.value});
  final IconData icon;
  final String value;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: const Color(0xFFB7DCD3)),
        const SizedBox(width: 5),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 12)),
      ]);
}

class _CoursePill extends StatelessWidget {
  const _CoursePill({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ]),
      );
}

class _LessonViewer extends StatelessWidget {
  const _LessonViewer(
      {required this.lesson,
      required this.enrolled,
      required this.preview,
      required this.onComplete});
  final Map<String, dynamic>? lesson;
  final bool enrolled;
  final bool preview;
  final ValueChanged<String> onComplete;

  @override
  Widget build(BuildContext context) {
    if ((!enrolled && !preview) || lesson == null) {
      return Container(
        constraints: const BoxConstraints(minHeight: 210),
        decoration: BoxDecoration(
            color: const Color(0xFFE9EFED),
            borderRadius: BorderRadius.circular(10)),
        child: const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock_outline, color: AppConstants.primary, size: 32),
          SizedBox(height: 8),
          Text('কোর্সে এনরোল করলে ভিডিও লেসন খুলবে'),
        ])),
      );
    }
    final notes = lesson!['notes']?.toString() ?? '';
    final resources = (lesson!['resources'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return Container(
      decoration: BoxDecoration(
          color: AppConstants.surface, borderRadius: BorderRadius.circular(10)),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (lesson!['videoUrl'] != null)
          VideoEmbed(videoUrl: lesson!['videoUrl'].toString())
        else
          const AspectRatio(
              aspectRatio: 16 / 9,
              child: ColoredBox(
                  color: Color(0xFF102E31),
                  child: Center(
                      child: Icon(Icons.play_circle_outline,
                          size: 54, color: Colors.white)))),
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  lesson!['topic']?.toString().isNotEmpty == true
                      ? lesson!['topic'].toString()
                      : 'VIDEO LESSON',
                  style: const TextStyle(
                      color: AppConstants.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 11)),
              const SizedBox(height: 5),
              Text(lesson!['title']?.toString() ?? '',
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              if (notes.isNotEmpty) ...[
                const Text('ক্লাস নোট',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                SelectableText(notes),
              ],
              if (resources.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text('ডাউনলোড ও রিসোর্স',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                for (final resource in resources)
                  ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.open_in_new,
                          color: AppConstants.primary),
                      title: Text(resource['title']?.toString() ?? 'Resource'),
                      onTap: () => launchUrl(
                          Uri.parse(resource['url'].toString()),
                          mode: LaunchMode.externalApplication)),
              ],
              const SizedBox(height: 12),
              Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: preview || lesson!['completed'] == true
                        ? null
                        : () => onComplete(lesson!['id'].toString()),
                    icon: Icon(preview
                        ? Icons.visibility_outlined
                        : lesson!['completed'] == true
                            ? Icons.check_circle
                            : Icons.task_alt),
                    label: Text(preview
                        ? 'ডেমো ভিডিও'
                        : lesson!['completed'] == true
                            ? 'সম্পন্ন হয়েছে'
                            : 'লেসন সম্পন্ন করুন'),
                  )),
            ])),
      ])),
    );
  }
}

class _Curriculum extends StatelessWidget {
  const _Curriculum({
    required this.modules,
    required this.enrolled,
    required this.preview,
    required this.subjects,
    required this.selectedSubject,
    required this.onSubjectChanged,
    required this.selectedLessonId,
    required this.onSelect,
    required this.onQuiz,
  });

  final List<Map<String, dynamic>> modules;
  final bool enrolled;
  final bool preview;
  final List<String> subjects;
  final String selectedSubject;
  final ValueChanged<String> onSubjectChanged;
  final String? selectedLessonId;
  final ValueChanged<String> onSelect;
  final ValueChanged<Map<String, dynamic>> onQuiz;

  @override
  Widget build(BuildContext context) {
    final visibleModules = <({
      Map<String, dynamic> module,
      List<Map<String, dynamic>> lessons,
    })>[];
    for (final module in modules) {
      final lessons = (module['lessons'] as List? ?? const [])
          .cast<Map<String, dynamic>>()
          .where((lesson) =>
              selectedSubject == 'সব বিষয়' ||
              lesson['topic']?.toString().trim() == selectedSubject)
          .toList();
      if (lessons.isNotEmpty) {
        visibleModules.add((module: module, lessons: lessons));
      }
    }

    return Container(
      decoration: BoxDecoration(
          color: AppConstants.surface, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                const Expanded(
                    child: Text('বিষয়ভিত্তিক কোর্স কনটেন্ট',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16))),
                Text('${visibleModules.length}টি মডিউল',
                    style: const TextStyle(
                        color: AppConstants.mutedText, fontSize: 12)),
              ],
            ),
          ),
          if (subjects.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: Text(
                      'বিষয় অনুযায়ী দেখুন',
                      style: TextStyle(
                        color: AppConstants.mutedText,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    value: selectedSubject,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.filter_list),
                      isDense: true,
                    ),
                    items: [
                      for (final subject in subjects)
                        DropdownMenuItem(
                          value: subject,
                          child: Text(
                            subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) onSubjectChanged(value);
                    },
                  ),
                ],
              ),
            ),
          const Divider(height: 1),
          if (visibleModules.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('এই বিষয়ে কোনো ভিডিও যোগ করা হয়নি।')),
            )
          else
            for (var index = 0; index < visibleModules.length; index++)
              _buildModule(visibleModules[index], index),
        ],
      ),
    );
  }

  Widget _buildModule(
      ({Map<String, dynamic> module, List<Map<String, dynamic>> lessons}) item,
      int index) {
    final module = item.module;
    final lessons = item.lessons;
    final questions = (module['questions'] as List?) ?? const [];
    return ExpansionTile(
      initiallyExpanded: index == 0,
      leading: CircleAvatar(
          radius: 15,
          backgroundColor: const Color(0xFFE4F0EC),
          child: Text('${index + 1}',
              style: const TextStyle(
                  color: AppConstants.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800))),
      title: Text(module['title']?.toString() ?? '',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      subtitle: Text('${lessons.length} ভিডিও লেসন',
          style: const TextStyle(fontSize: 11)),
      children: [
        for (final lesson in lessons)
          ListTile(
            dense: true,
            selected: lesson['id'] == selectedLessonId,
            leading: Icon(
                lesson['completed'] == true
                    ? Icons.check_circle
                    : (enrolled || preview
                        ? Icons.play_circle_outline
                        : Icons.lock_outline),
                size: 19,
                color: lesson['completed'] == true
                    ? const Color(0xFF248466)
                    : AppConstants.primary),
            title: Text(lesson['title']?.toString() ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12)),
            subtitle: lesson['topic']?.toString().isNotEmpty == true
                ? Text(lesson['topic'].toString(),
                    maxLines: 1, overflow: TextOverflow.ellipsis)
                : null,
            trailing: Text('${lesson['durationMinutes'] ?? 0}m',
                style: const TextStyle(
                    color: AppConstants.mutedText, fontSize: 11)),
            onTap: enrolled || preview
                ? () => onSelect(lesson['id'].toString())
                : null,
          ),
        if ((enrolled || preview) && questions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => onQuiz(module),
                icon: const Icon(Icons.quiz_outlined),
                label: Text(module['quizTitle']?.toString() ?? 'মডিউল পরীক্ষা'),
              ),
            ),
          ),
      ],
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  const _MiniStatCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: AppConstants.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      style: const TextStyle(
                          color: AppConstants.primary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800)),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppConstants.mutedText, fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _OutlinePanel extends StatelessWidget {
  const _OutlinePanel({required this.items});
  final List<(String, int)> items;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppConstants.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            for (final item in items)
              ListTile(
                leading: Icon(
                  _outlineIcon(item.$1),
                  color: const Color(0xFF1EA377),
                ),
                title: Text(
                  item.$1,
                  style: const TextStyle(
                    color: AppConstants.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                trailing: Text(
                  '${item.$2}',
                  style: const TextStyle(
                    color: AppConstants.mutedText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      );

  IconData _outlineIcon(String title) {
    return Icons.play_lesson_outlined;
  }
}

class _MaterialsPanel extends StatelessWidget {
  const _MaterialsPanel({required this.materials});
  final List<Map<String, dynamic>> materials;

  @override
  Widget build(BuildContext context) {
    if (materials.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppConstants.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: Text('এই কোর্সে এখনো কোনো resource যোগ করা হয়নি.',
              style: TextStyle(color: AppConstants.mutedText)),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppConstants.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (final item in materials)
            ListTile(
              leading: const Icon(
                Icons.insert_drive_file_outlined,
                color: Color(0xFF1EA377),
              ),
              title: Text(
                item['title']?.toString() ?? 'Material',
                style: const TextStyle(
                  color: AppConstants.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              trailing: const Icon(
                Icons.download_outlined,
                color: AppConstants.mutedText,
              ),
              onTap: () {
                final url = item['url']?.toString();
                if (url != null && url.isNotEmpty) {
                  launchUrl(
                    Uri.parse(url),
                    mode: LaunchMode.externalApplication,
                  );
                }
              },
            ),
        ],
      ),
    );
  }
}

class _EmptyCourses extends StatelessWidget {
  const _EmptyCourses({required this.mine, required this.hasSearch});
  final bool mine;
  final bool hasSearch;
  @override
  Widget build(BuildContext context) => Center(
      child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(mine ? Icons.menu_book_outlined : Icons.search_off,
                size: 38, color: AppConstants.primary),
            const SizedBox(height: 10),
            Text(
                hasSearch
                    ? 'কোনো কোর্স মেলেনি'
                    : mine
                        ? 'এখনো কোনো কোর্সে এনরোল করেননি'
                        : 'এখনো কোনো কোর্স প্রকাশ করা হয়নি',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            if (mine && !hasSearch)
              TextButton(
                  onPressed: () => context.go('/courses'),
                  child: const Text('কোর্স দেখুন')),
          ])));
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_outlined,
                size: 36, color: AppConstants.accent),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('আবার চেষ্টা করুন')),
          ])));
}

String _priceLabel(dynamic value) {
  final price = double.tryParse(value?.toString() ?? '') ?? 0;
  return price <= 0
      ? 'ফ্রি'
      : '৳${price.toStringAsFixed(price == price.roundToDouble() ? 0 : 2)}';
}
