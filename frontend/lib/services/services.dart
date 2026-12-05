import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import 'mock_data.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    this.route = '',
    this.targetCategory,
    this.buttonLabel,
    this.buttonUrl,
  });

  final String id;
  final String title;
  final String message;
  final String category;
  final String route;
  final String? targetCategory;
  final String? buttonLabel;
  final String? buttonUrl;

  String get displayCategory =>
      category == 'বিদ্বান AI' ? 'Bidwaan AI' : category;

  IconData get icon {
    switch (category) {
      case 'পরীক্ষা':
        return Icons.campaign_outlined;
      case 'Bidwaan AI':
      case 'বিদ্বান AI':
        return Icons.auto_awesome_outlined;
      case 'সাধারণ':
      default:
        return Icons.notifications_active_outlined;
    }
  }

  Color get accent {
    switch (category) {
      case 'পরীক্ষা':
        return const Color(0xFFD9342B);
      case 'Bidwaan AI':
      case 'বিদ্বান AI':
        return const Color(0xFF007F78);
      case 'সাধারণ':
      default:
        return const Color(0xFF2D6CDF);
    }
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: (json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString())
            as String,
        title: (json['title'] ?? 'নোটিফিকেশন') as String,
        message: (json['message'] ?? '') as String,
        category: (json['category'] ?? 'সাধারণ') as String,
        route: (json['route'] ?? '') as String,
        targetCategory: json['targetCategory'] as String?,
        buttonLabel: json['buttonLabel'] as String?,
        buttonUrl: json['buttonUrl'] as String?,
      );

  static List<AppNotification> defaultItems() => const [
        AppNotification(
          id: 'default-exam',
          category: 'পরীক্ষা',
          title: 'নতুন পরীক্ষার আপডেট',
          message: 'আপনার জন্য নতুন exam ও study update এসেছে।',
          route: '/exam-calendar',
        ),
        AppNotification(
          id: 'default-ai',
          category: 'Bidwaan AI',
          title: 'Bidwaan AI এখন প্রস্তুত',
          message: 'যেকোনো প্রশ্ন নিয়ে AI-এর সঙ্গে practice করুন।',
          route: '/biddyan-ai',
        ),
      ];
}

class NotificationService {
  const NotificationService(this.client);

  final ApiClient client;

