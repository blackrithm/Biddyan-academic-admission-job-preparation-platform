import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:biddyan/core/api_client.dart';
import 'package:biddyan/services/services.dart';

void main() {
  test('creates a publication with a feature image and no PDF', () async {
    final apiClient = ApiClient(
      baseUrl: 'https://example.test/api',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/publications');
        expect(request.headers['content-type'], contains('multipart/form-data'));
        final body = utf8.decode(request.bodyBytes);
        expect(body, contains('name="featureImage"'));
        expect(body, contains('filename="cover.png"'));
        expect(body, contains('content-type: image/png'));
        expect(body, isNot(contains('name="pdf"')));
        return http.Response(
          jsonEncode({
            'id': 'publication-1',
            'type': 'job',
            'title': 'Test publication',
            'summary': 'Summary',
            'content': 'Details',
            'image_urls': ['/uploads/cover.png'],
            'pdf_url': null,
            'published_at': '2026-11-12T00:00:00.000Z',
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final item = await PublicationService(apiClient).create(
      type: 'job',
      title: 'Test publication',
      summary: 'Summary',
      content: 'Details',
      websiteUrl: '',
      applyUrl: '',
      publishedAt: DateTime.utc(2026, 11, 12),
      featureImageName: 'cover.png',
      featureImageBytes: Uint8List.fromList([1, 2, 3]),
      imageNames: const [],
      imageBytes: const [],
    );

    expect(item.pdfUrl, isEmpty);
    expect(item.imageUrls, ['/uploads/cover.png']);
  });

  test('sets the correct MIME type for PDF multipart uploads', () async {
    final apiClient = ApiClient(
      baseUrl: 'https://example.test/api',
      client: MockClient((request) async {
        final body = utf8.decode(request.bodyBytes);
        expect(body, contains('name="pdf"'));
        expect(body, contains('content-type: application/pdf'));
        return http.Response('{}', 201);
      }),
    );

    await apiClient.postMultipartFiles(
      'publications',
      fields: const {},
      fileField: 'pdf',
      fileNames: const ['notice.pdf'],
      fileBytes: [Uint8List.fromList([1, 2, 3])],
    );
  });
}