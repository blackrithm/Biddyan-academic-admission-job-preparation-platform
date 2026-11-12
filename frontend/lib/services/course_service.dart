import 'dart:convert';
import 'dart:typed_data';

import '../core/api_client.dart';
import '../core/constants.dart';

class CourseService {
  const CourseService(this.client);

  final ApiClient client;

  Future<List<Map<String, dynamic>>> list() async {
    try {
      final json = await client.get('courses');
      final items = _listFromJson(json);
      return items.isNotEmpty ? items : _demoCourses();
    } catch (_) {
      return _demoCourses();
    }
  }

  Future<List<Map<String, dynamic>>> mine() async {
    try {
      final json = await client.get('courses/mine');
      return _listFromJson(json);
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> adminList() => _list('admin/courses');

  Future<List<Map<String, dynamic>>> payments() =>
      _list('admin/course-payments');

  Future<Map<String, dynamic>> get(String courseId) async {
    try {
      final json = await client.get('courses/$courseId');
      return _map(json);
    } catch (_) {
      if (courseId != 'demo-course') rethrow;
      return _demoCourse()..['is_demo'] = true;
    }
  }

  Future<Map<String, dynamic>> adminGet(String courseId) async =>
      _map(await client.get('admin/courses/$courseId'));

  Future<Map<String, dynamic>> save(
    Map<String, dynamic> body, {
    String? courseId,
    String? coverImageName,
    Uint8List? coverImageBytes,
  }) async {
    final path = courseId == null ? 'admin/courses' : 'admin/courses/$courseId';
    final json = coverImageName != null && coverImageBytes != null
        ? await client.postMultipartFiles(
            path,
            fields: {'course': jsonEncode(body)},
            fileField: 'coverImage',
            fileNames: [coverImageName],
            fileBytes: [coverImageBytes],
          )
        : courseId == null
            ? await client.post('admin/courses', body: body)
            : await client.put(path, body: body);
    return _map(json);
  }

  Future<void> remove(String courseId) =>
      client.delete('admin/courses/$courseId');

  Future<void> enroll(String courseId) async {
    await client.post('courses/$courseId/enroll');
  }

  Future<Map<String, dynamic>> submitPayment({
    required String courseId,
    required String provider,
    required String paidFromNumber,
    required String transactionId,
  }) async =>
      _map(await client.post('courses/$courseId/payments', body: {
        'provider': provider,
        'paidFromNumber': paidFromNumber,
        'transactionId': transactionId,
      }));

  Future<void> completeLesson(String lessonId) async {
    await client.post('courses/lessons/$lessonId/complete');
  }

  Future<Map<String, dynamic>> submitQuiz({
    required String moduleId,
    required Map<String, int> answers,
  }) async =>
      _map(await client.post('courses/modules/$moduleId/exam', body: {
        'answers': answers,
      }));

  Future<void> reviewPayment({
    required String paymentId,
    required String status,
    String? reviewNote,
  }) async {
    await client.put('admin/course-payments/$paymentId', body: {
      'status': status,
      if (reviewNote != null) 'reviewNote': reviewNote,
    });
  }

  Future<List<Map<String, dynamic>>> _list(String path) async {
    final json = await client.get(path);
    return _listFromJson(json);
  }

  static List<Map<String, dynamic>> _listFromJson(dynamic value) {
    final items = value is Map<String, dynamic>
        ? value['value'] ??
            value['data'] ??
            value['items'] ??
            value['results'] ??
            []
        : value;

    if (items is! List) {
      return const <Map<String, dynamic>>[];
    }

    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) {
      final candidate = value['value'] ?? value['data'];
      return Map<String, dynamic>.from(candidate is Map ? candidate : value);
    }
    if (value is Map) {
      final candidate = value['value'] ?? value['data'];
      return Map<String, dynamic>.from(candidate is Map ? candidate : value);
    }
    return _demoCourse();
  }

  static List<Map<String, dynamic>> _demoCourses() => [
        _demoCourse('demo-course'),
      ];

  static Map<String, dynamic> _demoCourse([String? id]) => {
        'id': id ?? 'demo-course',
        'is_demo': true,
        'title': 'ডেমো ভিডিও কোর্স',
        'subtitle': 'ভিডিও ক্লাস, পাঠ্যসূচি ও নমুনা পরীক্ষা',
        'description':
            'ভিডিও কোর্সের ক্লাস, নোট ও পরীক্ষার অভিজ্ঞতা দেখার জন্য নমুনা কোর্স।',
        'category': 'সাধারণ জ্ঞান',
        'level': 'সবার জন্য',
        'thumbnail_url': null,
        'price': 0,
        'is_enrolled': false,
        'enrolled_count': 0,
        'module_count': 1,
        'lesson_count': 1,
        'completed_lessons': 0,
        'progress': 0,
        'modules': [
          {
            'id': 'demo-module',
            'title': 'মডিউল ১: ভিডিও পাঠ',
            'description': 'নমুনা ভিডিও ক্লাস ও অনুশীলন',
            'quizTitle': 'ভিডিও পাঠ: নমুনা পরীক্ষা',
            'quiz_pass_mark': 60,
            'questions': [
              {
                'prompt': 'ভিডিও দেখে শেখা যাচাই করার ভালো উপায় কোনটি?',
                'options': [
                  'মূল ধারণাটি নিজের ভাষায় ব্যাখ্যা করা',
                  'ভিডিও না দেখে শুধু শিরোনাম পড়া',
                  'প্রশ্ন না বুঝে উত্তর বেছে নেওয়া',
                  'শুধু ভিডিওর দৈর্ঘ্য মনে রাখা',
                ],
                'answerIndex': 1,
              },
            ],
            'lessons': [
              {
                'id': 'demo-lesson-1',
                'title': 'ডেমো ভিডিও ক্লাস',
                'topic': 'কোর্স পরিচিতি',
                'durationMinutes': 8,
                'videoUrl': 'https://www.youtube.com/watch?v=RhzNWUiPAjY',
                'notes': 'এটি ভিডিও কোর্সের নমুনা ক্লাস।',
                'resources': [],
                'completed': false,
              },
            ],
          }
        ],
        'materials': const [],
      };
}

String? resolveCourseThumbnailUrl(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || uri.hasScheme) return trimmed;
  return Uri.parse(AppConstants.apiBaseUrl).resolve(trimmed).toString();
}
