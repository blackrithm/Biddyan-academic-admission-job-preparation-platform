import 'package:flutter_test/flutter_test.dart';

import 'package:biddyan/screens/admin_exam_catalog_screen.dart';

void main() {
  test('admin exam filter recognizes Written exam rows', () {
    final writtenExam = {'question_type': ' Written '};
    final mcqExam = {'question_type': 'mcq'};

    expect(matchesAdminExamQuestionType(writtenExam, 'written'), isTrue);
    expect(matchesAdminExamQuestionType(writtenExam, 'mcq'), isFalse);
    expect(matchesAdminExamQuestionType(mcqExam, 'mcq'), isTrue);
    expect(matchesAdminExamQuestionType(mcqExam, 'written'), isFalse);
    expect(matchesAdminExamQuestionType(writtenExam, 'all'), isTrue);
  });
}
