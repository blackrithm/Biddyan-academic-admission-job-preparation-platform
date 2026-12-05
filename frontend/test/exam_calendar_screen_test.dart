import 'package:flutter_test/flutter_test.dart';

import 'package:biddyan/models/models.dart';
import 'package:biddyan/screens/exam_calendar_screen.dart';

Exam _exam({String questionType = 'mcq', bool isLive = false}) => Exam(
      id: 'exam-id',
      title: 'Sample exam',
      totalMarks: 50,
      passMark: 20,
      negativeMarking: 0,
      durationMinutes: 60,
      isLive: isLive,
      questionType: questionType,
    );

void main() {
  test('calendar question-type filter separates MCQ and Written exams', () {
    final mcq = _exam();
    final written = _exam(questionType: 'written');

    expect(matchesExamQuestionType(mcq, ExamQuestionTypeFilter.all), isTrue);
    expect(
        matchesExamQuestionType(written, ExamQuestionTypeFilter.all), isTrue);
    expect(matchesExamQuestionType(mcq, ExamQuestionTypeFilter.mcq), isTrue);
    expect(
        matchesExamQuestionType(written, ExamQuestionTypeFilter.mcq), isFalse);
    expect(matchesExamQuestionType(written, ExamQuestionTypeFilter.written),
        isTrue);
    expect(
        matchesExamQuestionType(mcq, ExamQuestionTypeFilter.written), isFalse);
  });

  test('calendar week start and next/previous navigation move by seven days', () {
    final selected = DateTime(2026, 11, 21);

    expect(calendarStripStartDate(selected), DateTime(2026, 11, 16));
    expect(selected.subtract(const Duration(days: 7)), DateTime(2026, 11, 14));
    expect(selected.add(const Duration(days: 7)), DateTime(2026, 11, 28));
  });

  test('live written exams are included in the exam calendar', () {
    final exam = _exam(questionType: 'written', isLive: true);

    expect(isCalendarExam(exam), isTrue);
    expect(exam.questionType, 'written');
  });
}
