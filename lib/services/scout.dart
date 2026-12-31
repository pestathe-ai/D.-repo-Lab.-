import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;

import '../core/about.dart';
import '../core/catalog.dart';
import '../core/license.dart';
import '../core/readme.dart';
import '../core/repo.dart';
import '../core/score.dart';
import '../core/search_plan.dart';
import 'github.dart';
import 'store.dart';
import 'translator.dart';

typedef Ranked = ({Repo repo, Score score});

class Scout extends ChangeNotifier {
  final Store store;
  final Github github;
  final Translator translator;
  final DateTime Function() clock;

  Scout(this.store, this.github, this.translator,
      {this.clock = DateTime.now})
      : _signals = store.signals,
        _abouts = store.abouts {
    for (final r in store.favorites) {
      _favorites[r.fullName] = r;
    }
  }

  static const readmesPerSearch = 40;
  static const catalogMaxAge = Duration(hours: 24);

  // Dati
  Map<String, CatalogEntry> _catalog = {};
  final Map<String, ReadmeSignals> _signals; // letti dal telefono
  final Map<String, About> _abouts; // tradotti dal telefono
  final Map<String, String> _intros = {}; // inizio README, da tradurre
  final Map<String, Repo> _favorites = {};
  final Map<String, List<Repo>> _searches = {}; // ricerche già fatte
  final Map<String, Score> _scores = {};
  List<Repo> _live = [];
  List<Ranked>? _cached;

  // Scelte
  final Set<Category> selected = {};
  String text = '';
  String? english; // la ricerca tradotta, usata su GitHub
  Fame? fame;
  LicenseKind? license;
  bool hideMobile = false;

  // Stato
  DateTime? catalogDate;
  bool loadingCatalog = false;
  String? catalogError;
  bool searching = false;
  int waitSeconds = 0;
  String? error;
  int readmeDone = 0, readmeTotal = 0;
  int _run = 0;
  bool _disposed = false;

  bool get hasCatalog => _catalog.isNotEmpty;
  bool get readingReadmes => readmeTotal > 0 && readmeDone < readmeTotal;
  bool get hasSelection =>
      selected.isNotEmpty ||
      text.isNotEmpty ||
      fame != null ||
      license != null ||
      hideMobile;

  @override
  void dispose() {
    _disposed = true;
    _run++;
    super.dispose();
  }

  void _changed() {
    if (_disposed) return;
    _cached = null;
    notifyListeners();
  }

  // --- Catalogo -----------------------------------------------------------

  /// Mostra subito la copia sul telefono, poi la aggiorna se è vecchia.
  Future<void> start() async {
    final local = await store.readFile('catalogo.json');
    if (local != null) {
      try {
        _use(await compute(Catalog.parse, local));
      } catch (_) {} // copia rovinata: si riscarica
    }
    final d = catalogDate;
    // Un catalogo salvato dalla v0.2 non ha i testi in italiano.
    final old = !_catalog.values.any((e) => e.about != null);
    if (d == null || old || clock().difference(d) > catalogMaxAge) {
      await refresh();
    }
  }

  Future<void> refresh() async {
    if (loadingCatalog) return;
    loadingCatalog = true;
    catalogError = null;
    _changed();
    try {
      final t = await github.daily('catalogo.json');
      final c = await compute(Catalog.parse, t);
      _use(c);
      await store.writeFile('catalogo.json', t);
    } on GithubException catch (e) {
      catalogError = e.message;
    } catch (_) {
      catalogError = 'Il catalogo scaricato non è leggibile. Riprova più tardi.';
    }
    loadingCatalog = false;
    _changed();
  }

  void _use(Catalog c) {
    _catalog = {
      for (final e in c.entries)
        if (!isAdult(e.repo)) e.repo.fullName: e
    };
    catalogDate = c.updated;
    for (final n in _favorites.keys.toList()) {
      final e = _catalog[n];
      if (e != null) _favorites[n] = e.repo;
    }
    _scores.clear();
    _top = null;
    _changed();
  }

  // --- Testi in italiano ----------------------------------------------------

  About? about(Repo r) => _catalog[r.fullName]?.about ?? _abouts[r.fullName];

  /// Tradotto dal telefono e non nel catalogo: Google chiede di dirlo.
  bool phoneTranslated(Repo r) =>
      _catalog[r.fullName]?.about == null &&
      (_abouts[r.fullName]?.short.isNotEmpty ?? false);

