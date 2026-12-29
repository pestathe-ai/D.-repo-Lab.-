import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'services/github.dart';
import 'services/scout.dart';
import 'services/store.dart';
import 'services/translator.dart';
import 'ui/home.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final scout = Scout(await Store.open(), Github(), PhoneTranslator());
  unawaited(scout.start());
  runApp(RepoLabApp(scout: scout));
}

class RepoLabApp extends StatelessWidget {
  final Scout scout;
  const RepoLabApp({super.key, required this.scout});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'D. Repo Lab',
        debugShowCheckedModeBanner: false,
        locale: const Locale('it'),
        supportedLocales: const [Locale('it')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(),
        home: HomePage(scout: scout),
      );
}
