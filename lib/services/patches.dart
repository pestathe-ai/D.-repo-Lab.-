import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/morphe.dart';
import '../core/repo.dart';
import 'github.dart';
import 'store.dart';

typedef RankedSource = ({PatchSource source, PatchScore score, int matches});

/// Le raccolte di patch per Morphe: elenco giornaliero, filtri e preferiti.
class Patches extends ChangeNotifier {
  final Store store;
  final Github github;
  final DateTime Function() clock;
  Patches(this.store, this.github, {this.clock = DateTime.now})
      : _favorites = {...store.morpheFavorites};

  static const _file = 'morphe.json';
  static const maxAge = Duration(hours: 24);

  PatchCatalog? catalog;
  final Set<String> _favorites;
  final Set<String> selected = {};
  String text = '';
  bool loading = false;
  String? error;
  bool _started = false;
  List<RankedSource>? _cached;

  void _changed() {
    _cached = null;
    notifyListeners();
  }

  /// Si carica solo quando si apre la scheda.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    final local = await store.readFile(_file);
    if (local != null) {
      try {
        catalog = await compute(PatchCatalog.parse, local);
        _changed();
      } catch (_) {} // copia rovinata: si riscarica
    }
    final c = catalog;
    if (c == null || clock().difference(c.updated) > maxAge) await refresh();
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    error = null;
    _changed();
    try {
      final t = await github.daily(_file);
      catalog = await compute(PatchCatalog.parse, t);
      await store.writeFile(_file, t);
    } on GithubException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'L\'elenco delle patch non è leggibile. Riprova più tardi.';
    }
    loading = false;
    _changed();
  }

  Map<String, int> get apps => catalog?.apps ?? const {};
  bool get filtering => selected.isNotEmpty || text.isNotEmpty;

  void toggleApp(String a) {
    if (!selected.remove(a)) selected.add(a);
    _changed();
  }

  void search(String t) {
    text = t.trim();
    _changed();
  }

  void clear() {
    selected.clear();
    text = '';
    _changed();
  }

  bool isFavorite(Repo r) => _favorites.contains(r.fullName);
  Future<void> toggleFavorite(Repo r) async {
    if (!_favorites.remove(r.fullName)) _favorites.add(r.fullName);
    _changed();
    await store.saveMorpheFavorites(_favorites);
  }

  /// Le patch della raccolta che rispondono ai filtri attivi.
  List<Patch> matching(PatchSource s) {
    final words = text.toLowerCase().split(RegExp(r'\s+'));
    final all = text.isEmpty || _has('${s.repo.fullName} ${s.about.short}', words);
    return [
      for (final p in s.patches)
        if (selected.isEmpty || p.apps.any(selected.contains))
          if (all || _has('${p.name} ${p.nameIt} ${p.text} ${p.apps.join(' ')}', words)) p
    ];
  }

  static bool _has(String t, List<String> words) {
    final l = t.toLowerCase();
    return words.every(l.contains);
  }

  RankedSource _rank(PatchSource s) => (
        source: s,
        score: scorePatches(s, clock()),
        matches: filtering ? matching(s).length : s.patches.length
      );

  List<RankedSource> get results {
    final done = _cached;
    if (done != null) return done;
    final l = [
      for (final s in catalog?.sources ?? const <PatchSource>[]) _rank(s)
    ].where((x) => x.matches > 0).toList();
    // Con un filtro conta anche quante patch adatte ci sono.
    double weight(RankedSource x) =>
        x.score.total +
        (filtering ? 18 * math.log(x.matches) / math.ln10 : 0);
    l.sort((a, b) {
      final c = weight(b).compareTo(weight(a));
      return c != 0 ? c : b.source.repo.stars.compareTo(a.source.repo.stars);
    });
    return _cached = l;
  }

  List<RankedSource> get favorites => [
        for (final s in catalog?.sources ?? const <PatchSource>[])
          if (_favorites.contains(s.repo.fullName))
            (source: s, score: scorePatches(s, clock()), matches: s.patches.length)
      ];
  bool get hasFavorites => _favorites.isNotEmpty;
}
