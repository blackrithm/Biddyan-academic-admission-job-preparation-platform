import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:biddyan/core/api_client.dart';
import 'package:biddyan/services/bookmark_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads bookmarks from the authenticated account', () async {
    const questionId = '00000000-0000-4000-8000-000000000001';
    SharedPreferences.setMockInitialValues({});
    final apiClient = ApiClient(
      baseUrl: 'https://example.test/api',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/bookmarks');
        expect(request.url.queryParameters['itemType'], 'question');
        expect(request.headers['Authorization'], 'Bearer user.token.signature');
        return http.Response(
          jsonEncode([
            {'item_type': 'question', 'item_id': questionId},
          ]),
          200,
        );
      }),
    )..authToken = 'user.token.signature';

    final ids = await BookmarkService(apiClient).list('question');

    expect(ids, contains(questionId));
  });

  test('normalizes trailing API slashes and explains HTML responses', () async {
    final apiClient = ApiClient(
      baseUrl: 'https://example.test/api/',
      client: MockClient((request) async {
        expect(request.url.path, '/api/publications');
        return http.Response(
          '<!DOCTYPE html><html></html>',
          404,
          headers: {'content-type': 'text/html'},
        );
      }),
    );

    await expectLater(
      apiClient.get('publications'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 404)
            .having((error) => error.message, 'message', contains('HTML page')),
      ),
    );
  });

  test('moves legacy learning bookmarks to the account', () async {
    const grammarId = '00000000-0000-4000-8000-000000000002';
    const englishId = '00000000-0000-4000-8000-000000000003';
    const remoteId = '00000000-0000-4000-8000-000000000004';
    SharedPreferences.setMockInitialValues({
      'biddyan.grammar.bookmarks': [grammarId],
      'biddyan.english_list.bookmarks': [englishId],
    });
    final migratedIds = <String>[];
    final apiClient = ApiClient(
      baseUrl: 'https://example.test/api',
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode([
              {'item_type': 'learning_content', 'item_id': remoteId},
            ]),
            200,
          );
        }
        migratedIds.add(
          (jsonDecode(request.body) as Map<String, dynamic>)['itemId']
              as String,
        );
        return http.Response('', 204);
      }),
    )..authToken = 'another.user.signature';

    final ids = await BookmarkService(apiClient).list('learning_content');
    final preferences = await SharedPreferences.getInstance();

    expect(ids, containsAll([grammarId, englishId, remoteId]));
    expect(migratedIds, containsAll([grammarId, englishId]));
    expect(preferences.getStringList('biddyan.grammar.bookmarks'), isNull);
    expect(preferences.getStringList('biddyan.english_list.bookmarks'), isNull);
  });

  test('keeps guest bookmarks on the device', () async {
    SharedPreferences.setMockInitialValues({});
    final apiClient = ApiClient(
      baseUrl: 'https://example.test/api',
      client: MockClient((_) async => throw StateError('Guest made a request')),
    );
    final service = BookmarkService(apiClient);

    const questionId = '00000000-0000-4000-8000-000000000005';
    await service.set('question', questionId, true);
    expect(await service.list('question'), contains(questionId));
    await service.set('question', questionId, false);

    expect(await service.list('question'), isEmpty);
  });

  test('adds and removes bookmarks for the authenticated account', () async {
    const questionId = '00000000-0000-4000-8000-000000000006';
    SharedPreferences.setMockInitialValues({});
    final requests = <http.Request>[];
    final apiClient = ApiClient(
      baseUrl: 'https://example.test/api',
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') return http.Response('[]', 200);
        return http.Response('', 204);
      }),
    )..authToken = 'mutation.user.token';
    final service = BookmarkService(apiClient);

    await service.set('question', questionId, true);
    expect(await service.list('question'), contains(questionId));
    await service.set('question', questionId, false);

    expect(
        requests.map((request) => request.method), ['GET', 'POST', 'DELETE']);
    expect(jsonDecode(requests[1].body), {
      'itemType': 'question',
      'itemId': questionId,
    });
    expect(requests[2].url.path, '/api/bookmarks/question/$questionId');
    expect(await service.list('question'), isEmpty);
  });
}
