import 'dart:convert';
import 'dart:math' as math;

import 'about.dart';
import 'repo.dart';

/// Una patch: cosa cambia, su quali app e con quale versione.
class Patch {
  final String name; // originale: è quello che si vede in Morphe
  final String nameIt;
  final String text; // spiegazione
  final List<String> apps; // vuoto = tutte le app
  final String version; // versione dell'app consigliata, se indicata
  final bool on; // attiva di base
  const Patch(this.name, this.nameIt, this.text, this.apps, this.version, this.on);

  factory Patch.fromJson(Map<String, dynamic> j, List<String> apps) => Patch(
        j['n'] as String,
        (j['i'] as String?) ?? '',
        (j['d'] as String?) ?? '',
        [for (final a in (j['a'] as List?) ?? const []) apps[(a as num).toInt()]],
        (j['v'] as String?) ?? '',
        j['o'] == 1,
      );

  String get title => nameIt.isEmpty ? name : nameIt;
}

/// Una raccolta di patch (un progetto GitHub con patches-list.json).
class PatchSource {
  final Repo repo;
  final About about;
  final List<Patch> patches;
  final String version;
  final int hidden; // patch lasciate fuori, vedi [isUnfairPatch]
  PatchSource(
      this.repo, this.about, this.patches, this.version, this.hidden);

  bool get official => repo.owner == 'MorpheApp';
  Uri get addUrl =>
      Uri.parse('https://morphe.software/add-source?github=${repo.fullName}');

  late final Set<String> apps = {for (final p in patches) ...p.apps};
}

class PatchCatalog {
  final DateTime updated;
  final List<PatchSource> sources;

  /// App -> numero di raccolte, dalla più servita.
  final Map<String, int> apps;
  PatchCatalog(this.updated, this.sources, this.apps);

  static PatchCatalog parse(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    final names = [for (final a in j['apps'] as List) '$a'];
    final sources = [
      for (final s in j['sources'] as List)
        PatchSource(
          Repo.fromJson(s['repo'] as Map<String, dynamic>),
          About.fromJson(s['about'] as Map<String, dynamic>),
          [
            for (final p in s['p'] as List)
              Patch.fromJson(p as Map<String, dynamic>, names)
          ],
          (s['v'] as String?) ?? '',
          (s['h'] as num?)?.toInt() ?? 0,
        ),
    ];
    final count = <String, int>{};
    for (final s in sources) {
      for (final a in s.apps) {
        count[a] = (count[a] ?? 0) + 1;
      }
    }
    final order = count.entries.toList()
      ..sort((a, b) {
        final c = b.value.compareTo(a.value);
        return c != 0 ? c : a.key.toLowerCase().compareTo(b.key.toLowerCase());
      });
    return PatchCatalog(
        DateTime.parse(j['updated'] as String), sources, Map.fromEntries(order));
  }
}

final _unfair = RegExp(
    r'\b(unlock\w*|enabl\w*|activat\w*|free|get|bypass\w*|spoof\w*|fak\w*|forc\w*|grant\w*|treat\w*|set\w*)\b.{0,60}\b(premium|pro|plus|gold|s?vip|paid|subscri\w+|licen[sc]e\w*|purchas\w*|entitle\w*|member(ship)?|billing|iap)\b'
    r'|\b(premium|pro|s?vip|plus|gold|paid|subscription|licen[sc]e|purchase|billing|iap)\b.{0,40}\b(unlock\w*|bypass\w*|check\w*|crack\w*|spoof\w*|verification|status)'
    r'|\bpairip\b|\bcrack|\bpaywall|\bdrm\b|\btrial\b|\bunlock (all|everything|full|super|store)|store unlock|free (store|shopping)|without the .{0,12}purchase'
    r'|\b(unlimited|infinite|free|max|add) (coins?|gems?|money|cash|lives|gold|diamonds?|energy|currency|hearts|stars|tokens?|ammo|health)'
    r'|\bon free (plans?|accounts?)|\bwithout (nitro|paying|a subscription|buying|spending|running out)'
    r'|\bgod ?mode|\bcheat|\baimbot|\bwallhack|\bstockfish\b|\bview[- ]once\b',
    caseSensitive: false);
final _onlyHides = RegExp(
    r'^(hide|remove|disable|skip) .{0,40}(button|tab|banner|upsell|prompt|promo\w*|icon|section|nag|popup|badge|offer)s?\b',
    caseSensitive: false);

// Con "unlock" o "unlimited" nel nome quasi sempre sbloccano cose a pagamento o
// barano nei giochi: passano solo le eccezioni innocue.
final _unlock =
    RegExp(r'\b(unlock\w*|unlimited|infinite)\b', caseSensitive: false);
