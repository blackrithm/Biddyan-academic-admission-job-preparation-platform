import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:web/web.dart' as web;

import 'api_client.dart';
import '../providers/providers.dart';
import '../screens/admin_screen.dart';
import '../screens/admin_management_pages.dart';
import '../screens/admin_book_maker_screen.dart';
import '../screens/admin_viva_screen.dart';
import '../screens/admin_topic_videos_screen.dart';
import '../screens/admin_maps_screen.dart';
import '../screens/admin_learning_content_screen.dart';
import '../screens/admin_written_exam_manager_screen.dart';
import '../screens/book_editor_screen.dart';
import '../screens/book_reader_screen.dart';
import '../screens/exam_calendar_screen.dart';
import '../screens/exam_batches_screen.dart';
import '../screens/exam_batch_payment_screen.dart';
import '../screens/admin_exam_batch_payments_screen.dart';
import '../screens/courses_screen.dart';
import '../screens/course_payment_screen.dart';
import '../screens/admin_courses_screen.dart';
import '../screens/admin_course_payments_screen.dart';
import '../screens/admin_user_management_screen.dart';
import '../screens/profile_settings_screen.dart';
import '../screens/auth_screen.dart';
import '../screens/exam_room_screen.dart';
import '../screens/exam_read_mode_screen.dart';
import '../screens/exam_participants_screen.dart';
import '../screens/mobile_dashboard.dart';
import '../screens/notifications_screen.dart';
import '../screens/publications_screen.dart';
import '../screens/viva_screens.dart';
import '../screens/vocabulary_screen.dart';
import '../screens/translation_screen.dart';
import '../screens/english_list_screen.dart';
import '../screens/district_map_screen.dart';
import '../screens/ielts_screen.dart';
import '../screens/iq_test_screen.dart';
import '../screens/current_affairs_screen.dart';
import '../screens/grammar_screen.dart';
import '../screens/photo_cards_screen.dart';
import '../screens/basic_math_screen.dart';
import '../screens/result_screen.dart';
import '../screens/subject_practice_screen.dart';
import '../screens/written_practice_screen.dart';
import '../screens/subject_catalog_screen.dart';
import '../screens/previous_question_bank_screen.dart';
import '../screens/question_bank_sets_screen.dart';
import '../screens/biddyan_ai_screen.dart';
import '../screens/books_screen.dart';
import '../screens/routine_screen.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';

