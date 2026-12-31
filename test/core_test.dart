import 'package:d_repo_lab/core/about.dart';
import 'package:d_repo_lab/core/catalog.dart';
import 'package:d_repo_lab/core/growth.dart';
import 'package:d_repo_lab/core/license.dart';
import 'package:d_repo_lab/core/morphe.dart';
import 'package:d_repo_lab/core/prompt.dart';
import 'package:d_repo_lab/core/readme.dart';
import 'package:d_repo_lab/core/repo.dart';
import 'package:d_repo_lab/core/score.dart';
import 'package:d_repo_lab/core/search_plan.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime.utc(2026, 12, 27);

Repo repo({
  String name = 'a/planner',
  String desc = 'Meal planner',
  String? license = 'MIT',
  String? lang = 'TypeScript',
  List<String> topics = const [],
  int pushedDaysAgo = 5,
}) =>
    Repo(
      fullName: name,
      description: desc,
      stars: 1500,
      openIssues: 10,
      createdAt: DateTime.utc(2024),
      pushedAt: now.subtract(Duration(days: pushedDaysAgo)),
      language: lang,
      topics: topics,
      license: license,
    );

Score sc(Repo r, [String? readme]) => scoreRepo(r,
    readme: readme == null ? null : ReadmeSignals.read(readme), now: now);

