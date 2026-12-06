import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:biddyan/main.dart';
import 'package:biddyan/core/router.dart' as app_router;
import 'package:biddyan/core/api_client.dart';
import 'package:biddyan/models/models.dart';
import 'package:biddyan/screens/books_screen.dart';
import 'package:biddyan/screens/courses_screen.dart';
import 'package:biddyan/screens/home_screen.dart';
import 'package:biddyan/screens/mobile_dashboard.dart';
import 'package:biddyan/screens/publications_screen.dart';
import 'package:biddyan/screens/viva_screens.dart';
import 'package:biddyan/screens/vocabulary_screen.dart';
import 'package:biddyan/screens/translation_screen.dart';
import 'package:biddyan/screens/english_list_screen.dart';
import 'package:biddyan/screens/district_map_screen.dart';
import 'package:biddyan/screens/admin_maps_screen.dart';
import 'package:biddyan/screens/admin_learning_content_screen.dart';
import 'package:biddyan/screens/admin_screen.dart';
import 'package:biddyan/screens/admin_management_pages.dart';
import 'package:biddyan/screens/admin_courses_screen.dart';
import 'package:biddyan/screens/admin_topics.dart';
import 'package:biddyan/screens/admin_topic_videos_screen.dart';
import 'package:biddyan/screens/subject_catalog_screen.dart';
import 'package:biddyan/screens/current_affairs_screen.dart';
import 'package:biddyan/screens/exam_calendar_screen.dart';
import 'package:biddyan/screens/grammar_screen.dart';
import 'package:biddyan/screens/iq_test_screen.dart';
import 'package:biddyan/screens/photo_cards_screen.dart';
import 'package:biddyan/screens/basic_math_screen.dart';
import 'package:biddyan/services/speech_service.dart';
import 'package:biddyan/services/course_service.dart';
import 'package:biddyan/services/services.dart';
import 'package:biddyan/widgets/brand_navigation.dart';
import 'package:biddyan/widgets/learning_inline_ad_banner.dart';
import 'package:biddyan/widgets/video_embed.dart';