  Future<List<AppNotification>> list() async {
    final json = await client.get('notifications');
    return (json as List<dynamic>)
        .map((item) => AppNotification.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<AppNotification> create(
      {required String title,
      required String message,
      String? targetCategory,
      String? buttonLabel,
      String? buttonUrl}) async {
    final json = await client.post('notifications', body: {
      'title': title,
      'message': message,
      if (targetCategory != null) 'targetCategory': targetCategory,
      if (buttonLabel != null) 'buttonLabel': buttonLabel,
      if (buttonUrl != null) 'buttonUrl': buttonUrl,
    });
    return AppNotification.fromJson(json as Map<String, dynamic>);
  }

  Future<void> remove(String id) => client.delete('notifications/$id');
}

class AdminUserService {
  const AdminUserService(this.client);

  final ApiClient client;

  Future<List<Map<String, dynamic>>> list({String? role, String? search}) async {
    final json = await client.get('admin/users', query: {
      if (role != null) 'role': role,
      if (search != null && search.isNotEmpty) 'search': search,
    });
    return (json as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final json = await client.post('admin/users', body: body);
    return Map<String, dynamic>.from(json as Map);
  }

  Future<Map<String, dynamic>> update(
      String userId, Map<String, dynamic> body) async {
    final json = await client.put('admin/users/$userId', body: body);
    return Map<String, dynamic>.from(json as Map);
  }

  Future<void> remove(String userId) => client.delete('admin/users/$userId');
}

class QuestionBankService {
  const QuestionBankService(this.client);

  final ApiClient client;

  Future<List<Map<String, dynamic>>> listSets() async {
    final json = await client.get('admin/question-bank-sets');
    return (json as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> renameSet({
    required String type,
    required String setId,
    required String title,
  }) async {
    await client.put('admin/question-bank-sets/$type/$setId', body: {
      'title': title,
    });
  }

  Future<void> deleteSet({required String type, required String setId}) =>
      client.delete('admin/question-bank-sets/$type/$setId');
}

/// Typed API service layer for Bidwaan.
///
/// Every method maps 1:1 to a backend REST route exposed by the Express API
/// (`backend/src/routes/api.ts` + `backend/src/controllers/*`).
class AuthService {
  const AuthService(this.client);

  final ApiClient client;
  static const mockOtp = '123456';

  Future<AuthUser> register({
    required String phoneNumber,
    required String password,
    required String role,
    String? guestId,
  }) async {
    final json = await client.post('auth/register', body: {
      'phoneNumber': phoneNumber,
      'password': password,
      'role': role,
      if (guestId != null) 'guestId': guestId,
    });
    return AuthUser.fromJson(json as Map<String, dynamic>);
  }

  Future<AuthUser> login({
    required String phoneNumber,
    required String password,
    required String role,
  }) async {
    final json = await client.post('auth/login', body: {
      'phoneNumber': phoneNumber,
      'password': password,
      'role': role,
    });
    return AuthUser.fromJson(json as Map<String, dynamic>);
  }

  /// POST /api/v1/auth/otp-request
  Future<void> requestOtp(String phoneNumber) async {
    try {
      await client.post('auth/otp-request', body: {
        'phoneNumber': phoneNumber,
      });
    } on ApiException {
      // Keep the local demo usable when the optional backend is offline.
    }
  }

  /// POST /api/v1/auth/otp-verify
  Future<AuthUser> verifyOtp(String phoneNumber, String otp) async {
    try {
      final json = await client.post('auth/otp-verify', body: {
        'phoneNumber': phoneNumber,
        'otp': otp,
      });
      return AuthUser.fromJson(json as Map<String, dynamic>);
    } on ApiException {
      if (otp != mockOtp) {
        throw ApiException('ডেমো মোডে OTP হিসেবে 123456 ব্যবহার করুন');
      }
      return AuthUser(
        token: 'mock-otp-token',
        userId: 'b1dd1a11-0000-4000-8000-000000000001',
        phoneNumber: phoneNumber,
        displayName: 'Bidwaan User',
      );
    }
  }
}

class ProfileService {
  const ProfileService(this.client);

  final ApiClient client;

  Future<ProfileStats> getStats() async {
    final json = await client.get('profile/stats');
    return ProfileStats.fromJson(json as Map<String, dynamic>);
  }

  Future<List<RecentActivity>> getRecentActivity() async {
    final json = await client.get('profile/recent-activity');
    return (json as List<dynamic>)
        .map((item) => RecentActivity.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<UserProfile> get() async {
    final json = await client.get('profile');
    return UserProfile.fromJson(json as Map<String, dynamic>);
  }

  Future<UserProfile> update({
    String? displayName,
    String? profileImageUrl,
    List<String>? preparationCategories,
    bool? notificationsEnabled,
    String? preferredLanguage,
    String? email,
    String? institutionType,
    String? institutionName,
    String? location,
  }) async {
    final json = await client.put('profile', body: {
      if (displayName != null) 'displayName': displayName,
      if (profileImageUrl != null) 'profileImageUrl': profileImageUrl,
      if (preparationCategories != null)
        'preparationCategories': preparationCategories,
      if (notificationsEnabled != null)
        'notificationsEnabled': notificationsEnabled,
      if (preferredLanguage != null) 'preferredLanguage': preferredLanguage,
      if (email != null) 'email': email,
      if (institutionType != null) 'institutionType': institutionType,
      if (institutionName != null) 'institutionName': institutionName,
      if (location != null) 'location': location,
    });
    return UserProfile.fromJson(json as Map<String, dynamic>);
  }

  Future<void> changePassword(
      String currentPassword, String newPassword) async {
    await client.put('profile/password', body: {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
  }
}

class RoutineService {
  const RoutineService(this.client);

  final ApiClient client;

  Future<List<RoutinePlan>> list() async {
    final json = await client.get('routine');
    return (json as List<dynamic>)
        .map((item) => RoutinePlan.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<RoutinePlan> create({
    required String title,
    required String category,
    required String subject,
    required int minutes,
    required DateTime date,
    required String note,
  }) async {
    final json = await client.post('routine', body: {
      'title': title,
      'category': category,
      'subject': subject,
      'durationMinutes': minutes,
      'scheduledDate': _dateOnly(date),
      'note': note,
    });
    return RoutinePlan.fromJson(json as Map<String, dynamic>);
  }

  Future<RoutinePlan> update(String id, Map<String, dynamic> values) async {
    final json = await client.put('routine/$id', body: values);
    return RoutinePlan.fromJson(json as Map<String, dynamic>);
  }

  Future<void> remove(String id) => client.delete('routine/$id');

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

class TopicService {
  const TopicService(this.client);

  final ApiClient client;

  Future<List<TopicNode>> getTree() async {
    try {
      final json = await client.get('topics/tree');
      return (json as List<dynamic>)
          .map((e) => TopicNode.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return MockData.topicTree;
    }
  }

  Future<List<String>> getCourseCategories() async {
    const categoryOrder = [
      'SSC',
      'HSC',
      'Varsity',
      'Medical',
      'Engineering',
      'Agriculture',
      'BCS',
      'শিক্ষক নিবন্ধন',
      'বার কাউন্সিল',
      'Bank',
      'Class 1-8',
    ];
    final names = <String>[];
    final seen = <String>{};
    for (final root in await getTree()) {
      for (final topic in root.children) {
        if (topic.questionType == 'mcq' || topic.questionType == 'written') {
          final name = topic.name.trim().replaceAll(RegExp(r'\s+'), ' ');
          if (name.isEmpty) continue;
          final key = name.toLowerCase().replaceAll(' ', '');
          final normalizedName = key == 'class1-8' ? 'Class 1-8' : name;
          final normalizedKey = normalizedName.toLowerCase();
          if (seen.add(normalizedKey)) names.add(normalizedName);
        }
      }
    }
    final ordered = [
      for (final category in categoryOrder)
        if (seen.contains(category.toLowerCase())) category,
      for (final category in names)
        if (!categoryOrder.contains(category)) category,
    ];
    return ordered;
  }

  Future<TopicNode> create(Map<String, dynamic> body) async {
    final json = await client.post('topics', body: body);
    return TopicNode.fromJson(json as Map<String, dynamic>);
  }

  Future<void> update(String id, Map<String, dynamic> body) async {
    await client.put('topics/$id', body: body);
  }

  Future<void> reorder({
    required String? parentId,
    required List<String> topicIds,
  }) async {
    await client.put('topics/reorder', body: {
      'parentId': parentId,
      'topicIds': topicIds,
    });
  }

  Future<void> move(String id, String? parentId) async {
    await client.put('topics/$id/move', body: {'parentId': parentId});
  }

  Future<Map<String, dynamic>> copySubtopics({
    required String sourceTopicId,
    required String? targetParentId,
    required List<String> childIds,
    required bool copyQuestions,
  }) async {
    final json =
        await client.post('topics/$sourceTopicId/copy-subtopics', body: {
      'targetParentId': targetParentId,
      'childIds': childIds,
      'copyQuestions': copyQuestions,
    });
    return Map<String, dynamic>.from(json as Map);
  }

  Future<Map<String, dynamic>> copyTopic({
    required String sourceTopicId,
    required String? targetParentId,
    required bool copyContent,
  }) async {
    final json = await client.post('topics/$sourceTopicId/copy', body: {
      'targetParentId': targetParentId,
      'copyContent': copyContent,
    });
    return Map<String, dynamic>.from(json as Map);
  }

  Future<void> delete(String id) async {
    await client.delete('topics/$id');
  }
}

class TopicVideoService {
  const TopicVideoService(this.client);

  final ApiClient client;

  Future<List<TopicVideo>> list({String? topicId, bool admin = false}) async {
    final json = await client.get(
      admin ? 'admin/topic-videos' : 'topic-videos',
      query: {if (topicId != null) 'topicId': topicId},
    );
    return (json as List<dynamic>)
        .map((item) =>
            TopicVideo.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<TopicVideo> save({
    required String topicId,
    required String title,
    required String videoUrl,
    String? id,
  }) async {
    final json = id == null
        ? await client.post('admin/topic-videos', body: {
            'topicId': topicId,
            'title': title,
            'videoUrl': videoUrl,
          })
        : await client.put('admin/topic-videos/$id', body: {
            'topicId': topicId,
            'title': title,
            'videoUrl': videoUrl,
          });
    return TopicVideo.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<void> remove(String id) => client.delete('admin/topic-videos/$id');
}

class QuestionService {
  const QuestionService(this.client);

  final ApiClient client;

  Future<List<Question>> list({
    String? topicId,
    String? search,
    String? previousYear,
    String? examType,
    String? questionSet,
  }) async {
    try {
      final json = await client.get(
        'questions',
        query: {
          if (topicId != null) 'topicId': topicId,
          if (search != null) 'search': search,
          if (previousYear != null) 'previousYear': previousYear,
          if (examType != null) 'examType': examType,
          if (questionSet != null) 'questionSet': questionSet,
        },
      );
      return (json as List<dynamic>)
          .map((e) => Question.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return MockData.questions.where((question) {
        final matchesTopic = topicId == null || question.topicId == topicId;
        final matchesSearch = search == null ||
            question.questionText.toLowerCase().contains(search.toLowerCase());
        final matchesYear = previousYear == null ||
            question.previousYears.contains(previousYear);
        final matchesExamType =
            examType == null || question.examType == examType;
        final matchesSet =
            questionSet == null || question.questionSet == questionSet;
        return matchesTopic &&
            matchesSearch &&
            matchesYear &&
            matchesExamType &&
            matchesSet;
      }).toList();
    }
  }

  Future<Question> create(Map<String, dynamic> body) async {
    final json = await client.post('questions', body: body);
    return Question.fromJson(json as Map<String, dynamic>);
  }

  Future<int> bulkCreate({
    required String topicId,
    required List<Map<String, dynamic>> questions,
    Map<String, dynamic> defaults = const {},
  }) async {
    final inserted = await bulkCreateWithQuestions(
      topicId: topicId,
      questions: questions,
      defaults: defaults,
    );
    return inserted.length;
  }

  Future<List<Question>> bulkCreateWithQuestions({
    required String topicId,
    required List<Map<String, dynamic>> questions,
    Map<String, dynamic> defaults = const {},
  }) async {
    final json = await client.post('questions/bulk', body: {
      'topic_id': topicId,
      'questions': questions,
      'defaults': defaults,
    }) as Map<String, dynamic>;
    return (json['questions'] as List<dynamic>? ?? const [])
        .map((item) => Question.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Question> update(String id, Map<String, dynamic> body) async {
    final json = await client.put('questions/$id', body: body);
    return Question.fromJson(json as Map<String, dynamic>);
  }

  Future<void> delete(String id) async {
    await client.delete('questions/$id');
  }
}

class WrittenQuestionService {
  const WrittenQuestionService(this.client);

  final ApiClient client;

  Future<List<WrittenQuestion>> list({
    String? topicId,
    String? setId,
    bool includeChildren = false,
  }) async {
    final json = await client.get('written-questions', query: {
      if (topicId != null) 'topicId': topicId,
      if (setId != null) 'setId': setId,
      if (includeChildren) 'includeChildren': 'true',
    });
    return (json as List<dynamic>)
        .map((item) =>
            WrittenQuestion.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<WrittenQuestion> create(Map<String, dynamic> body) async {
    final json = await client.post('written-questions', body: body);
    return WrittenQuestion.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<Map<String, dynamic>> createSet({
    required String topicId,
    required String format,
    required List<Map<String, dynamic>> questions,
    String title = '',
    String stimulus = '',
    String? examType,
    String? questionSet,
    List<String> previousYears = const [],
    String difficultyLevel = 'medium',
    String source = 'admin',
  }) async {
    final json = await client.post('written-question-sets', body: {
      'topic_id': topicId,
      'format': format,
      'title': title,
      'stimulus': stimulus,
      'exam_type': examType,
      'question_set': questionSet,
      'previous_years': previousYears,
      'difficulty_level': difficultyLevel,
      'source': source,
      'questions': questions,
    });
    return Map<String, dynamic>.from(json as Map);
  }

  Future<Map<String, dynamic>> submit({
    required String topicId,
    String? userId,
    required List<Map<String, String>> answers,
  }) async {
    final json = await client.post('written-exams/$topicId/submit', body: {
      if (userId != null) 'userId': userId,
      'answers': answers,
    });
    return Map<String, dynamic>.from(json as Map);
  }

  Future<List<Map<String, dynamic>>> myAnswers(String examId) async {
    final json = await client.get('written-exams/my-answers', query: {
      'examId': examId,
    });
    return (json as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Map<String, dynamic>> uploadAnswer({
    required String batchId,
    required String examId,
    required String questionId,
    required String fileName,
    required Uint8List imageBytes,
  }) async {
    final json = await client.postMultipart(
      'exam-batches/$batchId/exams/$examId/questions/$questionId/answers',
      fields: const {},
      fileField: 'answer',
      fileName: fileName,
      fileBytes: imageBytes,
    );
    return Map<String, dynamic>.from(json as Map);
  }

  Future<List<Map<String, dynamic>>> adminAnswers({
    String? batchId,
    String? examId,
    String status = 'pending',
  }) async {
    final json = await client.get('admin/written-exam-answers', query: {
      if (batchId != null) 'batchId': batchId,
      if (examId != null) 'examId': examId,
      'status': status,
    });
    return (json as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> reviewAnswer({
    required String submissionId,
    required List<Map<String, dynamic>> strokes,
    required double marksAwarded,
    required String feedback,
  }) async {
    await client.put('admin/written-exam-answers/$submissionId', body: {
      'strokes': strokes,
      'marksAwarded': marksAwarded,
      'feedback': feedback,
    });
  }
}

class ExamService {
  const ExamService(this.client);

  final ApiClient client;

  Future<List<Map<String, dynamic>>> adminResults({String? examId}) async {
    final json = await client.get('admin/exam-results', query: {
      if (examId != null) 'examId': examId,
    });
    return (json as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> updateAdminResult({
    required String attemptId,
    required double score,
    required int correctCount,
    required int wrongCount,
  }) async {
    await client.put('admin/exam-results/$attemptId', body: {
      'score': score,
      'correctCount': correctCount,
      'wrongCount': wrongCount,
    });
  }

  Future<List<Map<String, dynamic>>> adminList() async {
    final json = await client.get('admin/exams');
    return (json as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> updateAdminExam({
    required String examId,
    required Map<String, dynamic> body,
  }) async {
    await client.put('admin/exams/$examId', body: body);
  }

  Future<void> deleteAdminExam(String examId) =>
      client.delete('admin/exams/$examId');

  Future<Exam> create(Map<String, dynamic> body) async {
    final json = await client.post('exams', body: body);
    return Exam.fromJson(json as Map<String, dynamic>);
  }

  Future<Exam> createFromQuestionSet({
    required String title,
    required List<String> questionIds,
    String? topicId,
    double totalMarks = 0,
    double passMark = 0,
    double negativeMarking = 0.25,
    int duration = 60,
  }) async {
    final json = await client.post('exams/from-question-set', body: {
      'title': title,
      'topicId': topicId,
      'totalMarks': totalMarks > 0 ? totalMarks : questionIds.length,
      'passMark': passMark > 0
          ? passMark
          : (totalMarks > 0 ? totalMarks : questionIds.length) * 0.4,
      'negativeMarking': negativeMarking,
      'duration': duration,
      'isLive': false,
      'questionIds': questionIds,
    });
    return Exam.fromJson(json as Map<String, dynamic>);
  }

  Future<List<Exam>> list({bool useMockDataOnError = true}) async {
    try {
      final json = await client.get('exams');
      return (json as List<dynamic>)
          .map((e) => Exam.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      if (!useMockDataOnError) rethrow;
      return MockData.exams;
    }
  }

  Future<List<Map<String, dynamic>>> batchList() async {
    final json = await client.get('exam-batches');
    return (json as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> myBatches() async {
    final json = await client.get('exam-batches/mine');
    return (json as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Map<String, dynamic>> batchDetails(String batchId) async {
    final json = await client.get('exam-batches/$batchId');
    return Map<String, dynamic>.from(json as Map);
  }

  Future<void> enrollInBatch(String batchId) async {
    await client.post('exam-batches/$batchId/enroll');
  }

  Future<Map<String, dynamic>> submitBatchPayment({
    required String batchId,
    required String provider,
    required String paidFromNumber,
    required String transactionId,
  }) async {
    final json = await client.post('exam-batches/$batchId/payments', body: {
      'provider': provider,
      'paidFromNumber': paidFromNumber,
      'transactionId': transactionId,
    });
    return Map<String, dynamic>.from(json as Map);
  }

  Future<List<Map<String, dynamic>>> adminBatchPayments() async {
    final json = await client.get('admin/exam-batch-payments');
    return (json as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Map<String, dynamic>> updateBatchPayment({
    required String paymentId,
    String? provider,
    String? paidFromNumber,
    String? transactionId,
    String? status,
    String? reviewNote,
  }) async {
    final json =
        await client.put('admin/exam-batch-payments/$paymentId', body: {
      if (provider != null) 'provider': provider,
      if (paidFromNumber != null) 'paidFromNumber': paidFromNumber,
      if (transactionId != null) 'transactionId': transactionId,
      if (status != null) 'status': status,
      if (reviewNote != null) 'reviewNote': reviewNote,
    });
    return Map<String, dynamic>.from(json as Map);
  }

  Future<void> createBatch({
    required String name,
    required String examType,
    required String batchQuestionType,
    required String shortDescription,
    required String description,
    required double price,
    required double? originalPrice,
    required int? examCountOverride,
    required int? enrolledCountOverride,
    required List<String> demoExamIds,
    String? imageUrl,
    required List<Map<String, String>> exams,
  }) async {
    await client.post('exam-batches', body: {
      'name': name,
      'examType': examType,
      'batchQuestionType': batchQuestionType,
      'shortDescription': shortDescription,
      'description': description,
      'price': price,
      'originalPrice': originalPrice,
      'examCountOverride': examCountOverride,
      'enrolledCountOverride': enrolledCountOverride,
      'demoExamIds': demoExamIds,
      'imageUrl': imageUrl,
      'exams': exams,
    });
  }

  Future<void> updateBatch({
    required String batchId,
    required String name,
    required String examType,
    required String batchQuestionType,
    required String shortDescription,
    required String description,
    required double price,
    required double? originalPrice,
    required int? examCountOverride,
    required int? enrolledCountOverride,
    required List<String> demoExamIds,
    String? imageUrl,
    required List<Map<String, String>> exams,
  }) async {
    await client.put('exam-batches/$batchId', body: {
      'name': name,
      'examType': examType,
      'batchQuestionType': batchQuestionType,
      'shortDescription': shortDescription,
      'description': description,
      'price': price,
      'originalPrice': originalPrice,
      'examCountOverride': examCountOverride,
      'enrolledCountOverride': enrolledCountOverride,
      'demoExamIds': demoExamIds,
      'imageUrl': imageUrl,
      'exams': exams,
    });
  }

  Future<void> reorderBatches(List<String> batchIds) async {
    await client.put('exam-batches/reorder', body: {'batchIds': batchIds});
  }

  Future<List<Exam>> myCreatedExams() async {
    final json = await client.get('exams/mine');
    return (json as List<dynamic>)
        .map((item) => Exam.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Exam> getById(String id) async {
    try {
      final json = await client.get('exams/$id');
      final payload = json as Map<String, dynamic>;
      final exam = payload['exam'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(payload['exam'] as Map<String, dynamic>)
          : Map<String, dynamic>.from(payload);
      exam['questions'] = payload['questions'] ?? const [];
      return Exam.fromJson(exam);
    } catch (error) {
      throw ApiException('Exam লোড করা যায়নি: $error');
    }
  }

  Future<Exam> generateDynamic({
    required String topicId,
    int questionCount = 10,
    int? durationMinutes,
    String title = 'Instant Practice Exam',
  }) async {
    final json = await client.post('exams/generate-dynamic', body: {
      'topicId': topicId,
      'questionCount': questionCount,
      if (durationMinutes != null) 'durationMinutes': durationMinutes,
      'title': title,
    });
    final payload = json as Map<String, dynamic>;
    final exam = payload['exam'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(payload['exam'] as Map<String, dynamic>)
        : Map<String, dynamic>.from(payload);
    exam['questions'] = payload['questions'] ?? const [];
    return Exam.fromJson(exam);
  }

  Future<Exam> generateDynamicMulti({
    required List<Map<String, dynamic>> topicQuestions,
    required double perQuestionMark,
    required double? passMark,
    required double negativeMarking,
    required int durationMinutes,
    required String title,
  }) async {
    final json = await client.post('exams/generate-dynamic', body: {
      'topicQuestions': topicQuestions,
      'perQuestionMark': perQuestionMark,
      'passMark': passMark,
      'negativeMarking': negativeMarking,
      'durationMinutes': durationMinutes,
      'title': title,
    });
    final payload = json as Map<String, dynamic>;
    final exam = Map<String, dynamic>.from(payload['exam'] as Map);
    exam['questions'] = payload['questions'] ?? const [];
    return Exam.fromJson(exam);
  }

  Future<List<Map<String, dynamic>>> participants(String examId) async {
    final json = await client.get('exams/$examId/participants');
    return (json as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<AttemptResult> submit({
    required String examId,
    required String userId,
    required List<AnswerSubmission> answers,
    double negativeMarking = 0.25,
  }) async {
    try {
      final json = await client.post('exams/$examId/submit', body: {
        'userId': userId,
        'answers': answers.map((a) => a.toJson()).toList(),
      });
      return AttemptResult.fromJson(json as Map<String, dynamic>);
    } catch (_) {
      if (examId != 'mock-exam-id' && !examId.startsWith('mock-')) rethrow;
      int correct = 0;
      int wrong = 0;
      final breakdown = <AnswerBreakdown>[];
      for (final answer in answers) {
        final question = MockData.questions.firstWhere(
            (q) => q.id == answer.questionId,
            orElse: () => MockData.questions.first);
        final isCorrect = question.correctOption == answer.selectedOption;
        if (isCorrect) {
          correct++;
        } else {
          wrong++;
        }
        breakdown.add(
          AnswerBreakdown(
            questionId: answer.questionId,
            selectedOption: answer.selectedOption,
            isCorrect: isCorrect,
            explanation: question.explanation ?? '',
          ),
        );
      }
      final score = (correct * 1.0) - (wrong * negativeMarking);
      return AttemptResult(
        attemptId: 'mock-${DateTime.now().millisecondsSinceEpoch}',
        score: score,
        correctCount: correct,
        wrongCount: wrong,
        rank: 1,
        totalExaminees: 42,
        breakdown: breakdown,
      );
    }
  }

  Future<(int, List<LeaderboardEntry>)> leaderboard(String examId) async {
    try {
      final json = await client.get('exams/$examId/leaderboard');
      final map = json as Map<String, dynamic>;
      final totalExaminees = map['totalExaminees'] as int? ?? 0;
      final rows = (map['leaderboard'] as List<dynamic>? ?? const [])
          .map((e) => LeaderboardEntry.fromJson(e as Map<String, dynamic>))
          .toList();
      return (totalExaminees, rows);
    } catch (_) {
      return (42, MockData.leaderboard);
    }
  }
}

class BookService {
  const BookService(this.client);

  final ApiClient client;

  Future<List<BookSummary>> listPublished() async {
    final json = await client.get('books');
    return (json as List<dynamic>)
        .map((item) => BookSummary.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<BookDocument> getPublished(String id) async {
    final json = await client.get('books/$id');
    return BookDocument.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<List<BookSummary>> listAdmin() async {
    final json = await client.get('admin/books');
    return (json as List<dynamic>)
        .map((item) => BookSummary.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<BookDocument> getAdmin(String id) async {
    final json = await client.get('admin/books/$id');
    return BookDocument.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<BookDocument> create(BookDocument document) async {
    final json = await client.post('admin/books', body: document.toJson());
    return BookDocument.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<BookDocument> update(BookDocument document) async {
    final id = document.id;
    if (id == null) throw ArgumentError('Book id is required for update');
    final json = await client.put('admin/books/$id', body: document.toJson());
    return BookDocument.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<void> remove(String id) => client.delete('admin/books/$id');
}

class PublicationService {
  const PublicationService(this.client);

  final ApiClient client;

  Future<List<PublicationItem>> list() async {
    final json = await client.get('publications');
    return (json as List<dynamic>)
        .map((item) => PublicationItem.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<PublicationItem> get(String id) async {
    final json = await client.get('publications/$id');
    return PublicationItem.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<PublicationItem> create({
    required String type,
    required String title,
    required String summary,
    required String content,
    required String websiteUrl,
    required String applyUrl,
    required DateTime publishedAt,
    String? pdfName,
    Uint8List? pdfBytes,
    String? featureImageName,
    Uint8List? featureImageBytes,
    required List<String> imageNames,
    required List<Uint8List> imageBytes,
  }) async {
    final fileNames = <String>[
      if (pdfName != null && pdfBytes != null) pdfName,
      if (featureImageName != null && featureImageBytes != null)
        featureImageName,
      ...imageNames,
    ];
    final files = <Uint8List>[
      if (pdfName != null && pdfBytes != null) pdfBytes,
      if (featureImageName != null && featureImageBytes != null)
        featureImageBytes,
      ...imageBytes,
    ];
    final fields = <String>[
      if (pdfName != null && pdfBytes != null) 'pdf',
      if (featureImageName != null && featureImageBytes != null)
        'featureImage',
      ...List.filled(imageBytes.length, 'images'),
    ];
    final json = await client.postMultipartFiles(
      'publications',
      fields: {
        'type': type,
        'title': title,
        'summary': summary,
        'content': content,
        'websiteUrl': websiteUrl,
        'applyUrl': applyUrl,
        'publishedAt': publishedAt.toIso8601String(),
      },
      fileField: 'images',
      fileNames: fileNames,
      fileBytes: files,
      fileFields: fields,
    );
    return PublicationItem.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<void> remove(String id) => client.delete('publications/$id');
}

class VivaService {
  const VivaService(this.client);

  final ApiClient client;

  Future<List<VivaInterview>> list({
    String? category,
    String? subcategory,
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final json = await client.get('vivas', query: {
      if (category != null) 'category': category,
      if (subcategory != null) 'subcategory': subcategory,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (dateFrom != null) 'dateFrom': _dateOnly(dateFrom),
      if (dateTo != null) 'dateTo': _dateOnly(dateTo),
    });
    return (json as List<dynamic>)
        .map((item) => VivaInterview.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<VivaInterview> get(String id) async {
    final json = await client.get('vivas/$id');
    return VivaInterview.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<List<VivaInterview>> listAdmin() async {
    final json = await client.get('admin/vivas');
    return (json as List<dynamic>)
        .map((item) => VivaInterview.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<VivaInterview> getAdmin(String id) async {
    final json = await client.get('admin/vivas/$id');
    return VivaInterview.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<VivaInterview> create(Map<String, dynamic> body) async {
    final json = await client.post('admin/vivas', body: body);
    return VivaInterview.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<VivaInterview> update(String id, Map<String, dynamic> body) async {
    final json = await client.put('admin/vivas/$id', body: body);
    return VivaInterview.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<void> remove(String id) => client.delete('admin/vivas/$id');

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class MapQuestionService {
  const MapQuestionService(this.client);

  final ApiClient client;

  Future<List<MapQuestion>> list({
    String? countryCode,
    String? subtopic,
    String? search,
  }) async {
    final json = await client.get('maps', query: {
      if (countryCode != null) 'countryCode': countryCode,
      if (subtopic != null) 'subtopic': subtopic,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    });
    return (json as List<dynamic>)
        .map((item) => MapQuestion.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<List<String>> subtopics(String countryCode) async {
    final json = await client.get('maps/subtopics', query: {
      'countryCode': countryCode,
    });
    return (json as List<dynamic>).map((item) => item.toString()).toList();
  }

  Future<List<MapQuestion>> listAdmin() async {
    final json = await client.get('admin/map-questions');
    return (json as List<dynamic>)
        .map((item) => MapQuestion.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<List<MapQuestion>> saveBatch(Map<String, dynamic> body) async {
    final json = await client.post('admin/map-questions', body: body)
        as Map<String, dynamic>;
    return (json['saved'] as List<dynamic>)
        .map((item) => MapQuestion.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<void> remove(String id) => client.delete('admin/map-questions/$id');
}

class LearningContentService {
  const LearningContentService(this.client);

  final ApiClient client;

  Future<List<LearningContent>> list({
    required String kind,
    String? topic,
    String? subtopic,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? search,
  }) async {
    final json = await client.get('learning-content', query: {
      'kind': kind,
      if (topic != null) 'topic': topic,
      if (subtopic != null) 'subtopic': subtopic,
      if (dateFrom != null) 'dateFrom': _dateOnly(dateFrom),
      if (dateTo != null) 'dateTo': _dateOnly(dateTo),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    });
    return (json as List<dynamic>)
        .map((item) => LearningContent.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<LearningContent> get(String id) async {
    final json = await client.get('learning-content/$id');
    return LearningContent.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<List<LearningContent>> listAdmin({String? kind}) async {
    final json = await client.get('admin/learning-content', query: {
      if (kind != null) 'kind': kind,
    });
    return (json as List<dynamic>)
        .map((item) => LearningContent.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<List<String>> listTopics({required String kind}) async {
    final json = await client.get('admin/learning-content/topics', query: {
      'kind': kind,
    });
    return (json as List<dynamic>).map((item) => item.toString()).toList();
  }

  Future<String> createTopic({
    required String kind,
    required String name,
  }) async {
    final json = await client.post(
      'admin/learning-content/topics',
      body: {'kind': kind, 'name': name},
    ) as Map<String, dynamic>;
    return json['name'] as String;
  }

  Future<List<LearningContent>> bulkSave({
    required String kind,
    required String topic,
    required List<Map<String, dynamic>> items,
    List<String> fileNames = const [],
    List<Uint8List> imageFiles = const [],
  }) async {
    final dynamic json;
    if (imageFiles.isEmpty) {
      json = await client.post(
        'admin/learning-content/bulk',
        body: {'kind': kind, 'topic': topic, 'items': items},
      );
    } else {
      json = await client.postMultipartFiles(
        'admin/learning-content/bulk',
        fields: {
          'kind': kind,
          'topic': topic,
          'items': jsonEncode(items),
        },
        fileField: 'images',
        fileNames: fileNames,
        fileBytes: imageFiles,
      );
    }
    final result = json as Map<String, dynamic>;
    return (result['saved'] as List<dynamic>)
        .map((item) => LearningContent.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<LearningContent> save({
    required Map<String, dynamic> body,
    String? fileName,
    Uint8List? imageBytes,
    List<String> fileNames = const [],
    List<Uint8List> imageFiles = const [],
  }) async {
    final dynamic json;
    final names = fileNames.isNotEmpty
        ? fileNames
        : fileName == null
            ? const <String>[]
            : [fileName];
    final bytes = imageFiles.isNotEmpty
        ? imageFiles
        : imageBytes == null
            ? const <Uint8List>[]
            : [imageBytes];
    if (bytes.isEmpty) {
      json = await client.post('admin/learning-content', body: body);
    } else {
      json = await client.postMultipartFiles(
        'admin/learning-content',
        fields: {
          for (final entry in body.entries)
            if (entry.value != null)
              entry.key: entry.value is Map || entry.value is List
                  ? jsonEncode(entry.value)
                  : entry.value.toString(),
        },
        fileField: fileNames.isNotEmpty ? 'images' : 'image',
        fileNames: names,
        fileBytes: bytes,
      );
    }
    return LearningContent.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<void> remove(String id) => client.delete('admin/learning-content/$id');

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
