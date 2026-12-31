import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/about.dart';
import '../core/readme.dart';
import '../core/repo.dart';

/// Tutto resta sul telefono.
class Store {
  final SharedPreferences _p;
  final Directory _dir;
  Store(this._p, this._dir);

  static Future<Store> open() async {
    final p = await SharedPreferences.getInstance();
    for (final k in ['ultimi', 'storico', 'categoria']) {
      await p.remove(k); // dati della v0.1, ora nel catalogo
    }
    return Store(p, await getApplicationSupportDirectory());
  }

  Future<String?> readFile(String name) async {
    try {
      return await File('${_dir.path}/$name').readAsString();
    } catch (_) {
      return null;
    }
  }

  /// Scrive a parte e poi rinomina: un'interruzione non rovina la copia buona.
  Future<void> writeFile(String name, String text) async {
    final tmp = File('${_dir.path}/$name.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename('${_dir.path}/$name');
  }

  List<String> get morpheFavorites =>
      _p.getStringList('morphe_preferiti') ?? const [];
  Future<void> saveMorpheFavorites(Iterable<String> l) =>
      _p.setStringList('morphe_preferiti', l.toList());

  T _read<T>(String key, T empty, T Function(dynamic) parse) {
    final s = _p.getString(key);
    if (s == null) return empty;
    try {
      return parse(jsonDecode(s));
    } catch (_) {
      return empty; // dati rovinati: si riparte da vuoto
    }
  }

  List<Repo> get favorites => _read('preferiti', <Repo>[],
      (j) => [for (final r in j as List) Repo.fromJson(r as Map<String, dynamic>)]);
  Future<void> saveFavorites(Iterable<Repo> l) =>
      _p.setString('preferiti', jsonEncode([for (final r in l) r.toJson()]));

  /// Testi già tradotti dal telefono, per i progetti fuori catalogo.
  Map<String, About> get abouts => _read(
      'testi',
      <String, About>{},
      (j) => {
            for (final e in (j as Map).entries)
              '${e.key}': About.fromJson(e.value as Map<String, dynamic>),
          });

  Future<void> saveAbouts(Map<String, About> m) {
    final l = m.entries.toList();
    final keep = l.length > 400 ? l.sublist(l.length - 400) : l;
    return _p.setString(
        'testi', jsonEncode({for (final e in keep) e.key: e.value.toJson()}));
  }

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
