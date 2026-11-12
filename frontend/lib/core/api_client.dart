import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'constants.dart';

/// Thin wrapper around `package:http` used by every service in the app.
///
/// Automatically prefixes the configured [AppConstants.apiBaseUrl], encodes
/// JSON bodies, attaches the bearer token when present and normalizes errors
/// into [ApiException].
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = (baseUrl ?? AppConstants.apiBaseUrl).replaceFirst(
          RegExp(r'/+$'),
          '',
        );

  final http.Client _client;
  final String _baseUrl;

  String? authToken;
  Future<void> Function()? onSessionExpired;

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    var uri = Uri.parse('$_baseUrl$normalized');
    if (query != null && query.isNotEmpty) {
      uri = uri.replace(queryParameters: query);
    }
    return uri;
  }

  Map<String, String> _headers({bool json = true}) {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
      if (authToken != null) 'Authorization': 'Bearer $authToken',
    };
    return headers;
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? query,
  }) async {
    final res = await _client.get(_uri(path, query), headers: _headers());
    return _decode(res);
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    bool json = true,
  }) async {
    final res = await _client.post(
      _uri(path),
      headers: _headers(json: json),
      body: json ? jsonEncode(body ?? <String, dynamic>{}) : body,
    );
    return _decode(res);
  }

  Future<dynamic> postMultipart(
    String path, {
    required Map<String, String> fields,
    required String fileField,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    return postMultipartFiles(
      path,
      fields: fields,
      fileField: fileField,
      fileNames: [fileName],
      fileBytes: [fileBytes],
    );
  }

  Future<dynamic> postMultipartFiles(
    String path, {
    required Map<String, String> fields,
    required String fileField,
    required List<String> fileNames,
    required List<Uint8List> fileBytes,
    List<String>? fileFields,
  }) async {
    if (fileNames.length != fileBytes.length ||
        (fileFields != null && fileFields.length != fileBytes.length)) {
      throw ArgumentError('Multipart file names, fields, and bytes must match');
    }
    final request = http.MultipartRequest('POST', _uri(path))
      ..headers.addAll({
        'Accept': 'application/json',
        if (authToken != null) 'Authorization': 'Bearer $authToken',
      })
      ..fields.addAll(fields)
      ..files.addAll([
        for (var index = 0; index < fileBytes.length; index++)
          http.MultipartFile.fromBytes(
            fileFields?[index] ?? fileField,
            fileBytes[index],
            filename: fileNames[index],
            contentType: _contentTypeFor(fileNames[index]),
          ),
      ]);
    final streamed = await _client.send(request);
    return _decode(await http.Response.fromStream(streamed));
  }

  Future<dynamic> put(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final res = await _client.put(
      _uri(path),
      headers: _headers(),
      body: jsonEncode(body ?? <String, dynamic>{}),
    );
    return _decode(res);
  }

  Future<dynamic> delete(String path) async {
    final res = await _client.delete(_uri(path), headers: _headers());
    return _decode(res);
  }

  Future<dynamic> _decode(http.Response res) async {
    dynamic body;
    if (res.body.isEmpty) {
      body = <String, dynamic>{};
    } else {
      try {
        body = jsonDecode(res.body);
      } on FormatException {
        final contentType = res.headers['content-type'] ?? '';
        final isHtml = contentType.contains('text/html') ||
            res.body.trimLeft().toLowerCase().startsWith('<!doctype html') ||
            res.body.trimLeft().toLowerCase().startsWith('<html');
        final message = isHtml
            ? 'The API returned an HTML page instead of JSON. Check the API URL and reverse proxy.'
            : 'The API returned an invalid JSON response.';
        throw ApiException(message, statusCode: res.statusCode);
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body;
    }
    final message = body is Map<String, dynamic>
        ? (body['error'] as String?) ?? 'Request failed'
        : 'Request failed';
    if (res.statusCode == 401 &&
        (message == 'Invalid or expired authentication token' ||
            message == 'Invalid authentication token')) {
      await onSessionExpired?.call();
    }
    throw ApiException(message, statusCode: res.statusCode);
  }

  MediaType _contentTypeFor(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return switch (extension) {
      'pdf' => MediaType('application', 'pdf'),
      'jpg' || 'jpeg' => MediaType('image', 'jpeg'),
      'png' => MediaType('image', 'png'),
      _ => MediaType('application', 'octet-stream'),
    };
  }
}

/// Typed exception carrying the HTTP status for richer UI error messages.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
