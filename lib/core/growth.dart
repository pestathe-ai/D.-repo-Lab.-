/// Storico stelle: per ogni progetto, giorno (dall'epoca) -> stelle.
class StarHistory {
  static const keepDays = 60;
  static const maxRepos = 20000;
  static const minDays = 3;

  final Map<String, Map<int, int>> _data;
  StarHistory([Map<String, Map<int, int>>? d]) : _data = d ?? {};

  static int _day(DateTime t) =>
      t.toUtc().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  void record(String repo, int stars, DateTime now) {
    final today = _day(now);
    final m = _data.remove(repo) ?? {};
    m[today] = stars;
    m.removeWhere((d, _) => d < today - keepDays);
    _data[repo] = m; // in coda: i più vecchi restano in testa
    while (_data.length > maxRepos) {
      _data.remove(_data.keys.first);
    }
  }

  /// Stelle a settimana, oppure null se i dati coprono meno di [minDays].
  double? weekly(String repo) {
    final m = _data[repo];
    if (m == null || m.length < 2) return null;
    final days = m.keys.toList()..sort();
    final span = days.last - days.first;
    if (span < minDays) return null;
    return (m[days.last]! - m[days.first]!) / span * 7;
  }

  Map<String, dynamic> toJson() => {
        for (final e in _data.entries)
          e.key: {for (final p in e.value.entries) '${p.key}': p.value},
      };

  factory StarHistory.fromJson(Map<String, dynamic> j) => StarHistory({
        for (final e in j.entries)
          e.key: {
            for (final p in (e.value as Map).entries)
              int.parse('${p.key}'): (p.value as num).toInt(),
          },
      });
}
