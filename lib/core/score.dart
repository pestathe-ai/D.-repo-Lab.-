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

  /// Strumenti per programmatori.
  final bool devTool;

  final bool skill;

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
    required this.devTool,
    required this.skill,
    required this.partial,
    required this.hasMobileApp,
    required this.reasons,
  });

  int get total {
    final t = interesse + salute + fattibilita + spazio;
    return notSoftware
        ? (t * 0.3).round()
        : devTool
            ? (t * 0.6).round()
            : t;
  }

  String get verdict => skill
      ? 'Skill per IA'
      : notSoftware
          ? 'Non è un programma'
          : devTool
              ? 'Per programmatori'
              : total >= 75
                  ? 'Ottimo candidato'
                  : total >= 60
                      ? 'Interessante'
                      : total >= 45
                          ? 'Da valutare'
                          : 'Poco adatto';
}

final _notSoftware = RegExp(
    r'\bawesome\b|curated|collection of|\broadmap\b|\btutorials?\b|\bcourses?\b|\bcurriculum\b|\blessons\b|\binterviews?\b|cheat ?sheets?|\bdotfiles\b|\be?books?\b list|\blivros\b|\bdatasets?\b|for beginners|\bguides?( to|$)|\bguidelines\b|how ?to ?live|self learning|the book|\bprompts\b|\bexamples?\b|example recipes|design patterns|\d+ .{0,20}projects\b|指南|教程|面试|学习笔记|中文版|资源',
    caseSensitive: false);

/// Contenuti per adulti: fuori dal catalogo e dai risultati.
final _adult = RegExp(r'\bhentai\b|\bnsfw\b|\bporn\w*|\bjav\b|成人|色情',
    caseSensitive: false);
bool isAdult(Repo r) => _adult.hasMatch(
    '${r.name.replaceAll(RegExp('[-_]'), ' ')} ${r.description} ${r.topics.join(' ')}');

/// Strumenti per chi programma: utili, ma non sono idee per un'app.
final _dev = RegExp(
    r'\bframeworks?\b|\blibrar(y|ies)\b|\btoolkit for (building|develop)|\bcompiler\b|\bbundler\b|\bruntime\b|\blinter\b|\bformatter\b|\bparser\b|\bwrapper\b|\bsdk\b|\bapi (client|development|testing|gateway)|\brest api\b|\bopenapi\b|\bjson schema\b|\btypes\b|\btesting\b|\bheadless\b|\bcrawl\w*|\bscrap(er|ing)\b|\bboilerplate\b|\bstarter\b|\btemplates?\b|\bjekyll\b|\bhugo\b|\bstatic site\b|\bcomponents?\b|\bui kit\b|\bcss\b|\bstate management\b|\borm\b|\bdatabase\b|\bindexeddb\b|\bdevops\b|\bdevtools?\b|\bdevelopers?\b|\bdeveloper tools\b|\bci cd\b|\bkubernetes\b|\bdocker\b|\bserverless\b|\bproxy\b|\bvpn\b|\bvless\b|\bvmess\b|\bpackage manager\b|\bmonorepo\b|\bcoding\b|\bagents?\b|\bagentic\b|\bllms?\b|\binference\b|\bmachine learning\b|\bdeep learning\b|\bfine ?tun\w*|\bneural\b|\bmodels? definition|\bsource code\b|\bprogramming language\b|\bfrontend tooling\b|\bweb apps?( and| with|$)|\bbuilding (websites|web|fast)|\breverse engineer\w*|\bpentest\w*|\bmonitoring\b|\bobservability\b|\bengine\b|\bplotting\b|\bcharts?\b library|\bgui in\b|(for|using|your|in) (react|vue|javascript)\b|\bterminal\b|\b(text|code) editor\b|python package|\benv vars\b|\bvulnerabilit\w+|\bweb ?components?\b|\bprotocol\b|\bhacking\w*|\balgorithms?\b|\bdemo apps\b|\bvs ?code\b|\bshopify\b|\bjs language\b|开发',
    caseSensitive: false);

