import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'services/github.dart';
import 'services/patches.dart';
import 'services/scout.dart';
import 'services/store.dart';
import 'services/translator.dart';
import 'ui/home.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.open(), github = Github();
  final scout = Scout(store, github, PhoneTranslator());
  unawaited(scout.start());
  runApp(RepoLabApp(scout: scout, patches: Patches(store, github)));
}

class RepoLabApp extends StatelessWidget {
  final Scout scout;
  final Patches patches;
  const RepoLabApp({super.key, required this.scout, required this.patches});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'D. Repo Lab',
        debugShowCheckedModeBanner: false,
        locale: const Locale('it'),
        supportedLocales: const [Locale('it')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(),
        home: HomePage(scout: scout, patches: patches),
      );
}
