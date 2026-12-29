/// Una skill contenuta in un progetto (file SKILL.md).
class Skill {
  final String name;
  final String description;
  const Skill(this.name, this.description);

  factory Skill.fromJson(Map<String, dynamic> j) =>
      Skill(j['n'] as String, (j['d'] as String?) ?? '');
  Map<String, dynamic> toJson() => {'n': name, 'd': description};
}

/// Testi che spiegano un progetto. Nel catalogo sono già in italiano,
/// altrimenti nella lingua originale.
class About {
  final String short; // la descrizione di GitHub
  final String long; // l'inizio del README
  final List<Skill> skills;
  final int skillCount; // possono essere più di quelle elencate
  const About(
      {this.short = '',
      this.long = '',
      this.skills = const [],
      this.skillCount = 0});

  factory About.fromJson(Map<String, dynamic> j) => About(
        short: (j['s'] as String?) ?? '',
        long: (j['l'] as String?) ?? '',
        skills: [
          for (final k in (j['k'] as List?) ?? const [])
            Skill.fromJson(k as Map<String, dynamic>)
        ],
        skillCount: (j['c'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        if (short.isNotEmpty) 's': short,
        if (long.isNotEmpty) 'l': long,
        if (skills.isNotEmpty) 'k': [for (final k in skills) k.toJson()],
        if (skillCount > 0) 'c': skillCount,
      };
}

final _cjk = RegExp(r'[\u3040-\u30ff\u4e00-\u9fff\uac00-\ud7af]');
int _weight(String s) => s.length + _cjk.allMatches(s).length;

/// Taglia alla fine di una frase; se la prima è troppo lunga, a una parola.
String cutSentences(String t, int max) {
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.length <= max) return t;
  final head = t.substring(0, max);
  var end = 0;
  for (final m in RegExp(r'[.!?](?=\s)|[。！？]').allMatches(head)) {
    end = m.end;
  }
  if (end > max ~/ 4) return head.substring(0, end);
  final space = head.lastIndexOf(' ');
  return '${head.substring(0, space > max ~/ 2 ? space : max).trimRight()}…';
}

/// Toglie immagini, link, HTML e simboli del Markdown.
String plain(String s) => s
    .replaceAll(RegExp(r'!\[[^\]]*\](\([^)]*\)|\[[^\]]*\])'), ' ')
    .replaceAllMapped(
        RegExp(r'\[([^\]]*)\](\([^)]*\)|\[[^\]]*\])'), (m) => m[1]!)
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll(RegExp(r'https?://\S+'), '')
    .replaceAll(RegExp(r'&nbsp;|&middot;|&bull;'), ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll(RegExp(r'\*\*|__|`|~~'), '')
    .replaceAll(RegExp(r'(?<!\w)[*_]|[*_](?!\w)'), '')
    .replaceAll(RegExp(r':[a-z0-9_+-]+:'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

final _skipParagraph = RegExp(
    r'^(english|languages?|translations?|table of contents|contents|note:|\[!|license|licensed|sponsor|follow|join|star |⭐|read this in|copyright|warning|important|\d+ stars)|简体中文|繁體|日本語 |discord|npm install|pip install|sponsored by|give (it|us) a star|star this repo|coming soon|not affiliated',
    caseSensitive: false);

final _setup = RegExp(
    r'^#+\s.*\b(install\w*|setup|usage|getting started|quick ?start|develop\w*|build\w*|contribut\w*|licen[sc]e|requirements|upgrad\w*|changelog|configuration)\b|^#+\s.*(安装|使用|快速开始|部署)',
    caseSensitive: false);

/// Il primo testo vero del README: cosa fa il progetto.
String readmeIntro(String md, {int max = 480}) {
  final t = md
      .replaceAll('\r', '')
      .replaceFirst(RegExp(r'^---\n[\s\S]*?\n---\n'), '')
      .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '')
      .replaceAll(RegExp(r'^\s*(```|~~~)[\s\S]*?^\s*(```|~~~)[^\n]*$', multiLine: true), '\n')
      .replaceAll(
          RegExp(r'<(table|details|pre|picture|svg|style|script|ul|ol|h1|h2|h3)\b[\s\S]*?</\1>',
              caseSensitive: false),
          '\n\n')
      .replaceAll(RegExp(r'</?(p|div|br|center)\b[^>]*>', caseSensitive: false), '\n\n');
  final paragraphs = <String>[], bullets = <String>[];
  blocks:
  for (final block in t.split(RegExp(r'\n\s*\n'))) {
    final prose = <String>[];
    for (final raw in block.split('\n')) {
      final l = raw.trim().replaceFirst(RegExp(r'^>\s*'), '');
      // Da qui in poi sono istruzioni, non spiegazioni.
      if (paragraphs.isNotEmpty && _setup.hasMatch(l)) break blocks;
      if (l.isEmpty ||
          l.startsWith('#') ||
          l.startsWith('|') ||
          l.startsWith('.. ') ||
          RegExp(r'^[-=*_]{3,}$').hasMatch(l)) {
        continue;
      }
      final b = RegExp(r'^([-*+]|\d+[.)])\s+(.*)').firstMatch(l);
      if (b != null) {
        final x = plain(b[2]!);
        if (_weight(x) >= 25) bullets.add(cutSentences(x, 140));
      } else {
        prose.add(l);
      }
    }
    // Un blocco fatto quasi solo di link è un menu, non una spiegazione.
    final joined = prose.join(' ');
    // Le frasi che finiscono con ':' introducono codice o elenchi tolti.
    final p = plain(joined)
        .replaceFirst(RegExp(r'(^|(?<=[.!?。！？]\s?))[^.!?。！？]*[:：]$'), '')
        .trim();
    final links = RegExp(r'\]\(|<a ').allMatches(joined).length;
    if (_weight(p) < 45 ||
        _skipParagraph.hasMatch(p) ||
        RegExp(r'[|·•]').allMatches(p).length > 2 ||
        (links > 3 && _weight(p) < links * 40)) {
      continue;
    }
    paragraphs.add(p);
    if (paragraphs.fold(0, (a, x) => a + x.length) >= max) break;
  }
  if (paragraphs.isNotEmpty) return cutSentences(paragraphs.join(' '), max);
  final list = bullets
      .where((x) => !_skipParagraph.hasMatch(x))
      .take(4)
      .map((x) => RegExp(r'[.!?。…]$').hasMatch(x) ? x : '$x.');
  return cutSentences(list.join(' '), max);
}

/// Nome e descrizione dall'intestazione di un file SKILL.md.
Skill? parseSkill(String md, String path) {
  final parts = path.split('/');
  final folder = parts.length > 1 ? parts[parts.length - 2] : '';
  final m = RegExp(r'^\s*---\n([\s\S]*?)\n---')
      .firstMatch(md.replaceAll('\r', ''));
  if (m == null) return null;
  String? field(String key) {
    final lines = m[1]!.split('\n');
    final i = lines.indexWhere((l) => l.startsWith('$key:'));
    if (i < 0) return null;
    final first = lines[i].substring(key.length + 1).trim();
    final out = [if (!RegExp(r'^[|>][+-]?\d?$').hasMatch(first)) first];
    for (final l in lines.skip(i + 1)) {
      if (l.trim().isNotEmpty && !l.startsWith(' ') && !l.startsWith('\t')) break;
      out.add(l.trim());
    }
    var v = out.join(' ').trim();
    if (v.length > 1 && (v[0] == '"' || v[0] == "'") && v.endsWith(v[0])) {
      v = v.substring(1, v.length - 1).replaceAll(r'\"', '"').replaceAll("''", "'");
    }
    return v;
  }

  final name = field('name') ?? folder;
  final d = plain(field('description') ?? '');
  if (name.isEmpty || d.isEmpty) return null;
  return Skill(name, cutSentences(d, 260));
}

/// I file SKILL.md da leggere: prima quelli principali, senza copie.
List<String> skillPaths(Iterable<String> paths) {
  final seen = <String, String>{};
  int cost(String p) =>
      (p.startsWith('.') || p.contains('/.') ? 100 : 0) +
      (RegExp(r'(^|/)(tests?|examples?|templates?|fixtures|node_modules)/')
              .hasMatch(p)
          ? 200
          : 0) +
      p.split('/').length;
  final l = paths.where((p) => p == 'SKILL.md' || p.endsWith('/SKILL.md')).toList()
    ..sort((a, b) {
      final c = cost(a).compareTo(cost(b));
      return c != 0 ? c : a.compareTo(b);
    });
  for (final p in l) {
    final s = p.split('/');
    seen.putIfAbsent(s.length > 1 ? s[s.length - 2] : '', () => p);
  }
  return seen.values.toList();
}