  bool translating = false;
  String? translateError;
  final Set<String> _loading = {};
  bool isLoadingAbout(Repo r) => _loading.contains(r.fullName);

  Future<String> _it(String t) async =>
      t.isEmpty ? '' : await translator.toItalian(t);

  /// Le descrizioni dei risultati trovati su GitHub e non nel catalogo.
  Future<void> _translateLive(int run) async {
    final todo = [
      for (final x in _rank(_live))
        if (about(x.repo) == null && x.repo.description.isNotEmpty) x.repo
    ];
    if (todo.isEmpty) return;
    translating = true;
    translateError = null;
    _changed();
    try {
      for (final (i, r) in todo.indexed) {
        final s = await _it(plain(r.description));
        _abouts.putIfAbsent(r.fullName, () => About(short: s));
        if (run != _run) break;
        if (i % 5 == 4) _changed();
      }
    } catch (_) {
      translateError =
          'Non riesco a scaricare il traduttore: alcune descrizioni restano in lingua originale.';
    }
    if (run != _run) return;
    translating = false;
    _changed();
    await store.saveAbouts(_abouts);
  }

  /// Completa la spiegazione quando si apre un progetto fuori catalogo.
  Future<void> loadAbout(Repo r) async {
    final n = r.fullName, now = about(r);
    if (_catalog[n]?.about != null ||
        (now?.long.isNotEmpty ?? false) ||
        !_loading.add(n)) {
      return;
    }
    scheduleMicrotask(_changed);
    try {
      var intro = _intros[n];
      if (intro == null) {
        final md = await github.readme(n);
        if (md != null) intro = _intros[n] = readmeIntro(md);
      }
      final k = isSkillRepo(r) ? await github.skills(n) : null;
      _abouts[n] = About(
        short: now?.short ?? await _it(plain(r.description)),
        long: await _it(intro ?? ''),
        skills: [
          for (final s in k?.skills ?? const <Skill>[])
            Skill(s.name, await _it(s.description))
        ],
        skillCount: k?.count ?? 0,
      );
      await store.saveAbouts(_abouts);
    } catch (_) {
      translateError = 'Traduzione non riuscita: controlla la connessione.';
    }
    _loading.remove(n);
    _changed();
  }

  // --- Classifica ---------------------------------------------------------

  Score score(Repo r) => _scores[r.fullName] ??= scoreRepo(r,
      readme: _catalog[r.fullName]?.signals ?? _signals[r.fullName],
      weeklyGrowth: _catalog[r.fullName]?.growth,
      now: clock());

  List<Ranked> _rank(Iterable<Repo> l) =>
      [for (final r in l) (repo: r, score: score(r))]..sort((a, b) {
          final d = b.score.total.compareTo(a.score.total);
          return d != 0 ? d : b.repo.stars.compareTo(a.repo.stars);
        });

  bool _matches(Repo r, List<List<String>> queries) {
    final a = about(r);
    final t = '${r.fullName} ${r.description} ${r.topics.join(' ')} '
            '${a?.short ?? ''} ${a?.long ?? ''}'
        .toLowerCase();
    return queries.any((words) => words.every(t.contains));
  }

  List<Ranked> get results => _cached ??= _compute();

  List<Ranked> _compute() {
    final Iterable<Repo> base;
    if (text.isNotEmpty) {
      final words = [
        for (final q in {text, english ?? text})
          q.toLowerCase().split(RegExp(r'\s+'))
      ];
      base = {
        for (final e in _catalog.values)
          if (_matches(e.repo, words)) e.repo.fullName: e.repo,
        for (final r in _live) r.fullName: r,
      }.values;
    } else {
      final topics = {for (final c in selected) ...c.topics};
      base = _catalog.values
          .map((e) => e.repo)
          .where((r) => topics.isEmpty || r.topics.any(topics.contains));
    }
    return _rank(base
            .where((r) => fame == null || fame!.has(r.stars))
            .where((r) => license == null || licenseKind(r.license) == license))
        .where((x) => !hideMobile || !x.score.hasMobileApp)
        .toList();
  }

  List<Ranked>? _top;

  /// I migliori cento del catalogo, senza categorie né filtri.
  List<Ranked> get top =>
      _top ??= _rank(_catalog.values.map((e) => e.repo)).take(100).toList();

  // --- Scelte: ogni tocco accende o spegne ----------------------------------

  void toggleCategory(Category c) {
    if (!selected.remove(c)) selected.add(c);
    if (text.isNotEmpty) _stopSearch();
    _changed();
  }