void main() {
  test('la mancanza di licenza non cambia il punteggio', () {
    expect(sc(repo(license: null), 'x').total, sc(repo(), 'x').total);
    expect(licenseKind(null), LicenseKind.ispirazione);
  });

  test('tipi di licenza', () {
    expect(licenseKind('MIT'), LicenseKind.libera);
    expect(licenseKind('AGPL-3.0'), LicenseKind.obblighi);
    expect(licenseKind('GPL-3.0'), LicenseKind.obblighi);
    expect(licenseKind('NOASSERTION'), LicenseKind.daLeggere);
  });

  test('server, scheda grafica e app esistente abbassano il punteggio', () {
    final base = sc(repo(), 'Simple tool').total;
    expect(sc(repo(), 'Run docker compose up with Postgres').total, lessThan(base));
    expect(sc(repo(), 'Needs CUDA').total, lessThan(base));
    final s = sc(repo(), 'https://play.google.com/store/apps/details?id=x');
    expect(s.total, lessThan(base));
    expect(s.hasMobileApp, isTrue);
    expect(sc(repo(), 'Runs entirely in your browser, offline').total,
        greaterThan(base));
  });

  test('aggiunte, Mac e Android già citato', () {
    final base = sc(repo(), 'x');
    expect(sc(repo(desc: 'Card for Home Assistant'), 'x').total, lessThan(base.total));
    expect(sc(repo(desc: 'Native macOS tool'), 'x').total, lessThan(base.total));
    expect(sc(repo(desc: 'Planner for Android'), 'x').hasMobileApp, isTrue);
    expect(sc(repo(desc: 'Client and clipboard'), 'x').total, base.total);
  });

  test('strumenti per programmatori e contenuti per adulti', () {
    final app = sc(repo(), 'x').total;
    for (final d in ['The React framework', 'CSV parser', 'Skills for coding agents']) {
      final s = sc(repo(desc: d), 'x');
      expect(s.devTool, isTrue, reason: d);
      expect(s.total, lessThan(app - 15), reason: d);
    }
    expect(sc(repo(name: 'x/y', desc: 'Virtual whiteboard for sketching'), 'x').devTool, isFalse);
    expect(isAdult(repo(desc: 'NSFW viewer')), isTrue);
    expect(isAdult(repo()), isFalse);
  });

  test('le raccolte non sono programmi', () {
    final s = sc(repo(name: 'x/awesome-pdf', desc: 'A list'), 'x');
    expect(s.notSoftware, isTrue);
    expect(s.total, lessThan(40));
  });

  test('i punti restano nei limiti', () {
    for (final t in ['', 'cuda docker run openai_api_key electron', 'pwa offline rest api']) {
      for (final d in [0, 900]) {
        final s = sc(repo(pushedDaysAgo: d, topics: ['library']), t);
        expect(s.interesse, inInclusiveRange(0, Score.maxInteresse));
        expect(s.salute, inInclusiveRange(0, Score.maxSalute));
        expect(s.fattibilita, inInclusiveRange(0, Score.maxFattibilita));
        expect(s.spazio, inInclusiveRange(0, Score.maxSpazio));
      }
    }
  });

  test('crescita: solo dopo tre giorni di dati', () {
    final h = StarHistory()..record('a/b', 100, now);
    expect(h.weekly('a/b'), isNull);
    h.record('a/b', 110, now.add(const Duration(days: 1)));
    expect(h.weekly('a/b'), isNull);
    h.record('a/b', 170, now.add(const Duration(days: 7)));
    expect(h.weekly('a/b'), 70);
    expect(StarHistory.fromJson(h.toJson()).weekly('a/b'), 70);
  });

  test('ricerca: niente operatori nel testo libero', () {
    expect(textQuery('meal "planner" stars:>9', fame: Fame.gemme, now: now),
        startsWith('meal planner stars 9 stars:100..2000 pushed:>2025-12-27'));
    expect(textQuery(' "" ', now: now), isNull);
    expect(textQuery('todo', now: now), contains('stars:>=100 '));
  });

  test('README: prende la spiegazione, non menu, badge e istruzioni', () {
    const md = '''
# Nome
[![License](https://x/y.svg)](LICENSE) [English](a) | [中文](b) | [Deutsch](c)

<p align="center"><img src="a.png"></p>

**Nome** plans your [weekly meals](https://x) and builds the shopping list. Use it like this:

```sh
npm install and a very long line of text that must never appear in the result
```

## Installation

Run the installer and then wait for a very long time until it completes.
''';
    expect(readmeIntro(md),
        'Nome plans your weekly meals and builds the shopping list.');
    expect(readmeIntro('# X\n\n- Splits a restaurant bill between friends\n- short'),
        'Splits a restaurant bill between friends.');
    expect(cutSentences('Prima frase completa. ${'parola ' * 50}', 60),
        'Prima frase completa.');
  });

  test('SKILL.md: intestazione semplice, tra virgolette e su più righe', () {
    expect(parseSkill('---\nname: a\ndescription: "Reads files"\n---', 'a/SKILL.md')!.description,
        'Reads files');
    final k = parseSkill('---\ndescription: >\n  Reads\n  files\nlicense: MIT\n---', 'skills/pdf/SKILL.md')!;
    expect(k.name, 'pdf');
    expect(k.description, 'Reads files');
    expect(parseSkill('niente', 'a/SKILL.md'), isNull);
    expect(skillPaths(['.claude/skills/a/SKILL.md', 'skills/a/SKILL.md', 'x.md', 'skills/b/SKILL.md']),
        ['skills/a/SKILL.md', 'skills/b/SKILL.md']);
  });

  test('Morphe: patch a pagamento e trucchi restano fuori', () {
    for (final (n, d) in [
      ('Unlock Pro', ''), ('Unlock Platinum', 'x'), ('Bypass PairIP license check', ''),
      ('Unlimited gems', ''), ('Unlock NetShield', 'Unlocks blocking on free plans.'),
      ('Remove ads', 'Treats the user as a premium subscriber'), ('Full game unlock', ''),
    ]) {
      expect(isUnfairPatch(n, d), isTrue, reason: n);
    }
    for (final (n, d) in [
      ('Hide ads', 'Hides ads in the feed.'), ('Hide Premium tab', 'Hides the Premium tab.'),
      ('Unlock Rotation', 'Lets the app rotate'), ('Dark theme', ''),
      ('Disable analytics', 'Turns off tracking.'),
    ]) {
      expect(isUnfairPatch(n, d), isFalse, reason: n);
    }
  });

  test('Morphe: tutte le forme di patches-list.json', () {
    final l = parsePatchesList({
      'patches': [
        {'name': 'A', 'compatiblePackages': [
          {'packageName': 'com.a', 'name': 'App A', 'targets': [
            {'version': '9.9', 'isExperimental': true}, {'version': '9.1', 'isExperimental': false}]}
        ]},
        {'name': 'B', 'use': false, 'compatiblePackages': {'com.b': ['1.0', '1.1']}},
        {'name': 'C', 'compatiblePackages': null},
        {'name': 'D', 'compatiblePackages': ['com.d']},
        {'description': 'senza nome'},
      ]
    });
    expect([for (final p in l) p.version], ['9.1', '1.1', '', '']);
    expect(l[0].apps, {'com.a': 'App A'});
    expect(l[1].on, isFalse);
    expect(l[2].apps, isEmpty);
    expect(l[3].apps.keys, ['com.d']);
  });

  test('riconosce le skill', () {
    for (final d in ['Agent skill that cleans text', 'Skills for Claude Code', 'A Claude skill']) {
      expect(isSkillRepo(repo(desc: d)), isTrue, reason: d);
    }
    expect(isSkillRepo(repo(desc: 'Learn new skills with flashcards')), isFalse);
    final r = repo(desc: 'Agent skill that cleans text');
    expect(claudePrompt(r, sc(r)), contains('cosa fa ogni skill'));
  });

  test('fasce di notorietà senza buchi', () {
    for (final n in [100, 1999, 2000, 14999, 15000, 90000]) {
      expect(Fame.values.where((f) => f.has(n)), hasLength(1), reason: '$n');
    }
  });

  test('catalogo: scrittura e rilettura', () {
    final c = Catalog(now, [
      CatalogEntry(repo(topics: ['pdf']), ReadmeSignals.read('pwa'), 12.5),
      CatalogEntry(repo(name: 'b/c'), null, null),
    ]);
    final r = Catalog.parse(c.encode());
    expect(r.updated, now);
    expect(r.entries.first.signals!.browser, isTrue);
    expect(r.entries.first.growth, 12.5);
    expect(r.entries.last.signals, isNull);
  });

  test('testo per Claude secondo la licenza', () {
    final free = repo(), none = repo(license: null);
    expect(claudePrompt(none, sc(none)), contains('solo come ispirazione'));
    expect(claudePrompt(free, sc(free)), contains('permette di riusare'));
  });

  test('salvataggio e rilettura', () {
    final r = Repo.fromJson(repo(license: null, topics: ['a']).toJson());
    expect(r.license, isNull);
    expect(r.topics, ['a']);
    expect(ReadmeSignals.fromJson(ReadmeSignals.read('pwa cuda').toJson()).toJson(),
        ['browser', 'gpu']);
  });
}