/// Parole tipiche di un'app per tutti.
final _appLike = RegExp(
    r'\bapps?\b|\beditor\b|\btrack(er|ing)\b|\bplayer\b|\bmanager\b|\bplanner\b|\bviewer\b|\breader\b|\bconverter\b|\bgames?\b|\borganiz\w+|\bnotes?\b|\bnotebook\b|\bcalculator\b|\bwhiteboard\b|\bcalendar\b|\btodo\b|\btasks?\b|\brecipes?\b|\bmeals?\b|\bbudget\b|\bexpenses?\b|\bhabits?\b|\bworkouts?\b|\bfitness\b|\bphotos?\b|\bgallery\b|\bmusic\b|\bpodcasts?\b|\bmaps?\b|\btravel\b|\bweather\b|\bflashcards?\b|\blearn\b|\bvocabulary\b|\bpdf\b|\bscanner\b|\bqr ?code\b|\bfile (transfer|sharing)|\btransfer files\b|\bbookmarks?\b|\bpasswords?\b|\btimer\b|\bjournal\b|\bdiary\b|\bchess\b|\bsudoku\b|\bpuzzles?\b|\btranslat(or|ion)\b|\bsubtitles?\b|\brecorder\b|\binvoices?\b|\binventory\b|\bfinance\b|单词|笔记|播放器|小游戏',
    caseSensitive: false);

/// Skill per assistenti IA come Claude: istruzioni, non programmi.
final _skill = RegExp(
    r'\b(agent|claude|codex|coding|ai|cursor|openclaw)( code| agent)? skills?\b|\bskills? (for|to) .{0,30}(agent|claude|codex|cursor|ai\b)|\bskill\.md\b|\bskill$',
    caseSensitive: false);
bool isSkillRepo(Repo r) {
  final name = r.name.replaceAll(RegExp('[-_]'), ' ');
  return _skill.hasMatch(name) ||
      _skill.hasMatch(r.description) ||
      r.name.toLowerCase() == 'skills' ||
      r.topics.any((t) => _skill.hasMatch(t.replaceAll('-', ' ')));
}

/// Aggiunte per altri programmi o dispositivi: da sole non sono un'app.
final _addon = RegExp(
    r'\bmcp\b|\bplugins?\b|\bextension\b|\badd-?ons?\b|home ?assistant|\bhacs\b|\bfirmware\b|\besp(32|8266|home)\b|\bskills?\b|\bvs ?code\b|\bwordpress\b|\bobsidian\b|\bcli\b|command[- ]line',
    caseSensitive: false);
final _mac =
    RegExp(r'\bmac ?os\b|\bfor mac\b|\bmenu bar\b', caseSensitive: false);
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
  final skill = isSkillRepo(r);
  final notSoftware = !skill && _notSoftware.hasMatch(text);
  if (notSoftware)
    contro('Sembra una raccolta, un corso o dati, non un programma');

  // Le etichette di libreria e i termini tecnici pesano più delle parole
  // generiche come "app" o "editor".
  final lib = topics.any(_libTopics.contains);
  final devTool = skill || (!notSoftware && (lib || _dev.hasMatch(text)));
  if (skill) {
    nota('È una skill: istruzioni per un assistente IA come Claude, non un\'app. Può comunque dare un\'idea');
  } else if (devTool) {
    contro('Sembra uno strumento per programmatori, non un\'app per tutti');
  }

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
  if (_web.contains(r.language)) {
    f += 4;
    pro('Scritto in ${r.language}: parti riusabili in un\'app');
  } else if (_mobile.contains(r.language)) {
    f += 5;
    pro('Scritto in ${r.language}, linguaggio già usato per le app');
  }
  if (!notSoftware && !devTool) {
    if (_appLike.hasMatch(text)) {
      pro('Ha uno scopo chiaro, da app per tutti');
    } else {
      f -= 14;
      contro('Dalla descrizione non è chiaro a cosa servirebbe come app');
    }
  }
  if (!devTool && _addon.hasMatch(text)) {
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
    devTool: devTool,
    skill: skill,
    partial: readme == null,
    hasMobileApp: store || looksMobile,
    reasons: why,
  );
}
