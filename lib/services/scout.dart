import 'package:flutter/foundation.dart' hide Category;

import '../core/growth.dart';
import '../core/license.dart';
import '../core/readme.dart';
import '../core/repo.dart';
import '../core/score.dart';
import '../core/search_plan.dart';
import 'github.dart';
import 'store.dart';

typedef Ranked = ({Repo repo, Score score});

class Scout extends ChangeNotifier {
  final Store store;
  final Github github;
  final DateTime Function() clock;

  Scout(this.store, this.github, {this.clock = DateTime.now})
      : _history = store.history,
        _signals = store.signals,
        _results = store.lastResults {
    for (final r in store.favorites) {
      _favorites[r.fullName] = r;
    }
    final id = store.lastCategory;
    category = categories.where((c) => c.id == id).firstOrNull;
  }

  /// README letti per ricerca: i migliori secondo la stima iniziale.
  static const readmesPerSearch = 40;

  final StarHistory _history;
  final Map<String, ReadmeSignals> _signals;
  final Map<String, Repo> _favorites = {};
  List<Repo> _results;

  Category? category;
  String text = '';
  Fame fame = Fame.gemme;
  LicenseKind? license;
  bool hideMobile = false;

  bool searching = false;
  bool canLoadMore = false;
  int readmeDone = 0, readmeTotal = 0;
  String? error;
  int _page = 1;
  int _run = 0;

  bool get readingReadmes => readmeTotal > 0 && readmeDone < readmeTotal;
  bool get hasResults => _results.isNotEmpty;

  Score score(Repo r) => scoreRepo(r,
      readme: _signals[r.fullName],
      weeklyGrowth: _history.weekly(r.fullName),
      now: clock());

  List<Ranked> _rank(Iterable<Repo> l) =>
      [for (final r in l) (repo: r, score: score(r))]..sort((a, b) {
          final d = b.score.total.compareTo(a.score.total);
          return d != 0 ? d : b.repo.stars.compareTo(a.repo.stars);
        });

  List<Ranked> get results => _rank(_results)
      .where((x) => license == null || licenseKind(x.repo.license) == license)
      .where((x) => !hideMobile || !x.score.hasMobileApp)
      .toList();

  List<Ranked> get favorites => _rank(_favorites.values);
  bool isFavorite(Repo r) => _favorites.containsKey(r.fullName);

  Future<void> toggleFavorite(Repo r) async {
    if (_favorites.remove(r.fullName) == null) _favorites[r.fullName] = r;
    notifyListeners();
    await store.saveFavorites(_favorites.values);
  }

  void setLicense(LicenseKind? k) {
    license = k;
    notifyListeners();
  }

  void setHideMobile(bool v) {
    hideMobile = v;
    notifyListeners();
  }

  Future<void> searchCategory(Category c) {
    category = c;
    text = '';
    store.saveLastCategory(c.id);
    return _search();
  }

  Future<void> searchText(String t) {
    if (t.trim().isEmpty) return Future.value();
    category = null;
    text = t.trim();
    store.saveLastCategory('');
    return _search();
  }

  Future<void> setFame(Fame f) {
    fame = f;
    if (category == null && text.isEmpty) {
      notifyListeners();
      return Future.value();
    }
    return _search();
  }

  Future<void> repeat() => _search();
  Future<void> loadMore() => _search(more: true);

  Future<void> _search({bool more = false}) async {
    final queries =
        buildQueries(category: category, text: text, fame: fame, now: clock());
    if (queries.isEmpty) return;
    final run = ++_run; // una ricerca nuova annulla la precedente
    final page = more ? _page + 1 : 1;
    searching = true;
    error = null;
    readmeDone = readmeTotal = 0;
    if (!more) _results = [];
    notifyListeners();

    final found = {for (final r in _results) r.fullName: r};
    var full = false;
    GithubException? failure;
    var answered = 0;
    for (final q in queries) {
      try {
        final l = await github.search(q, page: page);
        if (run != _run) return;
        answered++;
        if (l.length == 40) full = true;
        for (final r in l) {
          found[r.fullName] = r;
        }
      } on GithubException catch (e) {
        if (run != _run) return;
        failure = e;
        break;
      }
    }
    if (answered == 0) {
      searching = false;
      error = failure?.message;
      notifyListeners();
      return;
    }
    _page = page;
    canLoadMore = full;
    _results = found.values.toList();
    error = failure == null ? null : 'Risultati parziali. ${failure.message}';
    final now = clock();
    for (final r in _results) {
      _history.record(r.fullName, r.stars, now);
      if (_favorites.containsKey(r.fullName)) _favorites[r.fullName] = r;
    }
    searching = false;

    final todo = _rank(_results)
        .where((x) => !_signals.containsKey(x.repo.fullName))
        .where((x) => !x.score.notSoftware)
        .take(readmesPerSearch)
        .map((x) => x.repo.fullName)
        .toList();
    readmeTotal = todo.length;
    notifyListeners();
    await store.saveLastResults(_results);
    await store.saveHistory(_history);
    if (_favorites.isNotEmpty) await store.saveFavorites(_favorites.values);

    // La classifica si aggiorna una volta sola alla fine: così le schede
    // non saltano mentre si legge.
    final fresh = <String, ReadmeSignals>{};
    var next = 0;
    Future<void> worker() async {
      while (next < todo.length && run == _run) {
        final n = todo[next++];
        final s = await github.readme(n);
        if (run != _run) return;
        if (s != null) fresh[n] = s;
        readmeDone++;
        notifyListeners();
      }
    }

    await Future.wait([for (var i = 0; i < 6; i++) worker()]);
    _signals.addAll(fresh);
    if (run != _run) return;
    readmeTotal = readmeDone = 0;
    notifyListeners();
    await store.saveSignals(_signals);
  }
}
