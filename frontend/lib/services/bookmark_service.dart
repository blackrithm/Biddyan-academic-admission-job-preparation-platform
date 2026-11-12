import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';

class BookmarkService {
  BookmarkService(this.client);

  final ApiClient client;

  static final Map<String, Future<Set<String>>> _cache = {};

  Future<Set<String>> list(String itemType) async {
    final token = client.authToken;
    if (!_isAuthenticated(token)) {
      final preferences = await SharedPreferences.getInstance();
      final ids = _readLocalIds(preferences, itemType);
      final sortedIds = ids.toList()..sort();
      final cacheKey = 'guest:$itemType:${sortedIds.join('|')}';
      return _cache.putIfAbsent(cacheKey, () => Future.value(ids));
    }

    final cacheKey = '${token ?? 'guest'}:$itemType';
    return _cache.putIfAbsent(cacheKey, () async {
      try {
        return await _load(itemType, token, cacheKey);
      } catch (_) {
        _cache.remove(cacheKey);
        rethrow;
      }
    });
  }

  Future<void> set(String itemType, String itemId, bool bookmarked) async {
    final token = client.authToken;
    if (_isAuthenticated(token)) {
      final ids = await list(itemType);
      if (bookmarked) {
        await client.post(
          'bookmarks',
          body: {'itemType': itemType, 'itemId': itemId},
        );
      } else {
        await client.delete('bookmarks/$itemType/$itemId');
      }
      if (bookmarked) {
        ids.add(itemId);
      } else {
        ids.remove(itemId);
      }
      return;
    }

    final preferences = await SharedPreferences.getInstance();
    final keys = _localKeys(itemType);
    final ids = _readLocalIds(preferences, itemType);
    if (bookmarked) {
      ids.add(itemId);
    } else {
      ids.remove(itemId);
    }
    for (final key in keys) {
      await preferences.setStringList(key, ids.toList());
    }
    _cache.removeWhere((key, _) => key.startsWith('guest:$itemType:'));
  }

  Future<Set<String>> _load(
    String itemType,
    String? token,
    String cacheKey,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final legacyIds = _readLocalIds(preferences, itemType);

    if (!_isAuthenticated(token)) return legacyIds;

    final rows = await client.get('bookmarks', query: {'itemType': itemType});
    final ids = (rows as List<dynamic>)
        .map(
            (row) => (row as Map<String, dynamic>)['item_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();

    for (final id in legacyIds.difference(ids)) {
      await client.post(
        'bookmarks',
        body: {'itemType': itemType, 'itemId': id},
      );
    }
    ids.addAll(legacyIds);
    if (legacyIds.isNotEmpty) {
      for (final key in _localKeys(itemType)) {
        await preferences.remove(key);
      }
    }
    _cache[cacheKey] = Future.value(ids);
    return ids;
  }

  bool _isAuthenticated(String? token) => token?.contains('.') ?? false;

  Set<String> _readLocalIds(
    SharedPreferences preferences,
    String itemType,
  ) =>
      {
        for (final key in _localKeys(itemType))
          ...preferences.getStringList(key) ?? const <String>[],
      };

  List<String> _localKeys(String itemType) {
    switch (itemType) {
      case 'question':
        return const ['biddyan.question.bookmarks'];
      case 'learning_content':
        return const [
          'biddyan.grammar.bookmarks',
          'biddyan.english_list.bookmarks',
        ];
      default:
        throw ArgumentError.value(itemType, 'itemType', 'Unsupported type');
    }
  }
}