final _harmless = RegExp(
    r'\b(developer|debug|rotation|orientation|landscape|notification|dynamic colou?rs?|material you|experiments?|layouts?|bootloader|time picker|screenshots?|frame ?rate|flag.?secure|refresh rate|recap)\b',
    caseSensitive: false);

/// Patch che danno gratis funzioni a pagamento, aggirano licenze o barano nei
/// giochi: l'app non le mostra.
bool isUnfairPatch(String name, String description) {
  if (_unlock.hasMatch(name) && !_harmless.hasMatch(name)) return true;
  if (_unfair.hasMatch(name)) return !_onlyHides.hasMatch(name);
  return _unfair.hasMatch(description) && !_onlyHides.hasMatch(name);
}

/// Legge patches-list.json, che negli anni ha avuto più forme.
/// Ogni patch: nome, descrizione, pacchetti -> nome app, versione, attiva.
List<({String name, String text, Map<String, String> apps, String version, bool on})>
    parsePatchesList(Map<String, dynamic> j) {
  String version(Object? targets) {
    if (targets is! List || targets.isEmpty) return '';
    for (final t in targets) {
      if (t is Map && t['version'] != null && t['isExperimental'] != true) {
        return '${t['version']}';
      }
    }
    final t = targets.first is Map ? null : targets.last;
    return t == null ? '' : '$t';
  }

  final out = <({String name, String text, Map<String, String> apps, String version, bool on})>[];
  for (final p in (j['patches'] as List?) ?? const []) {
    if (p is! Map) continue;
    final name = '${p['name'] ?? ''}'.trim();
    if (name.isEmpty) continue;
    final apps = <String, String>{};
    var v = '';
    final c = p['compatiblePackages'];
    if (c is List) {
      for (final a in c) {
        if (a is Map) {
          final id = '${a['packageName'] ?? a['name'] ?? ''}';
          if (id.isEmpty) continue;
          final n = a['packageName'] == null ? '' : '${a['name'] ?? ''}';
          apps[id] = n == id ? '' : n;
          if (v.isEmpty) v = version(a['targets'] ?? a['versions']);
        } else if (a != null) {
          apps['$a'] = '';
        }
      }
    } else if (c is Map) {
      for (final e in c.entries) {
        apps['${e.key}'] = '';
        if (v.isEmpty) v = version(e.value);
      }
    }
    out.add((
      name: name,
      text: cutSentences(plain('${p['description'] ?? ''}'), 240),
      apps: apps,
      version: v,
      on: (p['default'] ?? p['use']) != false,
    ));
  }
  return out;
}

class PatchScore {
  static const maxFame = 40, maxFresh = 35, maxWide = 25;
  final int fame, fresh, wide, days;
  const PatchScore(this.fame, this.fresh, this.wide, this.days);
  int get total => fame + fresh + wide;

  String get verdict => days > 180
      ? 'Ferma da tempo'
      : total >= 75
          ? 'Tra le migliori'
          : total >= 55
              ? 'Buona'
              : total >= 40
                  ? 'Da valutare'
                  : 'Poco conosciuta';
}

PatchScore scorePatches(PatchSource s, DateTime now) {
  final days = math.max(0, now.difference(s.repo.pushedAt).inDays);
  double log(num n, num top) =>
      (math.log(math.max(1, n)) / math.log(top)).clamp(0.0, 1.0).toDouble();
  return PatchScore(
    (log(s.repo.stars, 3000) * PatchScore.maxFame).round(),
    days <= 7
        ? 35
        : days <= 30
            ? 28
            : days <= 90
                ? 18
                : days <= 180
                    ? 8
                    : 0,
    (log(s.patches.length + 1, 120) * PatchScore.maxWide).round(),
    days,
  );
}

/// Testo del tasto "Copia per Claude".
String morphePrompt(PatchSource s, {String? app}) {
  final l = s.patches.where((p) => app == null || p.apps.contains(app)).toList();
  final list = [
    for (final p in l.take(40))
      '- ${p.name}${p.text.isEmpty ? '' : ': ${p.text}'}'
  ].join('\n');
  return '''
Vorrei capire questa raccolta di patch per Morphe (app Android).

Raccolta: ${s.repo.fullName}
Link: ${s.repo.url}
${app == null ? 'App: ${s.apps.take(15).join(', ')}' : 'App che mi interessa: $app'}

Patch (${l.length}${l.length > 40 ? ', qui le prime 40' : ''}):
$list

Leggi il progetto e dimmi in italiano, in modo semplice:
1. cosa cambia davvero ogni patch importante, con un esempio;
2. quali conviene attivare e quali evitare;
3. quale versione dell'app serve;
4. se il progetto sembra affidabile: chi lo cura, segnalazioni, permessi o connessioni strane;
5. cosa rischio, ad esempio blocco dell'account o aggiornamenti persi.''';
}
