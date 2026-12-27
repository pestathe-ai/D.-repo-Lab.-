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

/// Ricerca pubblica di GitHub: senza account e senza chiavi.
class Github {
  final http.Client _client;
  Github([http.Client? c]) : _client = c ?? http.Client();

  static const _timeout = Duration(seconds: 20);
  static const _names = ['README.md', 'readme.md', 'Readme.md', 'README.rst'];
  static const _maxReadme = 200000;

  Future<List<Repo>> search(String query, {int page = 1, int perPage = 40}) async {
    final uri = Uri.https('api.github.com', '/search/repositories', {
      'q': query,
      'sort': 'stars',
      'order': 'desc',
      'per_page': '$perPage',
      'page': '$page',
    });
    final http.Response r;
    try {
      r = await _client.get(uri, headers: {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'D-Repo-Lab',
      }).timeout(_timeout);
    } catch (_) {
      throw const GithubException('Non riesco a collegarmi a GitHub. Controlla la connessione e riprova.');
    }
    if (r.statusCode == 403 || r.statusCode == 429) {
      throw const GithubException(
          'Troppe ricerche ravvicinate: GitHub chiede di aspettare. Riprova tra un minuto.');
    }
    if (r.statusCode != 200) {
      throw GithubException('GitHub ha risposto con un errore (${r.statusCode}). Riprova più tardi.');
    }
    final items = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['items'] as List;
    return [for (final i in items) Repo.fromJson(i as Map<String, dynamic>)];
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
