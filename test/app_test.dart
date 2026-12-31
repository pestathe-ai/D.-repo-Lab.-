import 'dart:convert';
import 'dart:io';

import 'package:d_repo_lab/core/repo.dart';
import 'package:d_repo_lab/core/search_plan.dart';
import 'package:d_repo_lab/main.dart';
import 'package:d_repo_lab/services/github.dart';
import 'package:d_repo_lab/services/patches.dart';
import 'package:d_repo_lab/services/scout.dart';
import 'package:d_repo_lab/services/store.dart';
import 'package:d_repo_lab/services/translator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime.utc(2026, 12, 27, 12);

Map<String, dynamic> item(String n,
        {String? license, String topic = 'todo', int stars = 1200, List<String>? signals}) =>
    {
      'full_name': n,
      'description': 'Demo with a fairly long description that wraps on phones',
      'stargazers_count': stars,
      'open_issues_count': 3,
      'created_at': '2024-01-01T00:00:00Z',
      'pushed_at': '2026-12-20T00:00:00Z',
      'language': 'TypeScript',
      'topics': [topic],
      'license': license == null ? null : {'spdx_id': license},
      if (signals != null) 'signals': signals,
    };

final catalog = jsonEncode({
  'updated': '2026-12-27T03:00:00Z',
  'repos': [
    item('a/heavy', license: 'MIT', signals: ['server']),
    item('b/light', signals: ['browser', 'offline']),
    {
      ...item('c/chef', topic: 'recipes', stars: 5000, signals: []),
      'it': {'s': 'Raccoglie le tue ricette', 'l': 'Spiegazione lunga.'},
    },
  ],
});

final morphe = jsonEncode({
  'updated': '2026-12-27T03:00:00Z',
  'apps': ['YouTube', 'Gboard'],
  'sources': [
    {
      'repo': item('MorpheApp/morphe-patches', license: 'GPL-3.0', stars: 5000),
      'about': {'s': 'Patch ufficiali', 'l': 'Spiegazione della raccolta.'},
      'v': '2.8.0',
      'h': 2,
      'p': [
        {'n': 'Hide ads', 'i': 'Nascondi gli annunci', 'd': 'Toglie gli annunci.', 'a': [0], 'v': '20.1', 'o': 1},
        {'n': 'Dark theme', 'i': 'Tema scuro', 'a': [0]},
      ],
    },
    {
      'repo': item('x/tastiera', stars: 50),
      'about': {'s': 'Patch per la tastiera'},
      'p': [{'n': 'Key shape', 'i': 'Forma dei tasti', 'a': [1], 'o': 1}],
    },
  ],
});

/// Finto GitHub che conta le ricerche; [limited] risposte 403 all'inizio.
class Fake implements Translator {
  bool noModel = false;
  @override
  Future<String> toItalian(String t) async =>
      noModel ? throw StateError('x') : 'IT $t';
  @override
  Future<String> toEnglish(String t) async =>
      noModel ? throw StateError('x') : (t == 'prova' ? 'demo' : t);

  int searches = 0, catalogs = 0;
  String? query;
  int limited;
  bool offline;
  Fake({this.limited = 0, this.offline = false});

  late final client = MockClient((r) async {
    if (offline) throw const SocketException('giù');
    if (r.url == Github.dailyUrl("catalogo.json")) {
      catalogs++;
      return http.Response(catalog, 200);
    }
    if (r.url == Github.dailyUrl('morphe.json')) return http.Response(morphe, 200);
    if (r.url.host == 'api.github.com') {
      if (r.url.path.contains('/git/trees/')) {
        return http.Response(jsonEncode({'tree': [{'path': 'skills/pdf/SKILL.md'}]}), 200);
      }
      searches++;
      query = r.url.queryParameters['q'];
      if (limited-- > 0) return http.Response('{}', 403, headers: {'retry-after': '1'});
      return http.Response(jsonEncode({'items': [item('d/live')]}), 200);
    }
    if (r.url.path.endsWith('SKILL.md')) {
      return http.Response('---\nname: pdf\ndescription: Reads PDF files\n---\n', 200);
    }
    return http.Response('# Demo\n\nRuns in the browser and plans every meal of your week.', 200);
  });
}

