import 'dart:convert';

import 'about.dart';
import 'readme.dart';
import 'repo.dart';

class CatalogEntry {
  final Repo repo;
  final ReadmeSignals? signals;

  /// Stelle a settimana misurate, null finché non ci sono abbastanza giorni.
  final double? growth;

  /// Testi in italiano, aggiunti da tool/translate.py.
  final About? about;
  const CatalogEntry(this.repo, this.signals, this.growth, [this.about]);
}

/// Elenco preparato ogni giorno da GitHub Actions (tool/build_catalog.dart).
class Catalog {
  final DateTime updated;
  final List<CatalogEntry> entries;
  const Catalog(this.updated, this.entries);

  static Catalog parse(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    return Catalog(DateTime.parse(j['updated'] as String), [
      for (final e in j['repos'] as List)
        CatalogEntry(
          Repo.fromJson(e as Map<String, dynamic>),
          e['signals'] == null ? null : ReadmeSignals.fromJson(e['signals'] as List),
          (e['growth'] as num?)?.toDouble(),
          e['it'] == null
              ? null
              : About.fromJson(e['it'] as Map<String, dynamic>),
        ),
    ]);
  }

  String encode() => jsonEncode({
        'updated': updated.toIso8601String(),
        'repos': [
          for (final e in entries)
            {
              ...e.repo.toJson(),
              if (e.signals != null) 'signals': e.signals!.toJson(),
              if (e.growth != null)
                'growth': double.parse(e.growth!.toStringAsFixed(1)),
              if (e.about != null) 'it': e.about!.toJson(),
            }
        ],
      });
}
