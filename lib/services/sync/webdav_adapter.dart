import 'dart:convert';

import 'package:http/http.dart' as http;

import 'sync_engine.dart';

/// WebDAV-адаптер: Яндекс Диск (https://webdav.yandex.ru),
/// Nextcloud (https://host/remote.php/dav/files/USER) и др.
///
/// Данные лежат одним файлом в облаке пользователя. Учётные данные
/// хранятся только на устройстве пользователя.
class WebDavAdapter implements SyncAdapter {
  final http.Client client;
  final Uri baseUri;
  final String username;
  final String password;

  /// Путь к файлу синка внутри облака, например
  /// '/le-platte-chateur/data.json'.
  final String path;

  WebDavAdapter({
    required this.client,
    required String baseUrl,
    required this.username,
    required this.password,
    this.path = '/le-platte-chateur/data.json',
  }) : baseUri = _normalize(baseUrl);

  static Uri _normalize(String baseUrl) {
    var url = baseUrl.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return Uri.parse(url);
  }

  Uri get fileUri {
    final encoded = path
        .split('/')
        .map((segment) => segment.isEmpty ? '' : Uri.encodeComponent(segment))
        .join('/');
    return Uri.parse('$baseUri$encoded');
  }

  @override
  String get name => 'webdav';

  @override
  String get description => 'WebDAV: $baseUri$path';

  Map<String, String> get _auth => {
        'Authorization':
            'Basic ${base64Encode(utf8.encode('$username:$password'))}',
      };

  @override
  Future<String?> download() async {
    final response = await client.get(fileUri, headers: _auth);
    if (response.statusCode == 200) {
      return utf8.decode(response.bodyBytes);
    }
    if (response.statusCode == 404) {
      return null;
    }
    throw SyncException('GET ${response.statusCode}');
  }

  @override
  Future<void> upload(String content) async {
    // некоторые серверы требуют существования коллекции
    await _ensureCollection();
    final response = await client.put(
      fileUri,
      headers: {..._auth, 'Content-Type': 'application/json; charset=utf-8'},
      body: utf8.encode(content),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw SyncException('PUT ${response.statusCode}');
  }

  Future<void> _ensureCollection() async {
    final segments = path.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.length <= 1) return;
    final dirUri =
        Uri.parse('$baseUri/${segments.sublist(0, segments.length - 1).map(Uri.encodeComponent).join('/')}/');
    final probe = await client.send(http.Request('PROPFIND', dirUri)
      ..headers.addAll({..._auth, 'Depth': '0'}));
    if (probe.statusCode >= 200 && probe.statusCode < 400) {
      return;
    }
    final mkcol = await client.send(http.Request('MKCOL', dirUri)..headers.addAll(_auth));
    final code = mkcol.statusCode;
    if (code >= 200 && code < 400 || code == 405) {
      return; // 405 = уже существует
    }
    throw SyncException('MKCOL $code');
  }
}

/// Ошибка сетевого слоя синхронизации.
class SyncException implements Exception {
  final String message;
  const SyncException(this.message);

  @override
  String toString() => 'SyncException($message)';
}

/// Адаптер без синхронизации (по умолчанию).
class NoSyncAdapter implements SyncAdapter {
  @override
  String get name => 'none';

  @override
  String get description => 'Синхронизация выключена';

  @override
  Future<String?> download() async => null;

  @override
  Future<void> upload(String content) async {}
}
