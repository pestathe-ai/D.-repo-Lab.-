// Prepara l'elenco delle patch per Morphe.
// Uso: dart run tool/build_morphe.dart <cartella>. Scrive morphe_testi.json,
// in lingua originale; tool/translate.py lo trasforma in morphe.json.
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:d_repo_lab/core/about.dart';
import 'package:d_repo_lab/core/morphe.dart';
import 'package:d_repo_lab/core/repo.dart';
import 'package:d_repo_lab/core/score.dart';
import 'package:d_repo_lab/services/github.dart';

const _queries = [
  'topic:morphe-patches fork:true stars:>=3',
  'topic:morphe fork:true stars:>=3',
  'morphe patches in:name,description fork:true stars:>=3',
  'morphe-patches in:name fork:true stars:>=3',
];

Future<void> main(List<String> args) async {
  final gh = Github(null, Platform.environment['GITHUB_TOKEN']);
  final now = DateTime.now().toUtc();
  final found = <String, Repo>{};
  for (final q in _queries) {
    for (var page = 1; page <= 5; page++) {
      List<Repo>? l;
      for (var i = 0; l == null; i++) {
        try {
          l = await gh.search(q, perPage: 100, page: page);
        } on RateLimited catch (e) {
          if (i == 4) rethrow;
          await Future<void>.delayed(e.wait);
        } on GithubException {
          if (i == 2) rethrow;
          await Future<void>.delayed(const Duration(seconds: 5));
        }
      }
      for (final r in l) {
        if (!isAdult(r)) found[r.fullName] = r;
      }
      await Future<void>.delayed(const Duration(seconds: 2));
      if (l.length < 100) break;
    }
  }

  final repos = found.values.toList()
    ..sort((a, b) => b.stars.compareTo(a.stars));
  final lists = <String, Map<String, dynamic>>{};
  final intros = <String, String>{};
  var next = 0;
  Future<void> worker() async {
    while (next < repos.length) {
      final n = repos[next++].fullName;
      final t = await gh.file(n, 'patches-list.json');
      if (t == null || t.isEmpty) continue;
      try {
        lists[n] = jsonDecode(t) as Map<String, dynamic>;
      } catch (_) {
        continue;
      }
      intros[n] = readmeIntro(await gh.readme(n) ?? '');
    }
  }

  await Future.wait([for (var i = 0; i < 8; i++) worker()]);

  // Nome leggibile di ogni pacchetto: quello usato più spesso.
  final votes = <String, Map<String, int>>{};
  final parsed = {for (final e in lists.entries) e.key: parsePatchesList(e.value)};
  for (final l in parsed.values) {
    for (final p in l) {
      p.apps.forEach((id, n) {
        if (n.isNotEmpty) (votes[id] ??= {}).update(n, (x) => x + 1, ifAbsent: () => 1);
      });
    }
  }
  const known = {
    'com.google.android.youtube': 'YouTube',
    'com.google.android.apps.youtube.music': 'YouTube Music',
    'com.google.android.inputmethod.latin': 'Gboard',
    'com.google.android.apps.photos': 'Google Photos',
    'com.google.android.apps.maps': 'Google Maps',
    'com.zhiliaoapp.musically': 'TikTok',
    'com.ss.android.ugc.trill': 'TikTok',
    'com.instagram.android': 'Instagram',
    'com.instagram.barcelona': 'Threads',
    'com.facebook.katana': 'Facebook',
    'com.facebook.orca': 'Messenger',
    'com.twitter.android': 'X (Twitter)',
    'com.reddit.frontpage': 'Reddit',
    'com.tumblr': 'Tumblr',
    'org.telegram.messenger': 'Telegram',
    'org.telegram.messenger.web': 'Telegram',
    'com.spotify.music': 'Spotify',
    'com.discord': 'Discord',
    'com.whatsapp': 'WhatsApp',
  };
  String appName(String id) {
    final v = votes[id];
    if (known[id] != null) return known[id]!;
    if (v == null) return id;
    return (v.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
        .first
        .key;
  }

  final apps = <String, int>{};
  final kept = <Set<String>>[];
  final sources = <Map<String, dynamic>>[];
  var copies = 0, unfair = 0, patches = 0;
  for (final r in repos) {
    final all = parsed[r.fullName];
    if (all == null || all.isEmpty) continue;
    // Le raccolte copiate da una più conosciuta non aggiungono nulla.
    final sign = {for (final p in all) '${p.name}|${p.text}'};
    if (kept.any((k) => sign.intersection(k).length >= sign.length * 0.8)) {
      copies++;
      continue;
    }
    kept.add(sign);
    final ok = [for (final p in all) if (!isUnfairPatch(p.name, p.text)) p];
    unfair += all.length - ok.length;
    if (ok.length < all.length * 0.4) continue;
    patches += ok.length;
    sources.add({
      'repo': r.toJson(),
      'about': About(short: plain(r.description), long: intros[r.fullName] ?? '').toJson(),
      'v': '${lists[r.fullName]!['version'] ?? ''}',
      if (all.length > ok.length) 'h': all.length - ok.length,
      'p': [
        for (final p in ok)
          {
            'n': p.name,
            if (p.text.isNotEmpty) 'd': p.text,
            if (p.apps.isNotEmpty)
              'a': {
                for (final id in p.apps.keys)
                  apps.putIfAbsent(appName(id), () => apps.length)
              }.toList(),
            if (p.version.isNotEmpty && p.version != 'null') 'v': p.version,
            if (p.on) 'o': 1,
          }
      ],
    });
  }
  print('morphe: progetti ${repos.length}, con elenco ${lists.length}, copie $copies, '
      'raccolte ${sources.length}, patch $patches, escluse $unfair, app ${apps.length}');
  if (sources.length < 100) {
    stderr.writeln('Troppo poche raccolte: non pubblico.');
    exit(1);
  }
  File('${args.first}/morphe_testi.json').writeAsStringSync(jsonEncode({
    'updated': now.toIso8601String(),
    'apps': apps.keys.toList(),
    'sources': sources,
  }));
  exit(0);
}