void main() {
  test('Learning ads show after items 1, 6, 11, and 16', () {
    final adIndexes = List.generate(16, (index) => index)
        .where(shouldShowLearningAd);

    expect(adIndexes, [0, 5, 10, 15]);
  });

  testWidgets('Course module exam supports bulk MCQ import and bank picker',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const AdminCourseEditorScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.scrollUntilVisible(
      find.text('বিষয়ভিত্তিক কোর্স সিলেবাস'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('মডিউল যোগ করুন'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Bulk MCQ upload'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bulk MCQ upload'));
    await tester.pumpAndSettle();

    expect(find.text('Database থেকে MCQ'), findsOneWidget);
    expect(find.text('JSON file'), findsOneWidget);
    await tester.tap(find.text('Database থেকে MCQ'));
    await tester.pumpAndSettle();
    expect(find.text('Question Bank থেকে MCQ নিন'), findsOneWidget);
    expect(find.text('বিষয় / টপিক'), findsOneWidget);
    await tester.tap(find.text('বাতিল'));
    await tester.pumpAndSettle();

    final bulkInput = find.byWidgetPredicate((widget) =>
        widget is TextField && widget.decoration?.labelText == 'MCQ JSON');
    expect(bulkInput, findsOneWidget);
    await tester.enterText(
      bulkInput,
      '[{"question_text":"Capital of Bangladesh?","option_a":"Dhaka","option_b":"Chattogram","option_c":"Khulna","option_d":"Rajshahi","correct_option":"A"}]',
    );
    await tester.tap(find.text('MCQ যোগ করুন'));
    await tester.pumpAndSettle();
    expect(find.text('1টি MCQ মডিউলে যোগ হয়েছে'), findsOneWidget);
    expect(find.text('QUESTION 1'), findsOneWidget);
  });

  test('ApiClient clears expired sessions but preserves ordinary 401 errors',
      () async {
    var sessionExpired = false;
    final expiredClient = ApiClient(
      baseUrl: 'https://example.com',
      client: MockClient((_) async => http.Response(
          jsonEncode({'error': 'Invalid or expired authentication token'}),
          401)),
    )..onSessionExpired = () async => sessionExpired = true;

    await expectLater(
      expiredClient.get('admin/courses'),
      throwsA(isA<ApiException>()
          .having((error) => error.statusCode, 'statusCode', 401)),
    );
    expect(sessionExpired, isTrue);

    var ordinaryUnauthorizedExpiredSession = false;
    final loginClient = ApiClient(
      baseUrl: 'https://example.com',
      client: MockClient((_) async =>
          http.Response(jsonEncode({'error': 'Invalid credentials'}), 401)),
    )..onSessionExpired = () async => ordinaryUnauthorizedExpiredSession = true;

    await expectLater(
        loginClient.post('auth/login'), throwsA(isA<ApiException>()));
    expect(ordinaryUnauthorizedExpiredSession, isFalse);
  });

  testWidgets('App renders without crashing', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const ProviderScope(child: BidwaanApp()),
    );
    expect(find.byType(MobileDashboard), findsOneWidget);
    expect(find.text('আপনি কীভাবে প্রবেশ করবেন?'), findsNothing);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(Scaffold), findsWidgets);

    await tester.tap(find.byTooltip('সাইন ইন / অ্যাকাউন্ট খুলুন').first);
    await tester.pumpAndSettle();
    expect(find.text('আপনি কীভাবে প্রবেশ করবেন?'), findsOneWidget);

    app_router.router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(MobileDashboard), findsOneWidget);
  });

  test('CourseService accepts backend responses wrapped in a value array',
      () async {
    final apiClient = ApiClient(
      baseUrl: 'https://example.com',
      client: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'value': [
              {
                'id': 'demo-course',
                'title': 'Demo Course',
                'subtitle': 'Demo subtitle',
                'description': 'Demo description',
                'category': 'General Knowledge',
                'level': 'Everyone',
                'thumbnail_url': null,
                'price': '0.00',
                'is_enrolled': false,
                'module_count': 2,
                'lesson_count': 3,
                'completed_lessons': 0,
                'progress': 0,
              }
            ]
          }),
          200,
        );
      }),
    );

    final courses = await CourseService(apiClient).list();

    expect(courses, hasLength(1));
    expect(courses.first['title'], 'Demo Course');
  });

  test('CourseService uses the requested demo video only for the demo course',
      () async {
    final apiClient = ApiClient(
      baseUrl: 'https://example.com',
      client: MockClient((_) async =>
          http.Response(jsonEncode({'error': 'Unavailable'}), 503)),
    );
    final service = CourseService(apiClient);

    final demo = await service.get('demo-course');
    final lesson = (demo['modules'] as List).first['lessons'].first;
    expect(lesson['videoUrl'], 'https://www.youtube.com/watch?v=RhzNWUiPAjY');
    expect(demo['is_demo'], isTrue);

    await expectLater(
        service.get('missing-course'), throwsA(isA<ApiException>()));
  });

  testWidgets('Course detail subject filter fits a phone width',
      (tester) async {
    tester.view.physicalSize = const Size(328, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/courses/:courseId',
          builder: (context, state) => CourseDetailScreen(
            courseId: state.pathParameters['courseId']!,
          ),
        ),
      ],
      initialLocation: '/courses/demo-course',
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();

    expect(find.text('বিষয় অনুযায়ী দেখুন'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    final layoutError = tester.takeException();
    expect(layoutError, isNull);
  });

  test('ExamService can disable mock exams when an admin list request fails',
      () async {
    final apiClient = ApiClient(
      baseUrl: 'https://example.com',
      client: MockClient((_) async =>
          http.Response(jsonEncode({'error': 'Unavailable'}), 503)),
    );
    final service = ExamService(apiClient);

    expect(await service.list(), isNotEmpty);
    await expectLater(
      service.list(useMockDataOnError: false),
      throwsA(isA<ApiException>()),
    );
  });

  test('PublicationItem parses article, image, and action URL fields', () {
    final item = PublicationItem.fromJson({
      'id': 'publication-1',
      'type': 'job',
      'title': 'চাকরির বিজ্ঞপ্তি',
      'summary': 'সংক্ষিপ্ত বর্ণনা',
      'content': 'সম্পূর্ণ বিস্তারিত',
      'image_urls': ['/uploads/notice.jpg'],
      'website_url': 'https://example.com',
      'apply_url': 'https://example.com/apply',
      'pdf_url': '/api/publications/publication-1/pdf',
      'published_at': '2026-11-11T00:00:00.000Z',
    });

    expect(item.content, 'সম্পূর্ণ বিস্তারিত');
    expect(item.imageUrls, ['/uploads/notice.jpg']);
    expect(item.websiteUrl, 'https://example.com');
    expect(item.applyUrl, 'https://example.com/apply');
  });

  test('Exam calendar filters unscheduled exams and respects schedule bounds',
      () {
    final now = DateTime(2026, 11, 11, 12);
    Exam makeExam({
      DateTime? startsAt,
      DateTime? endsAt,
      bool isLive = false,
      int durationMinutes = 60,
    }) =>
        Exam(
          id: 'calendar-exam',
          title: 'Calendar exam',
          totalMarks: 100,
          passMark: 40,
          negativeMarking: 0.25,
          durationMinutes: durationMinutes,
          isLive: isLive,
          startsAt: startsAt,
          endsAt: endsAt,
        );

    expect(isCalendarExam(makeExam()), isFalse);
    expect(
      examCalendarStatus(
        makeExam(startsAt: now.add(const Duration(minutes: 1))),
        now: now,
      ),
      ExamTab.upcoming,
    );
    expect(
      examCalendarStatus(
        makeExam(
          startsAt: now,
          endsAt: now.add(const Duration(minutes: 1)),
        ),
        now: now,
      ),
      ExamTab.live,
    );
    expect(
      examCalendarStatus(
        makeExam(
          startsAt: now.subtract(const Duration(minutes: 1)),
          endsAt: now,
        ),
        now: now,
      ),
      ExamTab.archive,
    );
    expect(
      examCalendarStatus(
        makeExam(startsAt: now.subtract(const Duration(hours: 1))),
        now: now,
      ),
      ExamTab.archive,
    );
  });

  test('Video course categories use MCQ and written topic categories',
      () async {
    final apiClient = ApiClient(
      baseUrl: 'https://example.com',
      client: MockClient((request) async {
        return http.Response(
          jsonEncode([
            {
              'id': 'academic',
              'name': 'Academic',
              'question_type': 'mcq',
              'children': [
                {
                  'id': 'ssc',
                  'name': 'SSC',
                  'parent_id': 'academic',
                  'question_type': 'mcq',
                  'children': [],
                },
                {
                  'id': 'written-class',
                  'name': 'Class 1-8',
                  'parent_id': 'academic',
                  'question_type': 'written',
                  'children': [],
                },
                {
                  'id': 'mcq-class',
                  'name': 'Class1-8',
                  'parent_id': 'academic',
                  'question_type': 'mcq',
                  'children': [],
                },
                {
                  'id': 'video-topic',
                  'name': 'Video only',
                  'parent_id': 'academic',
                  'question_type': 'video',
                  'children': [],
                },
              ],
            },
          ]),
          200,
        );
      }),
    );

    final categories = await TopicService(apiClient).getCourseCategories();

    expect(categories, ['SSC', 'Class 1-8']);
  });

  testWidgets('Publication deep links open the publications screen',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: BidwaanApp()));
    app_router.router.go('/publications?type=job');
    await tester.pump();

    expect(find.byType(PublicationsScreen), findsOneWidget);
    expect(find.text('চাকরি / রুটিন / ফলাফল'), findsOneWidget);
  });

  testWidgets('Real Viva shortcut route opens the Viva list', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: BidwaanApp()));
    app_router.router.go('/vivas');
    await tester.pump();

    expect(find.byType(VivaListScreen), findsOneWidget);
    expect(find.text('রিয়েল ভাইভা'), findsOneWidget);
  });

  testWidgets('Vocabulary route opens the dedicated word page', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: BidwaanApp()));
    app_router.router.go('/vocabulary');
    await tester.pump();

    expect(find.byType(VocabularyScreen), findsOneWidget);
    expect(find.text('শব্দভান্ডার'), findsAtLeastNWidgets(1));
  });

  testWidgets('Vocabulary search, favorites, and grid mode work',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeLearningContentService([
      LearningContent(
        id: 'quaint',
        kind: 'vocabulary',
        topic: 'A',
        subtopic: '',
        title: 'Quaint',
        summary: 'সুন্দর ও পুরোনো',
        content: 'They stayed in a quaint village home.',
        metadata: {'synonyms': 'charming, picturesque'},
        publishedAt: DateTime(2026),
      ),
      LearningContent(
        id: 'inevitable',
        kind: 'vocabulary',
        topic: 'I',
        subtopic: '',
        title: 'Inevitable',
        summary: 'অবশ্যম্ভাবী',
        content: '',
        publishedAt: DateTime(2026),
      ),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: VocabularyScreen(service: service),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('vocabulary-search')),
      'inevitable',
    );
    await tester.pumpAndSettle();
    expect(find.text('Inevitable'), findsOneWidget);
    expect(find.text('Quaint'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('vocabulary-favorite-inevitable')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('vocabulary-clear-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('☆ পছন্দ'));
    await tester.pumpAndSettle();
    expect(find.text('Inevitable'), findsOneWidget);
    expect(find.text('Quaint'), findsNothing);

    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('vocabulary-word-inevitable')),
      findsOneWidget,
    );
  });

  testWidgets('Translation route opens the bilingual practice page',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: BidwaanApp()));
    app_router.router.go('/translation');
    await tester.pump();

    expect(find.byType(TranslationScreen), findsOneWidget);
    expect(find.text('Translation'), findsOneWidget);
  });

  testWidgets('English List and Maps routes open their pages', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: BidwaanApp()));
    app_router.router.go('/english-list');
    await tester.pump();
    expect(find.byType(EnglishListScreen), findsOneWidget);
    expect(find.text('English List'), findsAtLeastNWidgets(1));

    app_router.router.go('/maps');
    await tester.pump();
    expect(find.byType(BangladeshDistrictMapScreen), findsOneWidget);
  });

  testWidgets('Learning content routes open their dedicated screens',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: BidwaanApp()));

    app_router.router.go('/current-affairs');
    await tester.pump();
    expect(find.byType(CurrentAffairsScreen), findsOneWidget);

    app_router.router.go('/grammar');
    await tester.pump();
    expect(find.byType(GrammarScreen), findsOneWidget);

    app_router.router.go('/photo-cards');
    await tester.pump();
    expect(find.byType(PhotoCardsScreen), findsOneWidget);

    app_router.router.go('/basic-math');
    await tester.pump();
    expect(find.byType(BasicMathScreen), findsOneWidget);

    app_router.router.go('/iq-test');
    await tester.pump();
    expect(find.byType(IqTestScreen), findsOneWidget);
  });

  testWidgets('Knowledge Booster offers IQ Test in place of Photo Cards',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: KnowledgeBooster())),
    );

    expect(find.text('IQ Test'), findsOneWidget);
    expect(find.text('Photo Card'), findsNothing);
  });

  testWidgets('Admin Learning Content screen exposes content types',
      (tester) async {
    final service = _FakeLearningContentService(
      [],
      topicNames: ['SSC', 'BCS'],
    );
    await tester.pumpWidget(
      MaterialApp(home: AdminLearningContentScreen(service: service)),
    );
    await tester.pump();

    expect(find.text('Content type'), findsOneWidget);
    expect(find.text('JSON file নির্বাচন'), findsOneWidget);
    expect(find.byKey(const ValueKey('learning-content-json-input')),
      findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('learning-content-topic')));
    await tester.pumpAndSettle();
    expect(find.text('SSC'), findsOneWidget);
    await tester.tap(find.text('SSC').last);
    await tester.pumpAndSettle();
    expect(find.text('SSC'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('learning-content-topic')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ নতুন topic তৈরি করুন'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Grammar rules',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'তৈরি করুন'));
    await tester.pumpAndSettle();
    expect(service.topics, contains('Grammar rules'));

    await tester.tap(find.byKey(const ValueKey('learning-content-kind')));
    await tester.pumpAndSettle();
    expect(find.text('Photo Card'), findsOneWidget);
    expect(find.text('বেসিক ম্যাথ'), findsOneWidget);
    expect(find.text('Vocabulary'), findsAtLeastNWidgets(1));
    expect(find.text('English Booster'), findsOneWidget);
    expect(find.text('Translation'), findsOneWidget);
    await tester.tap(find.text('Vocabulary').last);
    await tester.pumpAndSettle();

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('learning-content-kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English Booster').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('ব্যাখ্যা (ঐচ্ছিক)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('সঠিক উত্তর'), findsOneWidget);
    expect(find.text('Prompt / Question'), findsOneWidget);
    expect(find.text('ব্যাখ্যা (ঐচ্ছিক)'), findsOneWidget);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('learning-content-kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Translation').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('English translation'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('বাংলা বাক্য'), findsOneWidget);
    expect(find.text('English translation'), findsOneWidget);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1800));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('learning-content-kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Photo Card').last);
    await tester.pumpAndSettle();
    expect(find.text('একাধিক JPG/PNG ছবি নির্বাচন'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('একটি card-এ একাধিক JPG/PNG ছবি দিন'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
  });

  testWidgets('Admin Learning Content accepts pasted JSON for bulk upload',
      (tester) async {
    final service = _FakeLearningContentService(
      [],
      topicNames: ['SSC'],
    );
    await tester.pumpWidget(
      MaterialApp(home: AdminLearningContentScreen(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('learning-content-topic')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SSC').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('learning-content-json-input')),
      '[{"title":"Abandon","summary":"ত্যাগ করা","content":"They abandoned the plan."}]',
    );
    await tester.tap(find.text('Bulk upload'));
    await tester.pumpAndSettle();

    expect(service.lastBulkKind, 'current_affair');
    expect(service.lastBulkTopic, 'SSC');
    expect(service.lastBulkItems.single['title'], 'Abandon');
  });

  testWidgets('Admin hub exposes the Booster publication manager',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: AdminScreen()),
      ),
    );

    await tester.scrollUntilVisible(
      find.text('Learning Content পরিচালনা'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Learning Content পরিচালনা'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, 'ভিডিও পরিচালনা'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.widgetWithText(ListTile, 'ভিডিও পরিচালনা'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('চাকরি / রুটিন / ফলাফল'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('চাকরি / রুটিন / ফলাফল'), findsOneWidget);
  });

  testWidgets('Admin results filters and rows render on a mobile viewport',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final service = ExamService(
      ApiClient(
        baseUrl: 'https://example.com',
        client: MockClient((_) async => http.Response(
              jsonEncode([
                {
                  'id': 'attempt-1',
                  'exam_id': 'exam-1',
                  'user_id': 'user-1',
                  'score': '1.75',
                  'correct_count': 1,
                  'wrong_count': 0,
                  'rank': 1,
                  'submitted_at': '2026-11-20T10:00:00.000Z',
                  'exam_title': 'Demo Exam',
                  'display_name': 'Student',
                  'phone_number': '01000000000',
                  'category_name': 'Admission',
                  'question_type': 'mcq',
                  'batches': [],
                  'editable': true,
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            )),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: AdminResultsPage(examService: service),
            bottomNavigationBar: const SizedBox(height: 52),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ফলাফল ফিল্টার'), findsOneWidget);
    expect(find.text('পরীক্ষা / প্রশ্ন'), findsOneWidget);
    expect(find.text('ক্যাটাগরি'), findsOneWidget);
    expect(find.text('প্রশ্নের ধরন'), findsOneWidget);
    expect(find.text('Exam type'), findsOneWidget);
    expect(find.text('Exam batch'), findsOneWidget);
    expect(find.text('PDF / Print'), findsOneWidget);
    expect(find.text('1 জন অংশগ্রহণকারী'), findsOneWidget);
    expect(find.text('Student • Demo Exam'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admin results stay overflow-free on narrow screens',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final service = ExamService(
      ApiClient(
        baseUrl: 'https://example.com',
        client: MockClient((_) async => http.Response(jsonEncode([
          {
            'id': 'attempt-1',
            'exam_id': 'exam-1',
            'user_id': 'user-1',
            'score': null,
            'correct_count': null,
            'wrong_count': null,
            'rank': null,
            'submitted_at': '2026-11-20T10:00:00.000Z',
            'exam_title': '????',
            'display_name': 'Student',
            'phone_number': '01000000000',
            'category_name': 'Admission',
            'question_type': 'mcq',
            'batches': [],
            'editable': true,
          },
        ]), 200, headers: {'content-type': 'application/json'})),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: AdminResultsPage(examService: service)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 জন অংশগ্রহণকারী'), findsOneWidget);
    expect(find.text('PDF / Print'), findsOneWidget);
    expect(find.text('Student • Admission • MCQ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admin results filters stay visible while loading',
      (tester) async {
    final response = Completer<http.Response>();
    final service = ExamService(
      ApiClient(
        baseUrl: 'https://example.com',
        client: MockClient((_) => response.future),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: AdminResultsPage(examService: service),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('ফলাফল ফিল্টার'), findsOneWidget);
    expect(find.text('পরীক্ষা / প্রশ্ন'), findsOneWidget);
    expect(find.text('PDF / Print'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);

    response.complete(http.Response(
      '[]',
      200,
      headers: {'content-type': 'application/json'},
    ));
    await tester.pumpAndSettle();
    expect(find.text('এই filter-এ কোনো অংশগ্রহণকারী পাওয়া যায়নি।'), findsOneWidget);
  });

  testWidgets('Admin topic creation supports video topics', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: TopicsPanel(topics: const [], notifier: TopicsNotifier()),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('topic-question-type')));
    await tester.pumpAndSettle();
    expect(find.text('MCQ'), findsAtLeastNWidgets(1));
    expect(find.text('Written'), findsAtLeastNWidgets(1));
    expect(find.text('Video'), findsOneWidget);
  });

  testWidgets('Admin topic editor dismisses without a framework error',
      (tester) async {
    const topics = [
      TopicNode(
        id: 'medical',
        name: 'Medical',
        children: [TopicNode(id: 'biology', name: 'Biology')],
      ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: TopicsPanel(topics: topics, notifier: TopicsNotifier()),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('নাম পরিবর্তন করুন').first);
    await tester.pumpAndSettle();
    expect(find.text('বিষয় সম্পাদনা'), findsOneWidget);
    expect(find.text('Nested topic-এর MCQ-তেও প্রয়োগ করুন'), findsOneWidget);

    await tester.tap(find.text('বাতিল'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('নাম পরিবর্তন করুন').first);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admin can duplicate a nested leaf topic', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const topics = [
      TopicNode(
        id: 'root',
        name: 'Root',
        children: [
          TopicNode(
            id: 'child',
            name: 'Child',
            children: [TopicNode(id: 'leaf', name: 'Leaf')],
          ),
        ],
      ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: TopicsPanel(topics: topics, notifier: TopicsNotifier()),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Root'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Child'));
    await tester.pumpAndSettle();
    expect(
      find.byTooltip('টপিক ও সাবটপিক ডুপ্লিকেট করুন'),
      findsNWidgets(3),
    );

    await tester.tap(find.byTooltip('টপিক ও সাবটপিক ডুপ্লিকেট করুন').last);
    await tester.pumpAndSettle();
    expect(find.text('"Leaf" ডুপ্লিকেট করুন'), findsOneWidget);
    expect(find.text('এই topic এবং এর সব nested subtopic কপি হবে।'), findsOneWidget);
    expect(find.text('প্রশ্ন ও কনটেন্ট-সহ ডুপ্লিকেট করুন'), findsOneWidget);

    await tester.tap(find.text('বাতিল'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admin can add YouTube videos to a video topic', (tester) async {
    final videoService = _FakeTopicVideoService();
    await tester.pumpWidget(
      MaterialApp(
        home: AdminTopicVideosScreen(
          topicService: _FakeTopicService(_videoTopicTree),
          videoService: videoService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('admin-video-topic')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-video-topic')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('topic-picker-class-1-8')).last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('admin-video-title')),
      'ভগ্নাংশের পরিচিতি',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-video-url')),
      'https://youtu.be/abcd1234',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('admin-video-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-video-save')));
    await tester.pumpAndSettle();

    expect(videoService.videos, hasLength(1));
    expect(videoService.videos.single.title, 'ভগ্নাংশের পরিচিতি');
    expect(find.text('ভগ্নাংশের পরিচিতি'), findsOneWidget);
  });

  testWidgets('Subject Catalog expands video topic into an embed player',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final topic = _videoTopicTree.single.children.single;
    final catalog = SubjectCatalogScreen(
      categoryName: 'SSC',
      topicService: _FakeTopicService(_videoTopicTree),
      questionService: _FakeQuestionService(),
      writtenQuestionService: _FakeWrittenQuestionService(),
      videoService: _FakeTopicVideoService([
        TopicVideo(
          id: 'lesson-1',
          topicId: topic.id,
          topicName: topic.name,
          title: 'ভগ্নাংশের পরিচিতি',
          videoUrl: 'https://youtu.be/abcd1234',
        ),
        TopicVideo(
          id: 'lesson-2',
          topicId: topic.id,
          topicName: topic.name,
          title: 'ভগ্নাংশের অনুশীলন',
          videoUrl: 'https://youtu.be/efgh5678',
        ),
      ]),
    );
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, __) => catalog)],
    );
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();

    expect(find.text('MCQ Section'), findsOneWidget);
    expect(find.text('Written Section'), findsNothing);
    expect(find.text('Video Section'), findsNothing);
    await tester.tap(find.text('Written'));
    await tester.pumpAndSettle();
    expect(find.text('Written Section'), findsOneWidget);
    expect(find.text('MCQ Section'), findsNothing);
    await tester.tap(find.text('Video'));
    await tester.pumpAndSettle();
    expect(find.text('Video Section'), findsOneWidget);
    expect(find.text('Written Section'), findsNothing);
    expect(find.text('2টি ভিডিও'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('video-topic-ssc')));
    await tester.tap(find.byKey(const ValueKey('video-topic-ssc')));
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.byKey(const ValueKey('video-topic-class-1-8')));
    await tester.tap(find.byKey(const ValueKey('video-topic-class-1-8')));
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.byKey(const ValueKey('topic-video-lesson-1')));
    await tester.tap(find.byKey(const ValueKey('topic-video-lesson-1')));
    await tester.pumpAndSettle();
    expect(find.byType(VideoEmbed), findsOneWidget);
  });

  testWidgets('Current Affairs shows category news and date filtering',
      (tester) async {
    final service = _FakeLearningContentService([
      _sampleLearningContent(
        id: 'econ-latest',
        kind: 'current_affair',
        topic: 'Economics',
        title: 'সাম্প্রতিক অর্থনীতি',
        publishedAt: DateTime(2026, 10, 31),
      ),
      _sampleLearningContent(
        id: 'econ-older',
        kind: 'current_affair',
        topic: 'Economics',
        title: 'আগের অর্থনীতি সংবাদ',
        publishedAt: DateTime(2026, 10, 30),
      ),
      _sampleLearningContent(
        id: 'politics',
        kind: 'current_affair',
        topic: 'Politics',
        title: 'রাজনীতি সংবাদ',
        publishedAt: DateTime(2026, 10, 31),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(home: CurrentAffairsScreen(service: service)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Economics'));
    await tester.pumpAndSettle();

    expect(find.text('সাম্প্রতিক অর্থনীতি'), findsOneWidget);
    expect(find.text('রাজনীতি সংবাদ'), findsNothing);
    await tester.tap(find.text('30'));
    await tester.pumpAndSettle();
    expect(find.text('আগের অর্থনীতি সংবাদ'), findsOneWidget);
    expect(find.text('সাম্প্রতিক অর্থনীতি'), findsNothing);
  });

  testWidgets('Grammar filters topics and expands rule details',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final service = _FakeLearningContentService([
      _sampleLearningContent(
        id: 'grammar-samas',
        kind: 'grammar',
        topic: 'সমাস',
        title: 'দ্বন্দ্ব সমাস',
        content: 'দিন ও রাত = দিনরাত।',
      ),
      _sampleLearningContent(
        id: 'grammar-spelling',
        kind: 'grammar',
        topic: 'সঠিক বানান',
        title: 'মুহূর্ত',
        content: 'মুহূর্ত সঠিক বানান।',
      ),
    ]);

    await tester.pumpWidget(MaterialApp(home: GrammarScreen(service: service)));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('grammar-bookmark-grammar-samas')),
    );
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getStringList('biddyan.grammar.bookmarks'),
      contains('grammar-samas'),
    );
    await tester.tap(find.byKey(const ValueKey('grammar-bookmarks-filter')));
    await tester.pumpAndSettle();
    expect(find.text('দ্বন্দ্ব সমাস'), findsOneWidget);
    expect(find.text('মুহূর্ত'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('grammar-topic-all')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('grammar-topic-filters')),
      const Offset(-220, 0),
    );
    await tester.pumpAndSettle();
    final samasFilter = find.byKey(const ValueKey('grammar-topic-সমাস'));
    await tester.ensureVisible(samasFilter);
    await tester.tap(samasFilter);
    await tester.pumpAndSettle();
    expect(find.text('দ্বন্দ্ব সমাস'), findsOneWidget);
    expect(find.text('মুহূর্ত'), findsNothing);
    expect(find.text('দিন ও রাত = দিনরাত।'), findsOneWidget);
    await tester.tap(find.text('দ্বন্দ্ব সমাস'));
    await tester.pumpAndSettle();
    expect(find.text('দিন ও রাত = দিনরাত।'), findsNothing);
    await tester.tap(find.text('দ্বন্দ্ব সমাস'));
    await tester.pumpAndSettle();
    expect(find.text('দিন ও রাত = দিনরাত।'), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('grammar-topic-filters')),
      const Offset(500, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('grammar-topic-all')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('grammar-search')), 'মুহূর্ত');
    await tester.pumpAndSettle();
    expect(find.text('মুহূর্ত'), findsNWidgets(2));
    expect(find.text('দ্বন্দ্ব সমাস'), findsNothing);
  });

  testWidgets('Photo Cards navigate topic to person gallery', (tester) async {
    final service = _FakeLearningContentService([
      _sampleLearningContent(
        id: 'poet-card',
        kind: 'photo_card',
        topic: 'কবি পরিচিতি',
        subtopic: 'রবীন্দ্রনাথ ঠাকুর',
        title: 'কবির পরিচিতি',
        imageUrls: ['', ''],
      ),
      _sampleLearningContent(
        id: 'poet-card-two',
        kind: 'photo_card',
        topic: 'কবি পরিচিতি',
        subtopic: 'রবীন্দ্রনাথ ঠাকুর',
        title: 'কবির কর্মজীবন',
        imageUrl: '',
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(home: PhotoCardsScreen(service: service)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('কবি পরিচিতি'));
    await tester.pumpAndSettle();
    expect(find.text('2টি card'), findsOneWidget);
    await tester.tap(find.text('রবীন্দ্রনাথ ঠাকুর'));
    await tester.pumpAndSettle();
    expect(find.text('কবির পরিচিতি'), findsOneWidget);
    expect(find.text('কবির কর্মজীবন'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    await tester.drag(find.byType(PageView).first, const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
  });

  test('LearningContent parses image arrays and legacy single image URLs', () {
    LearningContent createContent(Map<String, dynamic> extra) =>
        LearningContent.fromJson({
          'id': 'photo-model',
          'kind': 'photo_card',
          'topic': 'কবি',
          'subtopic': 'কবি একজন',
          'title': 'পরিচিতি',
          'summary': '',
          'content': 'বিবরণ',
          'publishedAt': '2026-11-01',
          ...extra,
        });

    expect(
        createContent({
          'imageUrls': ['/one.jpg', '/two.png']
        }).imageUrls,
        ['/one.jpg', '/two.png']);
    expect(
        createContent({'imageUrl': '/legacy.jpg'}).imageUrls, ['/legacy.jpg']);
  });

  testWidgets('Basic Math filters tips by topic and subtopic', (tester) async {
    final service = _FakeLearningContentService([
      _sampleLearningContent(
        id: 'math-percent',
        kind: 'math_trick',
        topic: 'শতকরা',
        subtopic: '১০% হিসাব',
        title: 'দশ শতাংশ',
      ),
      _sampleLearningContent(
        id: 'math-fraction',
        kind: 'math_trick',
        topic: 'ভগ্নাংশ',
        subtopic: 'সমান হর',
        title: 'ভগ্নাংশ যোগ',
      ),
    ]);

    await tester
        .pumpWidget(MaterialApp(home: BasicMathScreen(service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'শতকরা'));
    await tester.pumpAndSettle();
    expect(find.text('দশ শতাংশ'), findsOneWidget);
    expect(find.text('ভগ্নাংশ যোগ'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, '১০% হিসাব'));
    await tester.pumpAndSettle();
    expect(find.text('দশ শতাংশ'), findsOneWidget);
  });

  testWidgets('Translation toggles direction and checks exam answers',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: TranslationScreen(
          service: _FakeLearningContentService([
            _sampleLearningContent(
              id: 'translation-hard-work',
              kind: 'translation',
              topic: 'প্রবাদ ও নীতিবাক্য',
              title: 'পরিশ্রম সৌভাগ্যের প্রসূতি।',
              content: 'Hard work is the key to success.',
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hard work is the key to success.'), findsOneWidget);

    await tester.tap(find.text('English → বাংলা'));
    await tester.pumpAndSettle();
    expect(find.text('পরিশ্রম সৌভাগ্যের প্রসূতি।'), findsOneWidget);

    await tester.tap(find.text('Exam mode'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'পরিশ্রম সৌভাগ্যের প্রসূতি।',
    );
    await tester.tap(find.byTooltip('উত্তর জমা দিন').first);
    await tester.pumpAndSettle();
    expect(find.text('সঠিক উত্তর'), findsOneWidget);

    expect(tester.takeException(), isNull);
    expect(find.text('Choose the correct verb'), findsNothing);
  });

  testWidgets('English List filters topics and checks practice answers',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(900, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: EnglishListScreen(
          service: _FakeLearningContentService([
            _sampleLearningContent(
              id: 'tense-goes',
              kind: 'english_booster',
              topic: 'Tense',
              title: 'Choose the correct verb',
              content: 'She ___ to class every morning.',
              summary: 'goes',
            ),
            _sampleLearningContent(
              id: 'tense-flew',
              kind: 'english_booster',
              topic: 'Verb',
              title: 'Choose the correct form',
              content: 'The birds ___ across the sky.',
              summary: 'flew',
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('english-bookmark-tense-goes')),
    );
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getStringList('biddyan.english_list.bookmarks'),
      contains('tense-goes'),
    );
    await tester.tap(find.byKey(const ValueKey('english-bookmarks-filter')));
    await tester.pumpAndSettle();
    expect(find.text('Choose the correct verb'), findsOneWidget);
    expect(find.text('Choose the correct form'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('english-topic-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('english-topic-Tense')));
    await tester.pumpAndSettle();
    expect(find.textContaining('She ___ to class every morning.'),
        findsNWidgets(2));
    expect(find.textContaining('The birds ___ across the sky.'), findsNothing);

    await tester.tap(find.text('Practice mode'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('english-answer-tense-goes')),
      'goes',
    );
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    expect(find.text('সঠিক উত্তর'), findsOneWidget);
  });

  testWidgets('Maps admin can select the upload country', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AdminMapsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('বাংলাদেশ'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('India').last);
    await tester.pumpAndSettle();
    expect(find.text('India'), findsOneWidget);
  });

  testWidgets('Vocabulary filters by initial and expands word details',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyScreen(
          service: _FakeLearningContentService([
            _sampleLearningContent(
              id: 'word-abandon',
              kind: 'vocabulary',
              topic: 'A',
              title: 'Abandon',
              summary: 'ত্যাগ করা',
              content: 'They had to abandon the old plan.',
              metadata: {
                'synonyms': 'leave, forsake',
                'antonyms': 'keep',
              },
            ),
            _sampleLearningContent(
              id: 'word-benevolent',
              kind: 'vocabulary',
              topic: 'B',
              title: 'Benevolent',
              summary: 'দয়ালু, পরোপকারী',
              content: 'The benevolent teacher helped every student.',
              metadata: {
                'synonyms': 'kind, charitable',
                'antonyms': 'cruel',
              },
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Abandon'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('vocabulary-letter-B')));
    await tester.pumpAndSettle();
    expect(find.text('Benevolent'), findsOneWidget);
    expect(find.text('Abandon'), findsNothing);
    expect(find.text('দয়ালু, পরোপকারী'), findsOneWidget);

    await tester.tap(find.text('সব'));
    await tester.pumpAndSettle();
    expect(find.text('Abandon'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('vocabulary-letter-B')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Benevolent'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Synonym'), findsOneWidget);
    expect(find.textContaining('Antonym'), findsOneWidget);
    expect(find.text('The benevolent teacher helped every student.'),
        findsOneWidget);
  });

  test('Book document preserves pages and publication state', () {
    final document = BookDocument(
      title: 'বাংলা নোট',
      bookType: 'notes',
      topicId: 'topic-id',
      content: {
        'pages': [
          {
            'blocks': [
              {'type': 'text', 'text': 'অধ্যায় এক'},
              {
                'type': 'mcq',
                'questions': [
                  {'id': 'question-id'}
                ]
              },
            ],
          },
          {'blocks': <Map<String, dynamic>>[]},
        ],
      },
      isPublished: true,
    );

    final payload = document.toJson();
    final restored = BookDocument.fromJson({
      'id': 'book-id',
      'topic_name': 'বাংলা',
      ...payload,
    });

    expect(restored.title, 'বাংলা নোট');
    expect(restored.topicId, 'topic-id');
    expect(restored.isPublished, isTrue);
    expect((restored.content['pages'] as List).length, 2);
    expect(
      (((restored.content['pages'] as List).first as Map)['blocks'] as List)
          .length,
      2,
    );
  });

  test('Viva interview parses category and interviewer turns', () {
    final viva = VivaInterview.fromJson({
      'id': 'viva-id',
      'title': 'বিসিএস নমুনা',
      'category': 'bcs',
      'subcategory': 'administration',
      'summary': 'Demo',
      'publishedAt': '2026-10-31',
      'turnCount': 1,
      'turns': [
        {
          'interviewer': 'ইন্টারভিউয়ার ১',
          'question': 'প্রশ্ন',
          'answer': 'উত্তর',
        },
      ],
    });

    expect(viva.categoryLabel, 'বিসিএস');
    expect(viva.subcategoryLabel, 'প্রশাসন');
    expect(viva.turnCount, 1);
    expect(viva.turns.single.interviewer, 'ইন্টারভিউয়ার ১');
  });

  testWidgets('BCS filter reveals subcategories and filters the list',
      (tester) async {
    final service = _FakeVivaService([
      _sampleViva(
        id: 'admin-viva',
        title: 'বিসিএস প্রশাসন নমুনা',
        category: 'bcs',
        subcategory: 'administration',
      ),
      _sampleViva(
        id: 'bank-viva',
        title: 'ব্যাংক নমুনা',
        category: 'bank',
      ),
    ]);

    await tester
        .pumpWidget(MaterialApp(home: VivaListScreen(service: service)));
    await tester.pumpAndSettle();

    expect(find.text('প্রশাসন'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'বিসিএস'));
    await tester.pumpAndSettle();

    expect(find.text('প্রশাসন'), findsWidgets);
    expect(find.text('পররাষ্ট্র'), findsOneWidget);
    expect(find.text('পুলিশ'), findsOneWidget);
    expect(find.text('কাস্টম'), findsOneWidget);
    expect(find.text('স্বাস্থ্য'), findsOneWidget);
    expect(find.text('শিক্ষক'), findsOneWidget);
    expect(find.text('অন্যান্য'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'প্রশাসন'));
    await tester.pumpAndSettle();

    expect(find.text('বিসিএস প্রশাসন নমুনা'), findsOneWidget);
    expect(find.text('ব্যাংক নমুনা'), findsNothing);
  });

  testWidgets('Candidate avatar sits to the right of their answer',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final service = _FakeVivaService([_sampleViva(id: 'viva-detail')]);

    await tester.pumpWidget(
      MaterialApp(
        home: VivaDetailScreen(vivaId: 'viva-detail', service: service),
      ),
    );
    await tester.pumpAndSettle();

    final answer = tester.getRect(
      find.byKey(const ValueKey('candidate-answer-bubble')),
    );
    final avatar = tester.getRect(
      find.byKey(const ValueKey('candidate-answer-avatar')),
    );
    expect(avatar.left, greaterThanOrEqualTo(answer.right));
  });

  test('Viva voice playback only reads the question and answer text', () {
    final viva = VivaInterview(
      id: 'voice-viva',
      title: 'ভাইভা শিরোনাম',
      category: 'bcs',
      summary: 'এই সারাংশটি শুনানো উচিত নয়',
      publishedAt: DateTime(2026, 10, 31),
      turns: const [
        VivaTurn(
          interviewer: 'ইন্টারভিউয়ার ১',
          question: 'আপনি কেন এই পদে আবেদন করেছেন?',
          answer: 'আমি দক্ষতা, উৎসাহ ও দীর্ঘ অভিজ্ঞতার জন্য আবেদন করছি।',
        ),
      ],
    );

    final segments = buildVivaSpeechSegments(viva);

    expect(
      segments.map((segment) => segment.text),
      [
        'আপনি কেন এই পদে আবেদন করেছেন?',
        'আমি দক্ষতা, উৎসাহ ও দীর্ঘ অভিজ্ঞতার জন্য আবেদন করছি।',
      ],
    );
    expect(
      segments.map((segment) => segment.gender),
      [SpeechGender.male, SpeechGender.male],
    );

    final femaleViva = VivaInterview(
      id: 'female-voice-viva',
      title: 'ভাইভা শিরোনাম',
      category: 'bcs',
      candidateGender: 'female',
      summary: '',
      publishedAt: DateTime(2026, 10, 31),
      turns: viva.turns,
    );
    expect(
      buildVivaSpeechSegments(femaleViva).map((segment) => segment.gender),
      [SpeechGender.male, SpeechGender.female],
    );
  });

  test('Missing Bengali voice reports guidance without Bad state', () async {
    const channel = MethodChannel('flutter_tts');
    var speakCalled = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isLanguageAvailable') return false;
      if (call.method == 'speak') speakCalled = true;
      return 1;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final service = SpeechPlaybackService.instance;
    await service.speakText('বাংলা প্রশ্ন');

    expect(service.errorMessage, contains('বাংলা TTS voice নেই'));
    expect(service.errorMessage, isNot(contains('Bad state')));
    expect(speakCalled, isFalse);
  });

  test('Bundled Bengali font supports multi-page PDF generation', () async {
    final regularBytes = await rootBundle.load(
      'assets/fonts/NotoSerifBengali-Regular.ttf',
    );
    final boldBytes = await rootBundle.load(
      'assets/fonts/NotoSerifBengali-Bold.ttf',
    );

    final regular = pw.Font.ttf(regularBytes);
    final bold = pw.Font.ttf(boldBytes);

    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );
    for (var page = 0; page < 2; page++) {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          header: (_) => pw.Text(
            'CUSTOM',
            style: pw.TextStyle(fontFallback: [pw.Font.helvetica()]),
          ),
          build: (_) => [
            pw.Text(
              'বাংলা অধ্যায় $page',
              style: pw.TextStyle(fontFallback: [pw.Font.helvetica()]),
            ),
          ],
        ),
      );
    }

    final bytes = await pdf.save();
    expect(bytes.length, greaterThan(500));
  });

  testWidgets('BrandHeader does not overflow on narrow screens',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(
            appBar: BrandHeader(),
            body: SizedBox.shrink(),
          ),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile header shows the signed-in profile avatar',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'biddyan.auth.token': 'test-token',
      'biddyan.auth.user': jsonEncode({
        'userId': '00000000-0000-4000-8000-000000000001',
        'phoneNumber': '01800000000',
        'displayName': 'Admin User',
        'role': 'admin',
      }),
    });

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(
            appBar: BrandHeader(),
            body: SizedBox.expand(),
          ),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const Text('Profile destination'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('নোটিশ'), findsOneWidget);
    expect(find.byTooltip('প্রোফাইল: Admin User'), findsOneWidget);
    await tester.tap(find.byTooltip('প্রোফাইল: Admin User'));
    await tester.pumpAndSettle();
    expect(find.text('Profile destination'), findsOneWidget);
  });

  testWidgets('Books screen search row fits on narrow screens', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const BooksScreen(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Home publication highlights show all three categories',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: PublicationHighlights()),
      ),
    );

    expect(find.text('চাকরির বিজ্ঞপ্তি'), findsOneWidget);
    expect(find.text('পরীক্ষার রুটিন'), findsOneWidget);
    expect(find.text('ফলাফল'), findsOneWidget);
  });

  testWidgets('Publication categories stay in one row on mobile',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(12),
            child: PublicationHighlights(),
          ),
        ),
      ),
    );

    final job = tester.getTopLeft(find.text('চাকরির বিজ্ঞপ্তি'));
    final routine = tester.getTopLeft(find.text('পরীক্ষার রুটিন'));
    final result = tester.getTopLeft(find.text('ফলাফল'));

    expect(routine.dy, job.dy);
    expect(result.dy, job.dy);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Active dashboard includes publications in Knowledge Booster',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const MobileDashboard(),
        ),
        GoRoute(
          path: '/subject-catalog',
          builder: (context, state) => Text(
            state.uri.queryParameters['category'] ?? '',
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pump();

    expect(find.text('Knowledge Booster'), findsOneWidget);
    expect(find.text('চাকরির বিজ্ঞপ্তি'), findsOneWidget);
    expect(find.text('পরীক্ষার রুটিন'), findsOneWidget);
    expect(find.text('ফলাফল'), findsNothing);
    expect(find.text('রিয়েল ভাইভা'), findsOneWidget);
    expect(find.text('চাকরি, রুটিন ও ফলাফল'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Class 1-8'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('নন-ক্যাডার'), findsNothing);
    await tester.tap(find.text('Class 1-8'));
    await tester.pumpAndSettle();
    expect(find.text('Class1-8'), findsOneWidget);
  });

  testWidgets('Desktop dashboard opens its side nav on demand', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const MobileDashboard(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pump();

    expect(find.text('আপনার প্রস্তুতি, এক জায়গায়'), findsOneWidget);
    expect(find.text('Knowledge Booster'), findsAtLeastNWidgets(1));
    expect(find.text('শেখা ও প্রস্তুতি'), findsNothing);
    expect(find.text('এক্সাম ব্যাচ'), findsNothing);
    await tester.tap(find.byTooltip('মেনু খুলুন'));
    await tester.pumpAndSettle();
    expect(find.text('শেখা ও প্রস্তুতি'), findsOneWidget);
    expect(find.text('চাকরি, রুটিন ও ফলাফল'), findsNothing);
    expect(find.text('এক্সাম ব্যাচে যোগ দিন'), findsOneWidget);
    final drawer = find.byType(Drawer);
    expect(
      find.descendant(of: drawer, matching: find.text('রিয়েল ভাইভা')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('ফলাফল')),
      findsNothing,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('রুটিন')),
      findsNothing,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('Knowledge Booster')),
      findsNothing,
    );
    expect(find.byType(BrandBottomNavigation), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Desktop sidebar shows Admin Panel only to admins',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Future<void> pumpWithRole(String role) async {
      SharedPreferences.setMockInitialValues({
        'biddyan.auth.token': 'test-token',
        'biddyan.auth.user': jsonEncode({
          'userId': '00000000-0000-4000-8000-000000000001',
          'phoneNumber': '',
          'displayName': 'Test User',
          'role': role,
        }),
      });
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: BrandBottomNavigation(
                selectedIndex: 0,
                desktopRail: true,
                onSelected: (_) {},
              ),
            ),
          ),
          GoRoute(
            path: '/admin',
            builder: (context, state) => const Text('Admin destination'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(role),
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpWithRole('student');
    expect(find.text('Admin Panel'), findsNothing);

    await pumpWithRole('admin');
    expect(find.text('Admin Panel'), findsOneWidget);
    await tester.tap(find.text('Admin Panel'));
    await tester.pumpAndSettle();
    expect(find.text('Admin destination'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Knowledge Booster omits results and lays out 12 shortcuts',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: KnowledgeBooster()),
      ),
    );

    const labels = [
      'Vocabulary',
      'English Booster',
      'Translation',
      'Maps',
      'কারেন্ট অ্যাফেয়ার্স',
      'ব্যাকরণ',
      'IQ Test',
      'IELTS',
      'বেসিক ম্যাথ',
      'চাকরির বিজ্ঞপ্তি',
      'পরীক্ষার রুটিন',
      'রিয়েল ভাইভা',
    ];
    expect(find.text('ফলাফল'), findsNothing);
    final positions = [
      for (final label in labels) tester.getTopLeft(find.text(label)),
    ];

    for (var index = 1; index < 4; index++) {
      expect(positions[index].dy, closeTo(positions[0].dy, 8));
    }
    for (var index = 4; index < 8; index++) {
      expect(positions[index].dy, greaterThan(positions[0].dy - 8));
    }
    for (var index = 8; index < labels.length; index++) {
      expect(positions[index].dy, greaterThan(positions[4].dy - 8));
    }

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: Size(1200, 900)),
          child: Scaffold(body: KnowledgeBooster()),
        ),
      ),
    );
    final desktopPositions = [
      for (final label in labels) tester.getTopLeft(find.text(label)),
    ];
    for (var index = 1; index < 6; index++) {
      expect(desktopPositions[index].dy, closeTo(desktopPositions[0].dy, 8));
    }
    for (var index = 6; index < labels.length; index++) {
      expect(
          desktopPositions[index].dy, greaterThan(desktopPositions[0].dy - 8));
    }
    expect(
      tester.getRect(find.byType(GridView)).center.dx,
      closeTo(600, 1),
    );
    expect(tester.takeException(), isNull);
  });
}

VivaInterview _sampleViva({
  required String id,
  String title = 'নমুনা ভাইভা',
  String category = 'bcs',
  String? subcategory,
}) =>
    VivaInterview(
      id: id,
      title: title,
      category: category,
      subcategory: subcategory,
      summary: 'অনুশীলনের নমুনা',
      publishedAt: DateTime(2026, 10, 31),
      turnCount: 1,
      turns: const [
        VivaTurn(
          interviewer: 'ইন্টারভিউয়ার ১',
          question: 'আপনার পরিচয় দিন।',
          answer: 'আমি একজন পরীক্ষার্থী।',
        ),
      ],
    );

class _FakeVivaService extends VivaService {
  _FakeVivaService(this.items) : super(ApiClient(baseUrl: 'http://localhost'));

  final List<VivaInterview> items;

  @override
  Future<List<VivaInterview>> list({
    String? category,
    String? subcategory,
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async =>
      items;

  @override
  Future<VivaInterview> get(String id) async =>
      items.firstWhere((item) => item.id == id);
}

LearningContent _sampleLearningContent({
  required String id,
  required String kind,
  required String topic,
  required String title,
  String subtopic = '',
  String summary = 'Demo summary',
  String content = 'Demo content and explanation.',
  Map<String, dynamic> metadata = const <String, dynamic>{},
  String? imageUrl,
  List<String> imageUrls = const <String>[],
  DateTime? publishedAt,
}) =>
    LearningContent(
      id: id,
      kind: kind,
      topic: topic,
      subtopic: subtopic,
      title: title,
      summary: summary,
      content: content,
      publishedAt: publishedAt ?? DateTime(2026, 10, 31),
      metadata: metadata,
      imageUrl: imageUrl,
      imageUrls: imageUrls,
    );

const _videoTopicTree = <TopicNode>[
  TopicNode(
    id: 'ssc',
    name: 'SSC',
    children: [
      TopicNode(
        id: 'class-1-8',
        name: 'Class 1-8 Video',
        questionType: 'video',
      ),
    ],
  ),
];

class _FakeTopicService extends TopicService {
  _FakeTopicService(this.topics)
      : super(ApiClient(baseUrl: 'http://localhost'));

  final List<TopicNode> topics;

  @override
  Future<List<TopicNode>> getTree() async => topics;
}

class _FakeQuestionService extends QuestionService {
  _FakeQuestionService() : super(ApiClient(baseUrl: 'http://localhost'));

  @override
  Future<List<Question>> list({
    String? topicId,
    String? search,
    String? previousYear,
    String? examType,
    String? questionSet,
  }) async =>
      const [];
}

class _FakeWrittenQuestionService extends WrittenQuestionService {
  _FakeWrittenQuestionService() : super(ApiClient(baseUrl: 'http://localhost'));

  @override
  Future<List<WrittenQuestion>> list({
    String? topicId,
    String? setId,
    bool includeChildren = false,
  }) async =>
      const [];
}

class _FakeTopicVideoService extends TopicVideoService {
  _FakeTopicVideoService([List<TopicVideo> initialVideos = const []])
      : videos = List<TopicVideo>.of(initialVideos),
        super(ApiClient(baseUrl: 'http://localhost'));

  final List<TopicVideo> videos;

  @override
  Future<List<TopicVideo>> list({String? topicId, bool admin = false}) async =>
      videos
          .where((video) => topicId == null || video.topicId == topicId)
          .toList();

  @override
  Future<TopicVideo> save({
    required String topicId,
    required String title,
    required String videoUrl,
    String? id,
  }) async {
    final video = TopicVideo(
      id: id ?? 'video-${videos.length + 1}',
      topicId: topicId,
      topicName: 'Class 1-8 Video',
      title: title,
      videoUrl: videoUrl,
    );
    videos.removeWhere((item) => item.id == video.id);
    videos.add(video);
    return video;
  }

  @override
  Future<void> remove(String id) async =>
      videos.removeWhere((video) => video.id == id);
}

class _FakeLearningContentService extends LearningContentService {
  _FakeLearningContentService(this.items, {List<String> topicNames = const []})
      : topics = List<String>.of(topicNames),
        super(ApiClient(baseUrl: 'http://localhost'));

  final List<LearningContent> items;
  final List<String> topics;
  List<Map<String, dynamic>> lastBulkItems = [];
  String? lastBulkKind;
  String? lastBulkTopic;

  @override
  Future<List<LearningContent>> listAdmin({String? kind}) async =>
      items.where((item) => kind == null || item.kind == kind).toList();

  @override
  Future<List<String>> listTopics({required String kind}) async => topics;

  @override
  Future<String> createTopic({
    required String kind,
    required String name,
  }) async {
    if (!topics.contains(name)) topics.add(name);
    return name;
  }

  @override
  Future<List<LearningContent>> bulkSave({
    required String kind,
    required String topic,
    required List<Map<String, dynamic>> items,
    List<String> fileNames = const [],
    List<Uint8List> imageFiles = const [],
  }) async {
    lastBulkKind = kind;
    lastBulkTopic = topic;
    lastBulkItems = items;
    return const [];
  }

  @override
  Future<List<LearningContent>> list({
    required String kind,
    String? topic,
    String? subtopic,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? search,
  }) async =>
      items.where((item) {
        final matchesKind = item.kind == kind;
        final matchesTopic = topic == null || item.topic == topic;
        final matchesSubtopic = subtopic == null || item.subtopic == subtopic;
        final date = DateUtils.dateOnly(item.publishedAt);
        final matchesFrom =
            dateFrom == null || !date.isBefore(DateUtils.dateOnly(dateFrom));
        final matchesTo =
            dateTo == null || !date.isAfter(DateUtils.dateOnly(dateTo));
        final query = search?.trim().toLowerCase() ?? '';
        final matchesSearch = query.isEmpty ||
            item.title.toLowerCase().contains(query) ||
            item.summary.toLowerCase().contains(query) ||
            item.content.toLowerCase().contains(query);
        return matchesKind &&
            matchesTopic &&
            matchesSubtopic &&
            matchesFrom &&
            matchesTo &&
            matchesSearch;
      }).toList();
}
