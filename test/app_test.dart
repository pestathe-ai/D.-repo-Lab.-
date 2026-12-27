import 'dart:convert';

import 'package:d_repo_lab/main.dart';
import 'package:d_repo_lab/services/github.dart';
import 'package:d_repo_lab/services/scout.dart';
import 'package:d_repo_lab/services/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> item(String n, {String? license}) => {
      'full_name': n,
      'description': 'Demo with a fairly long description that wraps on phones',
      'stargazers_count': 1200,
      'open_issues_count': 3,
      'created_at': '2024-01-01T00:00:00Z',
      'pushed_at': '2026-12-20T00:00:00Z',
      'language': 'TypeScript',
      'topics': ['todo'],
      'license': license == null ? null : {'spdx_id': license},
    };

Future<Scout> scout(MockClient c) async {
  SharedPreferences.setMockInitialValues({});
  return Scout(await Store.open(), Github(c),
      clock: () => DateTime.utc(2026, 12, 27));
}

final ok = MockClient((r) async {
  if (r.url.host == 'api.github.com') {
    return http.Response(
        jsonEncode({
          'items': [item('a/heavy', license: 'MIT'), item('b/light')]
        }),
        200);
  }
  return r.url.path.startsWith('/a/heavy/')
      ? http.Response('docker compose, postgres', 200)
      : http.Response('Runs in the browser, offline', 200);
});

void main() {
  test('ordina dopo aver letto i README e ricorda i dati', () async {
    final s = await scout(ok);
    await s.searchText('todo');
    expect(s.results.map((x) => x.repo.name), ['light', 'heavy']);
    expect(s.results.every((x) => !x.score.partial), isTrue);
    await s.toggleFavorite(s.results.first.repo);
    final again = Scout(s.store, Github(ok));
    expect(again.hasResults, isTrue);
    expect(again.favorites.single.repo.name, 'light');
  });

  test('limite di GitHub: messaggio chiaro', () async {
    final s = await scout(MockClient((_) async => http.Response('{}', 403)));
    await s.searchText('todo');
    expect(s.error, contains('Riprova tra un minuto'));
    expect(s.searching, isFalse);
  });

  for (final scale in [1.0, 1.6]) {
    testWidgets('giro completo dell\'app, testo x$scale', (t) async {
      t.view.physicalSize = const Size(360 * 3, 740 * 3);
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final s = (await t.runAsync(() => scout(ok)))!;
      await t.pumpWidget(RepoLabApp(scout: s));
      expect(find.text('Scegli una categoria'), findsOneWidget);
      await t.tap(find.text('Produttività'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pumpAndSettle();
      expect(find.text('light'), findsOneWidget);
      await t.tap(find.byTooltip('Salva nei preferiti').first);
      await t.pumpAndSettle();
      await t.tap(find.text('light'));
      await t.pumpAndSettle();
      expect(find.text('Copia per Claude'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Solo ispirazione'), 200);
      expect(t.takeException(), isNull);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Preferiti'));
      await t.pumpAndSettle();
      expect(find.text('light'), findsOneWidget);
    });
  }
}