/// Declarative GoRouter configuration.
///
/// Web URLs are deep-linkable: `/`, `/exam/:examId`, `/result/:attemptId`
/// and `/admin`.
final router = GoRouter(
  routes: <RouteBase>[
    GoRoute(
      path: '/admin/results',
      builder: (context, state) =>
          const _AdminSectionGate(child: AdminResultsPage()),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => _ApplicationShell(
        navigationShell: navigationShell,
      ),
      branches: <StatefulShellBranch>[
        StatefulShellBranch(
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: _HomeGate(
                  showNotices: state.uri.queryParameters['notice'] == '1',
                ),
              ),
            ),
            GoRoute(
              path: '/admin',
              builder: (context, state) => const _AdminGate(),
            ),
            GoRoute(
              path: '/publications',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const PublicationsScreen(),
              ),
            ),
            GoRoute(
              path: '/publications/:id',
              builder: (context, state) => PublicationDetailScreen(
                publicationId: state.pathParameters['id']!,
              ),
            ),
            GoRoute(
              path: '/vivas',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const VivaListScreen(),
              ),
            ),
            GoRoute(
              path: '/vivas/:id',
              builder: (context, state) => VivaDetailScreen(
                vivaId: state.pathParameters['id']!,
              ),
            ),
            GoRoute(
              path: '/vocabulary',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const VocabularyScreen(),
              ),
            ),
            GoRoute(
              path: '/translation',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const TranslationScreen(),
              ),
            ),
            GoRoute(
              path: '/english-list',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const EnglishListScreen(),
              ),
            ),
            GoRoute(
              path: '/maps',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const BangladeshDistrictMapScreen(),
              ),
            ),
            GoRoute(
              path: '/ielts',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const IeltsScreen(),
              ),
            ),
            GoRoute(
              path: '/iq-test',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const IqTestScreen(),
              ),
            ),
            GoRoute(
              path: '/current-affairs',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const CurrentAffairsScreen(),
              ),
            ),
            GoRoute(
              path: '/current-affairs/:id',
              builder: (context, state) => CurrentAffairsDetailScreen(
                articleId: state.pathParameters['id']!,
              ),
            ),
            GoRoute(
              path: '/grammar',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const GrammarScreen(),
              ),
            ),
            GoRoute(
              path: '/photo-cards',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const PhotoCardsScreen(),
              ),
            ),
            GoRoute(
              path: '/basic-math',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const BasicMathScreen(),
              ),
            ),
            GoRoute(
              path: '/admin/maps',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminMapsScreen()),
            ),
            GoRoute(
              path: '/admin/videos',
              builder: (context, state) => const _AdminSectionGate(
                child: AdminTopicVideosScreen(),
              ),
            ),
            GoRoute(
              path: '/admin/videos',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminTopicVideosScreen()),
            ),
            GoRoute(
              path: '/admin/learning-content',
              builder: (context, state) => const _AdminSectionGate(
                child: AdminLearningContentScreen(),
              ),
            ),
            GoRoute(
              path: '/admin/publications',
              builder: (context, state) => const _AdminSectionGate(
                child: AdminPublicationPage(),
              ),
            ),
            GoRoute(
              path: '/admin/users',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminUserManagementScreen()),
            ),
            GoRoute(
              path: '/admin/exams',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminExamManagementPage()),
            ),
            GoRoute(
              path: '/admin/exam-batches',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminExamBatchesScreen()),
            ),
            GoRoute(
              path: '/admin/written-exam-manager',
              builder: (context, state) => const _AdminSectionGate(
                child: AdminWrittenExamManagerScreen(),
              ),
            ),
            GoRoute(
              path: '/admin/exam-batch-enrollers',
              builder: (context, state) => const _AdminSectionGate(
                child: AdminExamBatchPaymentsScreen(),
              ),
            ),
            GoRoute(
              path: '/admin/courses',
              builder: (context, state) => const _AdminSectionGate(
                child: AdminCoursesScreen(),
              ),
            ),
            GoRoute(
              path: '/admin/courses/new',
              builder: (context, state) => const _AdminSectionGate(
                child: AdminCourseEditorScreen(),
              ),
            ),
            GoRoute(
              path: '/admin/courses/:courseId',
              builder: (context, state) => _AdminSectionGate(
                child: AdminCourseEditorScreen(
                  courseId: state.pathParameters['courseId'],
                ),
              ),
            ),
            GoRoute(
              path: '/admin/course-payments',
              builder: (context, state) => const _AdminSectionGate(
                child: AdminCoursePaymentsScreen(),
              ),
            ),
            GoRoute(
              path: '/admin/media',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminMediaPage()),
            ),
            GoRoute(
              path: '/admin/mcqs',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminMcqPage()),
            ),
            GoRoute(
              path: '/admin/notifications',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminNotificationsPage()),
            ),
            GoRoute(
              path: '/admin/materials',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminMaterialsPage()),
            ),
            GoRoute(
              path: '/admin/vivas',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminVivaScreen()),
            ),
            GoRoute(
              path: '/admin/book-maker',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminBookMakerScreen()),
            ),
            GoRoute(
              path: '/admin/book-maker/new',
              builder: (context, state) =>
                  const _AdminSectionGate(child: BookEditorScreen()),
            ),
            GoRoute(
              path: '/admin/book-maker/:id',
              builder: (context, state) => _AdminSectionGate(
                child: BookEditorScreen(bookId: state.pathParameters['id']),
              ),
            ),
            GoRoute(
              path: '/admin/question-bank',
              builder: (context, state) =>
                  const _AdminSectionGate(child: AdminQuestionBankPage()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: <RouteBase>[
            GoRoute(
              path: '/books',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const BooksScreen(),
              ),
            ),
            GoRoute(
              path: '/books/:id',
              builder: (context, state) =>
                  BookReaderScreen(bookId: state.pathParameters['id']!),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: <RouteBase>[
            GoRoute(
              path: '/preparation',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const PreparationScreen(),
              ),
            ),
            GoRoute(
              path: '/subject-catalog',
              builder: (context, state) => SubjectCatalogScreen(
                categoryName: state.uri.queryParameters['category'],
                createExam: state.uri.queryParameters['create'] == '1',
              ),
            ),
            GoRoute(
              path: '/previous-question-bank',
              builder: (context, state) => const PreviousQuestionBankScreen(),
            ),
            GoRoute(
              path: '/question-bank',
              builder: (context, state) => QuestionBankSetsScreen(
                category:
                    state.uri.queryParameters['category'] ?? 'Question Bank',
              ),
            ),
            GoRoute(
              path: '/subject-practice',
              builder: (context, state) => SubjectPracticeScreen(
                topicId: state.uri.queryParameters['topicId'],
                topicName: state.uri.queryParameters['topicName'],
                showAll: state.uri.queryParameters['mode'] == 'all',
              ),
            ),
            GoRoute(
              path: '/written-practice',
              builder: (context, state) => WrittenPracticeScreen(
                topicId: state.uri.queryParameters['topicId'] ?? '',
                topicName:
                    state.uri.queryParameters['topicName'] ?? 'Written প্রশ্ন',
                setId: state.uri.queryParameters['setId'],
                startInExamMode: state.uri.queryParameters['mode'] == 'exam',
                examId: state.uri.queryParameters['examId'],
                batchId: state.uri.queryParameters['batchId'],
              ),
            ),
            GoRoute(
              path: '/exam-calendar',
              builder: (context, state) => const ExamCalendarScreen(),
            ),
            GoRoute(
              path: '/exam-batches',
              builder: (context, state) => const ExamBatchesScreen(),
            ),
            GoRoute(
              path: '/exam-batches/mine',
              builder: (context, state) => const MyExamBatchesScreen(),
            ),
            GoRoute(
              path: '/courses',
              builder: (context, state) => const CourseCatalogScreen(),
            ),
            GoRoute(
              path: '/courses/mine',
              builder: (context, state) =>
                  const CourseCatalogScreen(initialMine: true),
            ),
            GoRoute(
              path: '/courses/:courseId/pay',
              builder: (context, state) => CoursePaymentScreen(
                courseId: state.pathParameters['courseId']!,
              ),
            ),
            GoRoute(
              path: '/courses/:courseId',
              builder: (context, state) => CourseDetailScreen(
                courseId: state.pathParameters['courseId']!,
              ),
            ),
            GoRoute(
              path: '/exam-batches/:batchId/pay',
              builder: (context, state) => ExamBatchPaymentScreen(
                batchId: state.pathParameters['batchId']!,
              ),
            ),
            GoRoute(
              path: '/exam-batches/:batchId',
              builder: (context, state) => ExamBatchDetailScreen(
                batchId: state.pathParameters['batchId']!,
                autoEnroll: state.uri.queryParameters['enroll'] == '1',
              ),
            ),
            GoRoute(
              path: '/exam/:examId/read',
              builder: (context, state) => ExamReadModeScreen(
                examId: state.pathParameters['examId']!,
              ),
            ),
            GoRoute(
              path: '/exam/:examId/participants',
              builder: (context, state) => ExamParticipantsScreen(
                examId: state.pathParameters['examId']!,
              ),
            ),
            GoRoute(
              path: '/exam/:examId',
              builder: (context, state) =>
                  _ExamGate(examId: state.pathParameters['examId']!),
            ),
            GoRoute(
              path: '/result/:attemptId',
              builder: (context, state) =>
                  ResultScreen(attemptId: state.pathParameters['attemptId']!),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: <RouteBase>[
            GoRoute(
              path: '/routine',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const RoutineScreen(),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          initialLocation: '/profile',
          routes: <RouteBase>[
            GoRoute(
              path: '/profile/settings',
              builder: (context, state) => const ProfileSettingsScreen(),
            ),
            GoRoute(
              path: '/profile',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const MobileDashboard(initialIndex: 2),
              ),
            ),
            GoRoute(
              path: '/notifications',
              builder: (context, state) => const NotificationsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: <RouteBase>[
            GoRoute(
              path: '/biddyan-ai',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const BidwaanAiScreen(),
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/account',
      builder: (context, state) =>
          AuthScreen(redirectTo: state.uri.queryParameters['redirect']),
    ),
  ],
);

class _ApplicationShell extends StatefulWidget {
  const _ApplicationShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<_ApplicationShell> createState() => _ApplicationShellState();
}

class _ApplicationShellState extends State<_ApplicationShell> {
  bool _sidebarExpanded = true;

  @override
  Widget build(BuildContext context) => BackButtonListener(
        onBackButtonPressed: () async {
          if (router.canPop()) return false;
          if (widget.navigationShell.currentIndex != 0) {
            widget.navigationShell.goBranch(0, initialLocation: true);
            return true;
          }
          return false;
        },
        child: PersistentFooterScope(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final navigation = BrandBottomNavigation(
                isPersistent: true,
                allowSelectedTap: true,
                desktopRail: constraints.maxWidth >= 1024,
                desktopExpanded: _sidebarExpanded,
                selectedIndex: widget.navigationShell.currentIndex,
                onSelected: (index) {
                  widget.navigationShell.goBranch(
                    index,
                    initialLocation:
                        index == widget.navigationShell.currentIndex,
                  );
                },
              );

              if (constraints.maxWidth >= 1024) {
                final path = router.routeInformationProvider.value.uri.path;
                final hideNotifications = path == '/exam-calendar' ||
                    path == '/written-practice' ||
                    (path.startsWith('/exam/') &&
                        (path.endsWith('/read') ||
                            path.split('/').length == 3));
                return Scaffold(
                  body: Stack(
                    fit: StackFit.expand,
                    children: [
                      DesktopSidebarScope(
                        isExpanded: _sidebarExpanded,
                        onToggle: () => setState(
                            () => _sidebarExpanded = !_sidebarExpanded),
                        child: Row(
                          children: [
                            SizedBox(
                              width: _sidebarExpanded ? 248 : 80,
                              child: navigation,
                            ),
                            Expanded(child: widget.navigationShell),
                          ],
                        ),
                      ),
                      if (!hideNotifications)
                        Positioned(
                          top: 0,
                          left: _sidebarExpanded ? 248.0 : 80.0,
                          width: 112,
                          height: kToolbarHeight,
                          child: ColoredBox(
                            color:
                                Theme.of(context).appBarTheme.backgroundColor ??
                                    Theme.of(context).colorScheme.surface,
                          ),
                        ),
                      if (!hideNotifications)
                        Positioned(
                          top: 0,
                          left: (_sidebarExpanded ? 248.0 : 80.0) + 112,
                          right: 0,
                          height: kToolbarHeight,
                          child: ColoredBox(
                            color:
                                Theme.of(context).appBarTheme.backgroundColor ??
                                    Theme.of(context).colorScheme.surface,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Row(
                                children: [
                                  const Expanded(
                                    child: DesktopSearch(),
                                  ),
                                  const SupportHeaderAction(),
                                  const SizedBox(width: 4),
                                  IconButton(
                                    tooltip: 'নোটিশ',
                                    icon: const Badge(
                                      label: Text('2'),
                                      child: Icon(Icons.notifications_none),
                                    ),
                                    onPressed: () =>
                                        context.push('/notifications'),
                                  ),
                                  const SizedBox(width: 4),
                                  const DesktopAccountAction(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (!hideNotifications)
                        Positioned(
                          top: 0,
                          left: (_sidebarExpanded ? 248.0 : 80.0) + 12,
                          width: 96,
                          height: kToolbarHeight,
                          child: Center(
                            child: Image.asset(
                              'assets/biddyan_logo.png',
                              width: 96,
                              height: 34,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }

              return Scaffold(
                body: widget.navigationShell,
                bottomNavigationBar: navigation,
              );
            },
          ),
        ),
      );
}

/// Shows the auth screen until logged in, then the dashboard.
class _HomeGate extends StatelessWidget {
  const _HomeGate({this.showNotices = false});

  final bool showNotices;

  @override
  Widget build(BuildContext context) =>
      MobileDashboard(initialIndex: showNotices ? 1 : 0);
}

class _AdminGate extends ConsumerWidget {
  const _AdminGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    if (authState.user?.role != 'admin') {
      return const AuthScreen(initialRole: 'admin', redirectTo: '/admin');
    }
    return const AdminScreen();
  }
}

class _AdminSectionGate extends ConsumerWidget {
  const _AdminSectionGate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    if (authState.user?.role != 'admin') {
      return AuthScreen(
        initialRole: 'admin',
        redirectTo: GoRouterState.of(context).uri.toString(),
      );
    }
    return child;
  }
}

/// Loads the exam with [examId] into the session notifier, then renders the
/// live exam room.
class _ExamGate extends ConsumerStatefulWidget {
  const _ExamGate({required this.examId});

  final String examId;

  @override
  ConsumerState<_ExamGate> createState() => _ExamGateState();
}

class _ExamGateState extends ConsumerState<_ExamGate> {
  String? _error;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final loadedExamId = ref.read(examSessionNotifierProvider).exam?.id;
    if (_error == null && loadedExamId != widget.examId) {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final service = ExamService(apiClient);
      var examId = widget.examId;
      // Older offline links used a non-database placeholder ID. Resolve those
      // links to a real exam before querying PostgreSQL.
      if (examId == 'mock-exam-id') {
        final exams = await service.list();
        if (exams.isEmpty) {
          throw ApiException('কোনো পরীক্ষা পাওয়া যায়নি');
        }
        examId = exams.first.id;
      }
      final exam = await service.getById(examId);
      if (!mounted) return;
      final shouldStart = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AlertDialog(
                title: Text(exam.title),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.assignment_rounded,
                        size: 48, color: Color(0xFF00343A)),
                    const SizedBox(height: 12),
                    _ExamDetailRow(
                        label: 'প্রশ্ন', value: '${exam.questions.length}টি'),
                    _ExamDetailRow(
                        label: 'মোট নম্বর',
                        value: exam.totalMarks.toStringAsFixed(0)),
                    _ExamDetailRow(
                        label: 'সময়',
                        value: '${exam.durationMinutes} মিনিট'),
                    if (exam.negativeMarking > 0)
                      _ExamDetailRow(
                        label: 'নেগেটিভ মার্কিং',
                        value:
                            '${_formatExamNumber(exam.negativeMarking)} নম্বর',
                      ),
                    const SizedBox(height: 10),
                    const Text(
                      'পরীক্ষা শুরু করলে সময় গণনা শুরু হবে। সঠিক উত্তর পরীক্ষা চলাকালীন দেখানো হবে না।',
                      style: TextStyle(color: Color(0xFF687477)),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('বাতিল'),
                  ),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('পরীক্ষা শুরু করুন'),
                  ),
                ],
              ),
            ),
            if (kIsWeb)
              Builder(
                builder: (bannerContext) {
                  final isMobile = MediaQuery.sizeOf(bannerContext).width < 720;
                  return Positioned(
                    left: 0,
                    right: 0,
                    bottom: isMobile ? 112 : 12,
                    child: SafeArea(
                      top: false,
                      bottom: false,
                      child: Center(child: _ExamBannerAd()),
                    ),
                  );
                },
              ),
          ],
        ),
      );
      if (shouldStart != true) {
        if (mounted) context.pop();
        return;
      }
      ref.read(examSessionNotifierProvider.notifier).start(exam);
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('পরীক্ষা লোড করা যায়নি: $_error')),
      );
    }
    return ExamRoomScreen(examId: widget.examId);
  }
}

class _ExamBannerAd extends StatefulWidget {
  const _ExamBannerAd();

  @override
  State<_ExamBannerAd> createState() => _ExamBannerAdState();
}

class _ExamBannerAdState extends State<_ExamBannerAd> {
  static int _nextViewId = 0;
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'exam-banner-ad-${_nextViewId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (viewId) {
      final iframe = web.HTMLIFrameElement()
        ..title = 'Advertisement'
        ..src = Uri.base.resolve('/exam-ad.html?v=2').toString()
        ..style.border = '0'
        ..style.width = '320px'
        ..style.height = '50px'
        ..style.display = 'block'
        ..style.overflow = 'hidden'
        ..setAttribute('scrolling', 'no')
        ..setAttribute(
          'sandbox',
          'allow-scripts allow-same-origin allow-popups allow-top-navigation-by-user-activation',
        );
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 320,
      height: 50,
      child: ClipRect(child: HtmlElementView(viewType: _viewType)),
    );
  }
}

class _ExamDetailRow extends StatelessWidget {
  const _ExamDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF687477))),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

String _formatExamNumber(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
