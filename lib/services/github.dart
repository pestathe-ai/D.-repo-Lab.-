import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/about.dart';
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

  /// I file preparati ogni giorno, nel ramo "catalogo".
  static Uri dailyUrl(String name) => Uri.https('raw.githubusercontent.com',
      '/pestathe-ai/D.-repo-Lab.-/catalogo/$name');

  static const _timeout = Duration(seconds: 20);
  static const _names = ['README.md', 'readme.md', 'Readme.md', 'README.rst'];
  static const _maxReadme = 200000;

  Future<String> daily(String name) async {
    final http.Response r;
    try {
      r = await _client.get(dailyUrl(name)).timeout(const Duration(seconds: 60));
    } catch (_) {
      throw const GithubException(_offline);
    }
    if (r.statusCode != 200) {
      throw GithubException('Catalogo non disponibile (${r.statusCode}). Riprova più tardi.');
    }
    return utf8.decode(r.bodyBytes);
  }

  Future<List<Repo>> search(String query,
      {int perPage = 60, int page = 1}) async {
    final uri = Uri.https('api.github.com', '/search/repositories',
        {'q': query, 'sort': 'stars', 'order': 'desc', 'per_page': '$perPage', 'page': '$page'});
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

  /// Il README, vuoto se non esiste, null se la rete non risponde.
  Future<String?> readme(String fullName) async {
    for (final n in _names) {
      final t = await _raw(fullName, n);
      if (t == null) return null;
      if (t.isEmpty) continue;
      return t.length > _maxReadme ? t.substring(0, _maxReadme) : t;
    }
    return '';
  }

  /// Un file del progetto: vuoto se non esiste, null se la rete non risponde.
  Future<String?> file(String fullName, String path) => _raw(fullName, path);

  Future<String?> _raw(String fullName, String path) async {
    try {
      final r = await _client
          .get(Uri(
              scheme: 'https',
              host: 'raw.githubusercontent.com',
              pathSegments: [...fullName.split('/'), 'HEAD', ...path.split('/')]))
          .timeout(_timeout);
      if (r.statusCode == 404) return '';
      if (r.statusCode != 200) return null;
      return utf8.decode(r.bodyBytes, allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  static const maxSkills = 15;

  /// Le skill del progetto (al massimo [maxSkills]) e quante sono in tutto.
  /// null se GitHub non risponde.
  Future<({List<Skill> skills, int count})?> skills(String fullName) async {
    try {
      final r = await _client.get(
          Uri.https('api.github.com', '/repos/$fullName/git/trees/HEAD',
              {'recursive': '1'}),
          headers: {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'D-Repo-Lab',
            if (token != null) 'Authorization': 'Bearer $token',
          }).timeout(_timeout);
      if (r.statusCode != 200) return null;
      final tree = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['tree'] as List;
      final paths = skillPaths([for (final t in tree) '${t['path']}']);
      final texts = await Future.wait(
          [for (final p in paths.take(maxSkills)) _raw(fullName, p)]);
      return (
        skills: [
          for (final (i, t) in texts.indexed)
            if (t != null) ?parseSkill(t, i < paths.length ? paths[i] : ''),
        ],
        count: paths.length,
      );
    } catch (_) {
      return null;
    }
  }
}
