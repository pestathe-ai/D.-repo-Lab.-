import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/readme.dart';
import '../core/repo.dart';

class GithubException implements Exception {
  final String message;
  const GithubException(this.message);
  @override
  String toString() => message;
}

/// GitHub chiede di aspettare: [wait] viene dalla sua risposta.
class RateLimited implements Exception {
  final Duration wait;
  const RateLimited(this.wait);
}

const _offline =
    'Non riesco a collegarmi a GitHub. Controlla la connessione e riprova.';

class Github {
  final http.Client _client;
  final String? token; // usato solo da tool/build_catalog.dart
  Github([http.Client? c, this.token]) : _client = c ?? http.Client();

  static final catalogUrl = Uri.https('raw.githubusercontent.com',
      '/pestathe-ai/D.-repo-Lab.-/catalogo/catalogo.json');

  static const _timeout = Duration(seconds: 20);
  static const _names = ['README.md', 'readme.md', 'Readme.md', 'README.rst'];
  static const _maxReadme = 200000;

  Future<String> catalog() async {
    final http.Response r;
    try {
      r = await _client.get(catalogUrl).timeout(const Duration(seconds: 60));
    } catch (_) {
      throw const GithubException(_offline);
    }
    if (r.statusCode != 200) {
      throw GithubException('Catalogo non disponibile (${r.statusCode}). Riprova più tardi.');
    }
    return utf8.decode(r.bodyBytes);
  }

  Future<List<Repo>> search(String query, {int perPage = 60}) async {
    final uri = Uri.https('api.github.com', '/search/repositories',
        {'q': query, 'sort': 'stars', 'order': 'desc', 'per_page': '$perPage'});
    final http.Response r;
    try {
      r = await _client.get(uri, headers: {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'D-Repo-Lab',
        if (token != null) 'Authorization': 'Bearer $token',
      }).timeout(_timeout);
    } catch (_) {
      throw const GithubException(_offline);
    }
    if (r.statusCode == 403 || r.statusCode == 429) {
      throw RateLimited(_wait(r.headers));
    }
    if (r.statusCode != 200) {
      throw GithubException('GitHub ha risposto con un errore (${r.statusCode}). Riprova più tardi.');
    }
    final items = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['items'] as List;
    return [for (final i in items) Repo.fromJson(i as Map<String, dynamic>)];
  }

  static Duration _wait(Map<String, String> h) {
    var s = int.tryParse(h['retry-after'] ?? '');
    final reset = int.tryParse(h['x-ratelimit-reset'] ?? '');
    if (s == null && reset != null) {
      s = reset - DateTime.now().millisecondsSinceEpoch ~/ 1000 + 1;
    }
    return Duration(seconds: (s ?? 60).clamp(2, 90));
  }

  /// Indizi dal README, o null se non si trova o la rete non risponde.
  Future<ReadmeSignals?> readme(String fullName) async {
    for (final n in _names) {
      try {
        final r = await _client
            .get(Uri.https('raw.githubusercontent.com', '/$fullName/HEAD/$n'))
            .timeout(_timeout);
        if (r.statusCode == 404) continue;
        if (r.statusCode != 200) return null;
        final t = utf8.decode(r.bodyBytes, allowMalformed: true);
        return ReadmeSignals.read(
            t.length > _maxReadme ? t.substring(0, _maxReadme) : t);
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}
