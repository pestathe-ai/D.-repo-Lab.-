// ignore_for_file: avoid_print
import 'package:d_repo_lab/core/score.dart';
import 'package:d_repo_lab/main.dart';
import 'package:d_repo_lab/services/github.dart';
import 'package:d_repo_lab/services/patches.dart';
import 'package:d_repo_lab/services/scout.dart';
import 'package:d_repo_lab/services/store.dart';
import 'package:d_repo_lab/services/translator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Prova vera su Android: catalogo, traduttore di Google e schermate.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shot(WidgetTester t, String n) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    print('SHOT:$n');
    await Future<void>.delayed(const Duration(seconds: 4));
  }

  testWidgets('app intera', (t) async {
    final tr = PhoneTranslator();
    final it = await tr.toItalian('A free app to plan your weekly meals.');
    final en = await tr.toEnglish('ricette');
    print('TRAD: $it | $en');
    expect(it.toLowerCase(), contains('app'));
    expect(it, isNot(contains('weekly')));
    expect(en.toLowerCase(), contains('recipe'));

    final store = await Store.open(), github = Github();
    final s = Scout(store, github, tr);
    final patches = Patches(store, github);
    await s.start();
    expect(s.catalogError, isNull);
    await t.pumpWidget(RepoLabApp(scout: s, patches: patches));
    await shot(t, '1-home');
    await t.tap(find.text('Top 100'));
    await shot(t, '2-top');
    await t.tap(find.byType(Card).first);
    await shot(t, '3-progetto');
    await t.tap(find.byTooltip('Indietro'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Cerca'));
    await t.pump(const Duration(seconds: 1));
    final skill = s.top.isEmpty
        ? null
        : s.results
            .where((x) => isSkillRepo(x.repo))
            .where((x) => (s.about(x.repo)?.skills.length ?? 0) > 1)
            .firstOrNull;
    if (skill != null) {
      await s.searchText(skill.repo.name);
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.text(skill.repo.name).first);
      await shot(t, '4-skill');
      await t.tap(find.byTooltip('Indietro'));
      await t.pump(const Duration(seconds: 1));
    }
    await s.searchText('ricette');
    expect(s.translateError, isNull);
    await shot(t, '5-ricerca');
    await patches.start();
    expect(patches.error, isNull);
    await t.tap(find.text('Morphe'));
    await shot(t, '6-morphe');
    patches.toggleApp('YouTube');
    await shot(t, '7-youtube');
    await t.tap(find.byType(Card).first);
    await shot(t, '8-raccolta');
    await t.drag(find.byType(ListView).last, const Offset(0, -900));
    await shot(t, '9-patch');
  });
}
