import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:biddyan/core/api_client.dart';
import 'package:biddyan/services/course_service.dart';

void main() {
  test('saves a course with an uploaded cover image', () async {
    final apiClient = ApiClient(
      baseUrl: 'https://example.test/api',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/admin/courses');
        final body = utf8.decode(request.bodyBytes);
        expect(body, contains('name="course"'));
        expect(body, contains('"title":"Cover course"'));
        expect(body, contains('content-type: image/png'));
        expect(body, contains('filename="cover.png"'));
        return http.Response(
          jsonEncode({
            'id': 'course-1',
            'title': 'Cover course',
            'thumbnailUrl': '/uploads/cover.png',
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final course = await CourseService(apiClient).save(
      {'title': 'Cover course', 'modules': []},
      coverImageName: 'cover.png',
      coverImageBytes: Uint8List.fromList([1, 2, 3]),
    );

    expect(course['thumbnailUrl'], '/uploads/cover.png');
  });
}