  void toggleFame(Fame f) {
    fame = fame == f ? null : f;
    if (text.isNotEmpty) {
      unawaited(_search());
    } else {
      _changed();
    }
  }

  void toggleLicense(LicenseKind k) {
    license = license == k ? null : k;
    _changed();
  }

  void setHideMobile(bool v) {
    hideMobile = v;
    _changed();
  }

  void clearAll() {
    selected.clear();
    fame = null;
    license = null;
    hideMobile = false;
    _stopSearch();
    _changed();
  }

  // --- Preferiti ------------------------------------------------------------

  List<Ranked> get favorites => _rank(_favorites.values);
  bool isFavorite(Repo r) => _favorites.containsKey(r.fullName);

  Future<void> toggleFavorite(Repo r) async {
    if (_favorites.remove(r.fullName) == null) _favorites[r.fullName] = r;
    _changed();
    await store.saveFavorites(_favorites.values);
  }

  // --- Ricerca libera -------------------------------------------------------

  void _stopSearch() {
    _run++;
    text = '';
    english = null;
    translating = false;
    _live = [];
    searching = false;
    waitSeconds = 0;
    error = null;
    readmeDone = readmeTotal = 0;
  }

  void clearText() {
    _stopSearch();
    _changed();
  }

  Future<void> searchText(String t) async {
    if (t.trim().isEmpty) return clearText();
    selected.clear();
    text = t.trim();
    english = null;
    await _search();
  }

  Future<void> repeat() => _search();

  Future<void> _search() async {
    final run = ++_run; // una ricerca nuova annulla la precedente
    error = translateError = null;
    translating = false;
    waitSeconds = readmeDone = readmeTotal = 0;
    _live = [];
    searching = true;
    _changed(); // i risultati del catalogo si vedono subito
    // GitHub è quasi tutto in inglese: "ricette" si cerca come "recipes".
    if (english == null) {
      try {
        final e = await translator.toEnglish(text);
        if (run != _run) return;
        if (e.trim().isNotEmpty) english = e.trim();
      } catch (_) {
        if (run != _run) return;
      }
    }
    final q = textQuery(english ?? text, fame: fame, now: clock());
    _live = _searches[q ?? ''] ?? [];
    searching = q != null && !_searches.containsKey(q);
    _changed();
    if (!searching) {
      await _translateLive(run);
      return;
    }

    // Se GitHub chiede di aspettare, aspetta e riprova da sola.
    for (var tries = 0;; tries++) {
      try {
        final l = await github.search(q!);
        if (run != _run) return;
        _live = _searches[q] = [
          for (final r in l)
            if (!isAdult(r)) r
        ];
        break;
      } on RateLimited catch (e) {
        if (run != _run) return;
        if (tries == 3) {
          searching = false;
          error = 'GitHub è molto occupato. Intanto vedi i risultati del catalogo.';
          _changed();
          return;
        }
        for (waitSeconds = e.wait.inSeconds; waitSeconds > 0; waitSeconds--) {
          _changed();
          await Future<void>.delayed(const Duration(seconds: 1));
          if (run != _run) return;
        }
      } on GithubException catch (e) {
        if (run != _run) return;
        searching = false;
        error = e.message;
        _changed();
        return;
      }
    }
    searching = false;

    final todo = _rank(_live)
        .where((x) => x.score.partial && !x.score.notSoftware)
        .take(readmesPerSearch)
        .map((x) => x.repo.fullName)
        .toList();
    readmeTotal = todo.length;
    _changed();

    // La classifica si aggiorna una volta sola alla fine: così le schede
    // non saltano mentre si legge.
    final fresh = <String, ReadmeSignals>{};
    var next = 0;
    Future<void> worker() async {
      while (next < todo.length && run == _run) {
        final n = todo[next++];
        final s = await github.readme(n);
        if (run != _run) return;
        if (s != null && s.isNotEmpty) {
          fresh[n] = ReadmeSignals.read(s);
          _intros[n] = readmeIntro(s);
        }
        readmeDone++;
        notifyListeners();
      }
    }

    final words = _translateLive(run);
    await Future.wait([for (var i = 0; i < 6; i++) worker()]);
    _signals.addAll(fresh);
    fresh.keys.forEach(_scores.remove);
    if (run != _run) return;
    readmeTotal = readmeDone = 0;
    _changed();
    await store.saveSignals(_signals);
    await words;
  }
}
