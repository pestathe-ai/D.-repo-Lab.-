import 'dart:math' as math;

import 'readme.dart';
import 'repo.dart';

enum Tone { pro, contro, nota }

class Reason {
  final Tone tone;
  final String text;
  const Reason(this.tone, this.text);
}

class Score {
  static const maxInteresse = 30;
  static const maxSalute = 20;
  static const maxFattibilita = 30;
  static const maxSpazio = 20;

  final int interesse;
  final int salute;
  final int fattibilita;
  final int spazio;

  /// Raccolte di link, corsi, libri: non sono programmi.
  final bool notSoftware;

  /// Senza README fattibilità e spazio sono stime prudenti.
  final bool partial;
  final bool hasMobileApp;
  final List<Reason> reasons;

  const Score({
    required this.interesse,
    required this.salute,
    required this.fattibilita,
    required this.spazio,
    required this.notSoftware,
    required this.partial,
    required this.hasMobileApp,
    required this.reasons,
  });

  int get total {
    final t = interesse + salute + fattibilita + spazio;
    return notSoftware ? (t * 0.3).round() : t;
  }

  String get verdict => notSoftware
      ? 'Non è un programma'
      : total >= 75
          ? 'Ottimo candidato'
          : total >= 60
              ? 'Interessante'
              : total >= 45
                  ? 'Da valutare'
                  : 'Poco adatto';
}

final _notSoftware = RegExp(
    r'\bawesome\b|curated list|collection of (links|resources)|\broadmap\b|\btutorials?\b|\bcourse\b|\binterview\b|cheat ?sheet|\bdotfiles\b|\be?books?\b list|\bdatasets?\b',
    caseSensitive: false);

/// Aggiunte per altri programmi o dispositivi: da sole non sono un'app.
final _addon = RegExp(
    r'\bmcp\b|\bplugins?\b|\bextension\b|\badd-?ons?\b|home ?assistant|\bhacs\b|\bfirmware\b|\besp(32|8266|home)\b|\bskills?\b|\bvs ?code\b|\bwordpress\b|\bobsidian\b|\bcli\b|command[- ]line',
    caseSensitive: false);
final _mac = RegExp(r'\bmac ?os\b|\bfor mac\b|\bmenu bar\b', caseSensitive: false);
final _android = RegExp(r'\bandroid\b', caseSensitive: false);

const _mobileTopics = {
  'android-app', 'android-application', 'mobile-app', 'flutter-app', //
  'ios-app', 'react-native-app',
};
const _libTopics = {
  'library', 'framework', 'sdk', 'npm-package', 'python-library', //
  'android-library', 'react-component', 'component-library', 'ui-components',
};
const _web = {'JavaScript', 'TypeScript', 'HTML', 'Vue', 'Svelte', 'CSS'};
const _mobile = {'Dart', 'Kotlin', 'Java', 'Swift'};

