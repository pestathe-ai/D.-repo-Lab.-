import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/growth.dart';
import '../core/readme.dart';
import '../core/repo.dart';

/// Tutto resta sul telefono.
class Store {
  final SharedPreferences _p;
  Store(this._p);

  static Future<Store> open() async => Store(await SharedPreferences.getInstance());

  T _read<T>(String key, T empty, T Function(dynamic) parse) {
    final s = _p.getString(key);
    if (s == null) return empty;
    try {
      return parse(jsonDecode(s));
    } catch (_) {
      return empty; // dati rovinati: si riparte da vuoto
    }
  }

  List<Repo> _repos(String key) => _read(key, <Repo>[],
      (j) => [for (final r in j as List) Repo.fromJson(r as Map<String, dynamic>)]);

  Future<void> _saveRepos(String key, Iterable<Repo> l) =>
      _p.setString(key, jsonEncode([for (final r in l) r.toJson()]));

  List<Repo> get favorites => _repos('preferiti');
  Future<void> saveFavorites(Iterable<Repo> l) => _saveRepos('preferiti', l);

  List<Repo> get lastResults => _repos('ultimi');
  Future<void> saveLastResults(Iterable<Repo> l) => _saveRepos('ultimi', l);

  String get lastCategory => _p.getString('categoria') ?? '';
  Future<void> saveLastCategory(String id) => _p.setString('categoria', id);

  StarHistory get history => _read(
      'storico', StarHistory(), (j) => StarHistory.fromJson(j as Map<String, dynamic>));
  Future<void> saveHistory(StarHistory h) =>
      _p.setString('storico', jsonEncode(h.toJson()));

  Map<String, ReadmeSignals> get signals => _read(
      'readme',
      <String, ReadmeSignals>{},
      (j) => {
            for (final e in (j as Map).entries)
              '${e.key}': ReadmeSignals.fromJson(e.value as List),
          });

  Future<void> saveSignals(Map<String, ReadmeSignals> m) {
    final l = m.entries.toList();
    final keep = l.length > 600 ? l.sublist(l.length - 600) : l;
    return _p.setString(
        'readme', jsonEncode({for (final e in keep) e.key: e.value.toJson()}));
  }
}