Future<Scout> scout(Fake f, {Directory? dir}) async {
  SharedPreferences.setMockInitialValues({});
  final d = dir ?? Directory.systemTemp.createTempSync('repolab');
  return Scout(Store(await SharedPreferences.getInstance(), d), Github(f.client), f,
      clock: () => now);
}

Patches patchesOf(Scout s, {Fake? net}) => Patches(s.store,
    net == null ? s.github : Github(net.client), clock: () => now);

Category cat(String id) => categories.firstWhere((c) => c.id == id);
List<String> names(Scout s) => [for (final x in s.results) x.repo.name];

void main() {
  test('categorie e filtri si accendono e si spengono senza ricerche', () async {
    final f = Fake();
    final s = await scout(f);
    await s.start();
    expect(names(s), hasLength(3));
    s.toggleCategory(cat('produttivita'));
    expect(names(s), ['light', 'heavy']);
    s.toggleCategory(cat('casa'));
    expect(names(s), hasLength(3)); // due categorie insieme
    s.toggleCategory(cat('produttivita'));
    expect(names(s), ['chef']);
    s.toggleCategory(cat('casa'));
    expect(names(s), hasLength(3));
    s.toggleFame(Fame.medi);
    expect(names(s), ['chef']);
    s.toggleFame(Fame.medi);
    expect(names(s), hasLength(3));
    for (var i = 0; i < 100; i++) {
      s.toggleCategory(categories[i % categories.length]);
    }
    expect(f.searches, 0);
    s.toggleCategory(cat('casa'));
    expect(s.top, hasLength(3)); // la Top 100 ignora le scelte
    s.clearAll();
    expect(s.hasSelection, isFalse);
  });

  test('il catalogo resta sul telefono, anche senza rete', () async {
    final dir = Directory.systemTemp.createTempSync('repolab');
    final f = Fake();
    await (await scout(f, dir: dir)).start();
    final again = await scout(f, dir: dir);
    await again.start();
    expect(f.catalogs, 1); // recente: non lo riscarica
    final off = await scout(Fake(offline: true), dir: dir);
    await off.start();
    await off.refresh();
    expect(names(off), hasLength(3));
    expect(off.catalogError, isNotNull);
  });

  test('un catalogo senza italiano si riscarica subito', () async {
    final dir = Directory.systemTemp.createTempSync('repolab');
    File('${dir.path}/catalogo.json').writeAsStringSync(
        jsonEncode({'updated': '2026-12-27T03:00:00Z', 'repos': [item('a/heavy')]}));
    final f = Fake();
    final s = await scout(f, dir: dir);
    await s.start();
    expect(f.catalogs, 1);
    expect(names(s), hasLength(3));
  });

  test('se GitHub chiede una pausa, aspetta e riprova da sola', () async {
    final f = Fake(limited: 2);
    final s = await scout(f);
    await s.start();
    var waited = false;
    s.addListener(() => waited |= s.waitSeconds > 0);
    await s.searchText('demo');
    expect(waited, isTrue);
    expect(f.searches, 3);
    expect(s.error, isNull);
    expect(names(s), containsAll(['live', 'light']));
    await s.searchText('demo');
    expect(f.searches, 3); // stessa ricerca: già in memoria
    s.clearText();
    expect(names(s), hasLength(3));
  });

  test('fuori catalogo: testi tradotti e ricerca in italiano', () async {
    final f = Fake();
    final s = await scout(f);
    await s.start();
    await s.searchText('prova');
    expect(f.query, startsWith('demo '));
    final live = s.results.firstWhere((x) => x.repo.name == 'live').repo;
    expect(s.about(live)!.short, startsWith('IT Demo with'));
    expect(s.phoneTranslated(live), isTrue);
    await s.loadAbout(live);
    expect(s.about(live)!.long, startsWith('IT Runs in the browser'));
    // Una skill: si legge anche il suo SKILL.md.
    final k = Repo.fromJson(item('x/pdf-skill', topic: 'claude-skills'));
    await s.loadAbout(k);
    expect(s.about(k)!.skills.single.description, 'IT Reads PDF files');
    expect(s.score(k).verdict, 'Skill per IA');
    // Resta sul telefono.
    expect(Scout(s.store, Github(f.client), f).about(live)!.long, isNotEmpty);
  });

  test('senza traduttore l\'app funziona e lo dice', () async {
    final f = Fake()..noModel = true;
    final s = await scout(f);
    await s.start();
    await s.searchText('demo');
    expect(names(s), contains('live'));
    expect(s.translateError, isNotNull);
    expect(s.translating, isFalse);
  });

  test('il catalogo in italiano si cerca in italiano', () async {
    final s = await scout(Fake());
    await s.start();
    await s.searchText('ricette');
    expect(names(s), contains('chef'));
  });

  test('una scelta nuova annulla l\'attesa', () async {
    final s = await scout(Fake(limited: 99));
    await s.start();
    final p = s.searchText('demo');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(s.waitSeconds, greaterThan(0));
    s.toggleCategory(cat('casa'));
    await p;
    expect(s.waitSeconds, 0);
    expect(names(s), ['chef']);
  });

  test('Morphe: filtri, ricerca, preferiti e copia sul telefono', () async {
    final s = await scout(Fake());
    final p = patchesOf(s);
    await p.start();
    List<String> found() => [for (final x in p.results) x.source.repo.name];
    expect(found(), ['morphe-patches', 'tastiera']);
    expect(p.apps.keys, containsAll(['YouTube', 'Gboard']));
    p.toggleApp('Gboard');
    expect(found(), ['tastiera']);
    p.toggleApp('Gboard');
    expect(found(), hasLength(2));
    p.search('annunci');
    expect(p.results.single.matches, 1);
    p.search('youtube');
    expect(p.results.single.matches, 2);
    p.clear();
    await p.toggleFavorite(p.results.last.source.repo);
    final off = patchesOf(s, net: Fake(offline: true));
    await off.start();
    await off.refresh();
    expect(off.favorites.single.source.repo.name, 'tastiera');
    expect(off.error, isNotNull);
    expect(off.results, hasLength(2));
  });

  for (final scale in [1.0, 1.6]) {
    testWidgets('giro completo dell\'app, testo x$scale', (t) async {
      t.view.physicalSize = const Size(360 * 3, 740 * 3);
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final s = (await t.runAsync(() async {
        final s = await scout(Fake());
        await s.start();
        return s;
      }))!;
      await t.pumpWidget(RepoLabApp(scout: s, patches: patchesOf(s)));
      expect(find.text('3 progetti'), findsOneWidget);
      await t.tap(find.text('Produttività'));
      await t.pumpAndSettle();
      expect(find.text('2 progetti'), findsOneWidget);
      await t.tap(find.text('Produttività'));
      await t.pumpAndSettle();
      expect(find.text('3 progetti'), findsOneWidget);
      await t.tap(find.text('Produttività'));
      await t.pumpAndSettle();
      await t.tap(find.text('Azzera'));
      await t.pumpAndSettle();
      expect(find.text('3 progetti'), findsOneWidget);
      await t.tap(find.byTooltip('Altri filtri'));
      await t.pumpAndSettle();
      expect(find.text('Nascondi quelli già su telefono'), findsOneWidget);
      await t.tapAt(const Offset(20, 20));
      await t.pumpAndSettle();
      await t.tap(find.text('light'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Salva nei preferiti'));
      await t.pumpAndSettle();
      expect(find.text('Copia per Claude'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Solo ispirazione'), 200);
      expect(t.takeException(), isNull);
      await t.tap(find.byTooltip('Indietro'));
      await t.pumpAndSettle();
      await t.tap(find.text('Top 100'));
      await t.pumpAndSettle();
      expect(find.text('1. light'), findsOneWidget);
      await t.runAsync(() async {
        await t.tap(find.text('Morphe'));
        await t.pump();
        await Future<void>.delayed(const Duration(seconds: 1));
      });
      await t.pumpAndSettle();
      expect(find.text('2 raccolte'), findsOneWidget);
      await t.tap(find.text('morphe-patches'));
      await t.pumpAndSettle();
      expect(find.text('Aggiungi a Morphe'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Nascondi gli annunci'), 200);
      await t.scrollUntilVisible(find.text('Copia per Claude'), 200);
      expect(t.takeException(), isNull);
      await t.tap(find.byTooltip('Indietro'));
      await t.pumpAndSettle();
      await t.tap(find.text('Preferiti'));
      await t.pumpAndSettle();
      expect(find.text('light'), findsOneWidget);
    });
  }
}
