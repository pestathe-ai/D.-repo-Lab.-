import 'dart:convert';
import 'dart:io';

import 'package:d_repo_lab/core/search_plan.dart';
import 'package:d_repo_lab/main.dart';
import 'package:d_repo_lab/services/github.dart';
import 'package:d_repo_lab/services/scout.dart';
import 'package:d_repo_lab/services/store.dart';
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
    item('c/chef', topic: 'recipes', stars: 5000, signals: []),
  ],
});

/// Finto GitHub che conta le ricerche; [limited] risposte 403 all'inizio.
class Fake {
  int searches = 0, catalogs = 0;
  int limited;
  bool offline;
  Fake({this.limited = 0, this.offline = false});

  late final client = MockClient((r) async {
    if (offline) throw const SocketException('giù');
    if (r.url == Github.catalogUrl) {
      catalogs++;
      return http.Response(catalog, 200);
    }
    if (r.url.host == 'api.github.com') {
      searches++;
      if (limited-- > 0) return http.Response('{}', 403, headers: {'retry-after': '1'});
      return http.Response(jsonEncode({'items': [item('d/live')]}), 200);
    }
    return http.Response('Runs in the browser', 200);
  });
}

Future<Scout> scout(Fake f, {Directory? dir}) async {
  SharedPreferences.setMockInitialValues({});
  final d = dir ?? Directory.systemTemp.createTempSync('repolab');
  return Scout(Store(await SharedPreferences.getInstance(), d), Github(f.client),
      clock: () => now);
}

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
      await t.pumpWidget(RepoLabApp(scout: s));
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
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Top 100'));
      await t.pumpAndSettle();
      expect(find.text('1. light'), findsOneWidget);
      await t.tap(find.text('Preferiti'));
      await t.pumpAndSettle();
      expect(find.text('light'), findsOneWidget);
    });
  }
}
