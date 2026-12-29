// Prepara il catalogo giornaliero. Uso: dart run tool/build_catalog.dart <cartella>
// La cartella contiene già i file del giorno prima, se esistono.
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:d_repo_lab/core/about.dart';
import 'package:d_repo_lab/core/catalog.dart';
import 'package:d_repo_lab/core/growth.dart';
import 'package:d_repo_lab/core/readme.dart';
import 'package:d_repo_lab/core/repo.dart';
import 'package:d_repo_lab/core/score.dart';
import 'package:d_repo_lab/core/search_plan.dart';
import 'package:d_repo_lab/services/github.dart';

const _ranges = ['100..500', '501..1999', '2000..14999', '>=15000'];
const _perQuery = 50;

Future<void> main(List<String> args) async {
  final dir = args.first;
  final now = DateTime.now().toUtc();
  final gh = Github(null, Platform.environment['GITHUB_TOKEN']);
  final outFile = File('$dir/catalogo.json');
  final textFile = File('$dir/testi.json'); // in lingua originale
  final histFile = File('$dir/storico.json');

  final old = <String, CatalogEntry>{};
  if (outFile.existsSync()) {
    for (final e in Catalog.parse(outFile.readAsStringSync()).entries) {
      old[e.repo.fullName] = e;
    }
  }
  final oldTexts = textFile.existsSync()
      ? (jsonDecode(textFile.readAsStringSync()) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, About.fromJson(v as Map<String, dynamic>)))
      : <String, About>{};
  final history = histFile.existsSync()
      ? StarHistory.fromJson(
          jsonDecode(histFile.readAsStringSync()) as Map<String, dynamic>)
      : StarHistory();

  final found = <String, Repo>{};
  var failed = 0;
  final topics = {for (final c in categories) ...c.topics};
  final plan = [
    for (final t in topics)
      for (final r in _ranges)
        (q: 'topic:$t ${queryTail(r, now)}', n: _perQuery),
    for (final q in generalQueries(now)) (q: q, n: 100),
  ];
  for (final (:q, :n) in plan) {
    for (var i = 0;; i++) {
      try {
        for (final x in await gh.search(q, perPage: n)) {
          found[x.fullName] = x;
        }
        break;
      } on RateLimited catch (e) {
        if (i == 4) {
          failed++;
          break;
        }
        await Future<void>.delayed(e.wait);
      } on GithubException catch (e) {
        if (i == 2) {
          failed++;
          print('$q: $e');
          break;
        }
        await Future<void>.delayed(const Duration(seconds: 5));
      }
    }
    // Con il token il limite è di 30 ricerche al minuto.
    await Future<void>.delayed(const Duration(milliseconds: 2000));
  }
  final queries = plan.length;
  print('ricerche: $queries, fallite: $failed, progetti: ${found.length}');
  // Meglio il catalogo di ieri che uno pieno di buchi.
  if (failed > queries ~/ 10 || found.length < 500) {
    stderr.writeln('Troppe ricerche fallite: non pubblico.');
    exit(1);
  }
  found.removeWhere((_, r) => isAdult(r) || scoreRepo(r, now: now).notSoftware);

  // README: si rileggono solo i progetti nuovi o aggiornati.
  final signals = <String, ReadmeSignals>{};
  final texts = <String, About>{};
  final todo = <Repo>[];
  for (final r in found.values) {
    final o = old[r.fullName];
    if (o?.signals != null) signals[r.fullName] = o!.signals!;
    final t = oldTexts[r.fullName];
    texts[r.fullName] = About(
        short: plain(r.description),
        long: t?.long ?? '',
        skills: t?.skills ?? const [],
        skillCount: t?.skillCount ?? 0);
    if (o?.signals == null || t == null || o!.repo.pushedAt != r.pushedAt) {
      todo.add(r);
    }
  }
  var next = 0;
  Future<void> worker() async {
    while (next < todo.length) {
      final r = todo[next++], n = r.fullName, t = texts[n]!;
      final md = await gh.readme(n);
      if (md != null && md.isNotEmpty) signals[n] = ReadmeSignals.read(md);
      final k = isSkillRepo(r) ? await gh.skills(n) : null;
      texts[n] = About(
          short: t.short,
          long: md == null ? t.long : readmeIntro(md),
          skills: k?.skills ?? t.skills,
          skillCount: k?.count ?? t.skillCount);
    }
  }

  await Future.wait([for (var i = 0; i < 8; i++) worker()]);

  for (final r in found.values) {
    history.record(r.fullName, r.stars, now);
  }
  outFile.writeAsStringSync(Catalog(now, [
    for (final r in found.values)
      CatalogEntry(r, signals[r.fullName], history.weekly(r.fullName)),
  ]).encode());
  textFile.writeAsStringSync(
      jsonEncode(texts.map((k, v) => MapEntry(k, v.toJson()))));
  histFile.writeAsStringSync(jsonEncode(history.toJson()));
  print('catalogo: ${found.length} progetti, README letti ora: ${todo.length}, '
      'con README: ${signals.length}, '
      'con skill: ${texts.values.where((t) => t.skillCount > 0).length}, '
      '${outFile.lengthSync() ~/ 1024} KB');
  exit(0);
}