/// [weeklyGrowth]: stelle a settimana misurate dall'app, se già disponibili.
Score scoreRepo(
  Repo r, {
  ReadmeSignals? readme,
  double? weeklyGrowth,
  required DateTime now,
}) {
  final why = <Reason>[];
  void pro(String t) => why.add(Reason(Tone.pro, t));
  void contro(String t) => why.add(Reason(Tone.contro, t));
  void nota(String t) => why.add(Reason(Tone.nota, t));

  final topics = r.topics.toSet();
  final text = '${r.name.replaceAll(RegExp('[-_]'), ' ')} ${r.description} '
      '${r.topics.join(' ').replaceAll('-', ' ')}';
  final notSoftware = _notSoftware.hasMatch(text);
  if (notSoftware) contro('Sembra una raccolta, un corso o dati, non un programma');

  // Interesse: stelle (18) + crescita (12), in scala logaritmica.
  final log10 = r.stars <= 0 ? 0.0 : math.log(r.stars) / math.ln10;
  final weeks = math.max(1.0, now.difference(r.createdAt).inDays / 7);
  final perWeek = weeklyGrowth ?? r.stars / weeks;
  final starPart = ((log10 - 2) / 2.3).clamp(0.0, 1.0) * 18;
  final growPart =
      (math.log(1 + math.max(0, perWeek)) / math.log(301)).clamp(0.0, 1.0) * 12;
  if (weeklyGrowth != null && weeklyGrowth >= 20) {
    pro('Sta crescendo: circa ${weeklyGrowth.round()} stelle a settimana');
  } else if (weeklyGrowth == null && perWeek >= 50) {
    pro('Molto seguito: in media ${perWeek.round()} stelle a settimana dalla nascita');
  }

  // Salute: aggiornamenti (12) + problemi aperti rispetto alla popolarità (8).
  final days = now.difference(r.pushedAt).inDays;
  final fresh = days <= 30
      ? 12
      : days <= 90
          ? 10
          : days <= 180
              ? 7
              : days <= 365
                  ? 4
                  : 0;
  if (days <= 30) pro('Aggiornato nell\'ultimo mese');
  if (days > 180) contro('Fermo da ${(days / 30).round()} mesi');
  final ratio = r.openIssues / math.max(1, r.stars);
  final calm = ratio < 0.02
      ? 8
      : ratio < 0.05
          ? 6
          : ratio < 0.10
              ? 4
              : 1;
  if (ratio >= 0.10) contro('Tante segnalazioni aperte rispetto alle stelle');

  // Fattibilità su telefono.
  var f = 15;
  final lib = topics.any(_libTopics.contains);
  if (_web.contains(r.language)) {
    f += 4;
    pro('Scritto in ${r.language}: parti riusabili in un\'app');
  } else if (_mobile.contains(r.language)) {
    f += 5;
    pro('Scritto in ${r.language}, linguaggio già usato per le app');
  }
  if (lib) {
    f -= 4;
    contro('È una libreria per programmatori: va costruita un\'app intorno');
  }
  if (!lib && _addon.hasMatch(text)) {
    f -= 9;
    contro('Sembra un\'aggiunta per altri programmi o dispositivi');
  }
  final mac = _mac.hasMatch(text);
  if (mac) {
    f -= 6;
    contro('Pensato per Mac: su Android andrebbe rifatto');
  }
  if (readme != null) {
    if (readme.browser) {
      f += 6;
      pro('Funziona nel browser o senza server');
    }
    if (readme.offline) {
      f += 4;
      pro('Può funzionare anche offline');
    }
    if (readme.api) {
      f += 3;
      pro('Ha già un\'API a cui collegare un\'app');
    }
    if (readme.server && !readme.browser) {
      f -= 8;
      contro('Sembra richiedere un server o un database');
    }
    if (readme.gpu) {
      f -= 10;
      contro('Richiede una scheda grafica potente');
    }
    if (readme.paidKey) {
      f -= 4;
      contro('Usa servizi esterni che possono costare');
    }
    if (readme.desktop && !readme.browser && !mac) {
      f -= 3;
      contro('Nato per computer: l\'interfaccia va ripensata');
    }
  }

  // Spazio libero: manca ancora un'app Android?
  final store = readme?.store ?? false;
  final looksMobile = topics.any(_mobileTopics.contains) ||
      _android.hasMatch(text) ||
      ((r.language == 'Kotlin' || r.language == 'Dart') && !lib);
  final int s;
  if (store) {
    s = 3;
    contro('Ha già un\'app Android');
  } else if (looksMobile) {
    s = 7;
    contro('Sembra già un\'app per telefono');
  } else if (readme == null) {
    s = 12;
  } else {
    s = 20;
    pro('Nel README non risulta un\'app Android');
  }
  if (readme == null) {
    nota('README non letto: fattibilità e spazio libero sono stime prudenti');
  }

  return Score(
    interesse: (starPart + growPart).round(),
    salute: fresh + calm,
    fattibilita: f.clamp(0, Score.maxFattibilita).toInt(),
    spazio: s,
    notSoftware: notSoftware,
    partial: readme == null,
    hasMobileApp: store || looksMobile,
    reasons: why,
  );
}
